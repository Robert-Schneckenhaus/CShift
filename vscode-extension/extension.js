// The CShift extension: hover, go to definition, find all references, renaming, the outline, completion after '.' and the errors
// of the program, from cshiftc (the compiler's 'query' and 'check' commands, which run the front end without generating
// code), and debugging (F5) through CodeLLDB. The work that does not need VS Code is in lib.js.
"use strict";

const vscode = require("vscode");
const fs = require("fs");
const lib = require("./lib");

let projectFiles = [];          // the cshift.json files of the workspace
let diagnostics;                // the errors reported by 'cshiftc check'
let checkedFiles = new Map();   // program (project file or single file) -> the files it had errors in
const pending = new Map();      // program -> the timer of a check that waits for typing to pause
let warnedMissing = false;
const tempDir = lib.tempDirectory();

function settings() {
    return vscode.workspace.getConfiguration("cshift");
}

function compilerPath() {
    const configured = settings().get("compilerPath") || "";
    return configured.length > 0 ? configured : "cshiftc";
}

async function refreshProjects() {
    const uris = await vscode.workspace.findFiles("**/cshift.json", "**/{node_modules,obj,bin}/**");
    projectFiles = uris.map((u) => u.fsPath);
}

// The texts of the CShift documents that have unsaved changes.
function dirtyDocuments() {
    return vscode.workspace.textDocuments
        .filter((d) => d.languageId === "cshift" && d.isDirty && d.uri.scheme === "file")
        .map((d) => ({ file: d.uri.fsPath, text: d.getText() }));
}

function reportMissingCompiler(error) {
    if (warnedMissing)
        return;
    warnedMissing = true;
    vscode.window.showWarningMessage("CShift: cannot run '" + compilerPath() + "' (" + (error ? error.message : "not found") +
        "). Set 'cshift.compilerPath' to the cshiftc of a CShift release (0.11 or later).");
}

// ---------------------------------------------------------------------------
// Hover and go to definition
// ---------------------------------------------------------------------------

async function queryAt(document, position) {
    if (document.uri.scheme !== "file")
        return null;
    const file = document.uri.fsPath;
    const lineText = document.lineAt(position.line).text;
    return lib.query(compilerPath(), lib.findProject(projectFiles, file), file, position.line + 1,
        lib.byteColumn(lineText, position.character), dirtyDocuments(), tempDir);
}

const hoverProvider = {
    async provideHover(document, position) {
        const answer = await queryAt(document, position);
        if (!answer)
            return null;
        const text = new vscode.MarkdownString();
        text.appendCodeblock(answer.hover, "cshift");
        if (answer.doc)
            text.appendMarkdown(answer.doc);
        return new vscode.Hover(text);
    },
};

// The line of a file, from the open document if there is one (it may have unsaved changes).
function lineOf(file, line) {
    const open = vscode.workspace.textDocuments.find((d) => lib.samePath(d.uri.fsPath) === lib.samePath(file));
    if (open)
        return line - 1 < open.lineCount ? open.lineAt(line - 1).text : "";
    try {
        return fs.readFileSync(file, "utf8").split(/\r?\n/)[line - 1] || "";
    } catch (e) {
        return "";
    }
}

const definitionProvider = {
    async provideDefinition(document, position) {
        const answer = await queryAt(document, position);
        if (!answer || !answer.definition)
            return null;
        const d = answer.definition;
        const character = lib.characterOf(lineOf(d.file, d.line), d.col);
        return new vscode.Location(vscode.Uri.file(d.file), new vscode.Position(d.line - 1, character));
    },
};

// ---------------------------------------------------------------------------
// Find all references, outline, completion after '.'
// ---------------------------------------------------------------------------

function locationOf(place) {
    const line = lineOf(place.file, place.line);
    const start = lib.characterOf(line, place.col);
    const end = lib.characterOf(line, place.col + (place.length || 1));
    return new vscode.Location(vscode.Uri.file(place.file), new vscode.Range(place.line - 1, start, place.line - 1, end));
}

const referenceProvider = {
    async provideReferences(document, position) {
        if (document.uri.scheme !== "file")
            return null;
        const file = document.uri.fsPath;
        const lineText = document.lineAt(position.line).text;
        const answer = await lib.query(compilerPath(), lib.findProject(projectFiles, file), file, position.line + 1,
            lib.byteColumn(lineText, position.character), dirtyDocuments(), tempDir, ["--references"]);
        if (!answer || !answer.references)
            return null;
        return answer.references.map(locationOf);
    },
};

// ---------------------------------------------------------------------------
// Rename (F2)
// ---------------------------------------------------------------------------

async function renameAnswer(document, position) {
    if (document.uri.scheme !== "file")
        throw new Error("Only a CShift file on disk can be renamed in.");
    const file = document.uri.fsPath;
    const lineText = document.lineAt(position.line).text;
    const answer = await lib.query(compilerPath(), lib.findProject(projectFiles, file), file, position.line + 1,
        lib.byteColumn(lineText, position.character), dirtyDocuments(), tempDir, ["--rename"]);
    if (!answer || !answer.at)
        throw new Error("There is no name to rename here.");
    if (!answer.rename)
        throw new Error("Renaming needs cshiftc 0.39 or later ('cshift.compilerPath').");
    if (answer.rename.error)
        throw new Error("This cannot be renamed: " + answer.rename.error + ".");
    const start = lib.characterOf(lineText, answer.at.col);
    const end = lib.characterOf(lineText, answer.at.col + answer.at.length);
    return { answer, range: new vscode.Range(position.line, start, position.line, end) };
}

const renameProvider = {
    async prepareRename(document, position) {
        const { range } = await renameAnswer(document, position);
        return { range, placeholder: document.getText(range) };
    },
    async provideRenameEdits(document, position, newName) {
        const problem = lib.renameProblem(newName);
        if (problem.length > 0)
            throw new Error(problem);
        const { answer, range } = await renameAnswer(document, position);
        const result = lib.renameEdits(answer.rename.places, document.getText(range), lineOf);
        if (result.problem.length > 0)
            throw new Error(result.problem);
        const edit = new vscode.WorkspaceEdit();
        for (const e of result.edits)
            edit.replace(vscode.Uri.file(e.file), new vscode.Range(e.line, e.start, e.line, e.end), newName);
        return edit;
    },
};

const symbolKinds = {
    struct: vscode.SymbolKind.Struct, interface: vscode.SymbolKind.Interface, enum: vscode.SymbolKind.Enum,
    union: vscode.SymbolKind.Class, function: vscode.SymbolKind.Function, method: vscode.SymbolKind.Method,
    field: vscode.SymbolKind.Field, enumMember: vscode.SymbolKind.EnumMember, constant: vscode.SymbolKind.Constant,
    variable: vscode.SymbolKind.Variable,
};

function documentSymbol(document, s) {
    const line = Math.max(0, Math.min(document.lineCount - 1, s.line - 1));
    const text = document.lineAt(line).text;
    const start = lib.characterOf(text, s.col);
    const range = new vscode.Range(line, 0, line, text.length);
    const selection = new vscode.Range(line, start, line, Math.min(text.length, start + s.name.length));
    const symbol = new vscode.DocumentSymbol(s.name, "", symbolKinds[s.kind] || vscode.SymbolKind.Variable, range, selection);
    symbol.children = (s.children || []).map((c) => documentSymbol(document, c));
    return symbol;
}

const symbolProvider = {
    async provideDocumentSymbols(document) {
        if (document.uri.scheme !== "file")
            return null;
        const file = document.uri.fsPath;
        const symbols = await lib.outline(compilerPath(), lib.findProject(projectFiles, file), file, dirtyDocuments(), tempDir);
        return symbols ? symbols.map((s) => documentSymbol(document, s)) : null;
    },
};

const completionKinds = {
    field: vscode.CompletionItemKind.Field, method: vscode.CompletionItemKind.Method,
    enumMember: vscode.CompletionItemKind.EnumMember, property: vscode.CompletionItemKind.Property,
    constant: vscode.CompletionItemKind.Constant,
};

const completionProvider = {
    async provideCompletionItems(document, position) {
        if (document.uri.scheme !== "file")
            return null;
        const file = document.uri.fsPath;
        const context = lib.memberContext(document.getText(), document.offsetAt(position));
        if (!context)
            return null;
        // the program with the text after the '.' taken out, as an unsaved text of this file
        const dirty = dirtyDocuments().filter((d) => lib.samePath(d.file) !== lib.samePath(file));
        dirty.push({ file, text: context.text });
        const lineText = context.text.split(/\r?\n/)[context.line - 1] || "";
        const answer = await lib.query(compilerPath(), lib.findProject(projectFiles, file), file, context.line,
            lib.byteColumn(lineText, context.nameColumn - 1), dirty, tempDir, ["--members"]);
        if (!answer || !answer.members)
            return null;
        return answer.members.map((m) => {
            const item = new vscode.CompletionItem(m.name, completionKinds[m.kind] || vscode.CompletionItemKind.Text);
            item.detail = m.detail;
            return item;
        });
    },
};

// ---------------------------------------------------------------------------
// Errors
// ---------------------------------------------------------------------------

async function checkDocument(document) {
    if (document.languageId !== "cshift" || document.uri.scheme !== "file")
        return;
    const file = document.uri.fsPath;
    const project = lib.findProject(projectFiles, file);
    const program = project || file;
    const result = await lib.check(compilerPath(), project, file, dirtyDocuments(), tempDir);
    if (result.failed) {
        reportMissingCompiler(result.error);
        return;
    }
    // the errors of this program replace its earlier ones
    const byFile = new Map();
    for (const d of result.diagnostics) {
        const key = lib.samePath(d.file);
        if (!byFile.has(key))
            byFile.set(key, { file: d.file, items: [] });
        const text = lineOf(d.file, d.line);
        const start = Math.max(0, lib.characterOf(text, d.col));
        const range = new vscode.Range(d.line - 1, start, d.line - 1, text.length === 0 ? Number.MAX_SAFE_INTEGER : lib.errorRangeEnd(text, start));
        const item = new vscode.Diagnostic(range, d.message, d.severity === "warning" ? vscode.DiagnosticSeverity.Warning : vscode.DiagnosticSeverity.Error);
        item.source = "cshiftc";
        byFile.get(key).items.push(item);
    }
    for (const old of checkedFiles.get(program) || []) {
        if (!byFile.has(lib.samePath(old)))
            diagnostics.delete(vscode.Uri.file(old));
    }
    for (const entry of byFile.values())
        diagnostics.set(vscode.Uri.file(entry.file), entry.items);
    if (!byFile.has(lib.samePath(file)))
        diagnostics.delete(document.uri);
    checkedFiles.set(program, [...byFile.values()].map((e) => e.file));
}

// A check after the user stopped typing for a moment.
function scheduleCheck(document) {
    if (document.languageId !== "cshift" || !settings().get("checkWhileTyping"))
        return;
    const key = document.uri.toString();
    clearTimeout(pending.get(key));
    pending.set(key, setTimeout(() => {
        pending.delete(key);
        checkDocument(document);
    }, settings().get("checkDelay") || 700));
}

// ---------------------------------------------------------------------------
// Debugging: F5 builds the program with -g -O0 and runs it under lldb (the CodeLLDB extension)
// ---------------------------------------------------------------------------

const codeLldb = "vadimcn.vscode-lldb";
let extensionPath = "";
let buildOutput = null;

function output() {
    if (!buildOutput)
        buildOutput = vscode.window.createOutputChannel("CShift");
    return buildOutput;
}

const debugProvider = {
    provideDebugConfigurations() {
        return [{ type: "cshift", request: "launch", name: "Debug CShift program", project: "${workspaceFolder}" }];
    },

    async resolveDebugConfiguration(folder, config) {
        // F5 without a launch.json: the program of the active CShift file
        if (!config.type && !config.request) {
            const editor = vscode.window.activeTextEditor;
            if (!editor || editor.document.languageId !== "cshift")
                return config;
            config = { type: "cshift", request: "launch", name: "Debug CShift program" };
        }
        if (!vscode.extensions.getExtension(codeLldb)) {
            const choice = await vscode.window.showErrorMessage("CShift: debugging needs the CodeLLDB extension (" + codeLldb + ").",
                "Install CodeLLDB");
            if (choice)
                await vscode.commands.executeCommand("workbench.extensions.installExtension", codeLldb);
            return undefined;
        }
        const editor = vscode.window.activeTextEditor;
        const active = editor && editor.document.languageId === "cshift" && editor.document.uri.scheme === "file"
            ? editor.document.uri.fsPath : null;
        const target = lib.debugTarget(projectFiles, active, config.project);
        if (!target) {
            vscode.window.showErrorMessage("CShift: no program to debug (open a .cshift file, or set \"project\" in launch.json).");
            return undefined;
        }
        await vscode.workspace.saveAll(false);
        const build = lib.debugBuild(target);
        const channel = output();
        channel.appendLine("> " + compilerPath() + " " + build.args.join(" "));
        const result = await lib.run(compilerPath(), build.args, build.cwd, 600000);
        channel.append(result.stdout + result.stderr);
        if (result.code !== 0) {
            channel.show(true);
            if (result.code === -1)
                reportMissingCompiler(result.error);
            else
                vscode.window.showErrorMessage("CShift: the debug build failed (see the output 'CShift').");
            return undefined;
        }
        return lib.lldbConfiguration(config, build, lib.findLldbScript(extensionPath, compilerPath()));
    },
};

// ---------------------------------------------------------------------------

async function activate(context) {
    extensionPath = context.extensionPath || __dirname;
    diagnostics = vscode.languages.createDiagnosticCollection("cshift");
    context.subscriptions.push(diagnostics);
    await refreshProjects();

    const watcher = vscode.workspace.createFileSystemWatcher("**/cshift.json");
    watcher.onDidCreate(refreshProjects);
    watcher.onDidDelete(refreshProjects);
    context.subscriptions.push(watcher);

    const selector = { language: "cshift", scheme: "file" };
    context.subscriptions.push(
        vscode.languages.registerHoverProvider(selector, hoverProvider),
        vscode.languages.registerDefinitionProvider(selector, definitionProvider),
        vscode.languages.registerReferenceProvider(selector, referenceProvider),
        vscode.languages.registerRenameProvider(selector, renameProvider),
        vscode.languages.registerDocumentSymbolProvider(selector, symbolProvider),
        vscode.languages.registerCompletionItemProvider(selector, completionProvider, "."),
        vscode.workspace.onDidOpenTextDocument(checkDocument),
        vscode.workspace.onDidSaveTextDocument(checkDocument),
        vscode.workspace.onDidChangeTextDocument((e) => scheduleCheck(e.document)),
        vscode.workspace.onDidChangeConfiguration((e) => {
            if (e.affectsConfiguration("cshift.compilerPath"))
                warnedMissing = false;
        }),
        vscode.debug.registerDebugConfigurationProvider("cshift", debugProvider),
        vscode.commands.registerCommand("cshift.checkProgram", () => {
            const editor = vscode.window.activeTextEditor;
            if (editor)
                checkDocument(editor.document);
        }));
    vscode.workspace.textDocuments.forEach(checkDocument);
}

function deactivate() {
    try {
        fs.rmSync(tempDir, { recursive: true, force: true });
    } catch (e) {
        // nothing to clean up
    }
}

module.exports = { activate, deactivate };

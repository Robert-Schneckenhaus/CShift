#!/usr/bin/env python3
"""A stand-in for `claude -p --output-format json` (Claude Code), for testing the cockpit's subscription mode.

It reads the question from stdin, starts the MCP server named in --mcp-config (the cockpit itself, `cockpit mcp`),
talks MCP with it like Claude Code does (initialize, tools/list, tools/call) and prints a result as JSON.
Question with "lösch": deletes note 1 (needs the user's confirmation) and creates a reminder; else creates a note.
Each run appends its arguments and what it did to $FAKE_LOG (one JSON line).
"""
import json, os, subprocess, sys

args = sys.argv[1:]
def value(flag):
    return args[args.index(flag) + 1] if flag in args else None

question = sys.stdin.read()
config = json.load(open(value("--mcp-config")))["mcpServers"]["cockpit"]
assert os.path.exists(value("--system-prompt-file"))
allowed = []
if "--allowedTools" in args:
    i = args.index("--allowedTools") + 1
    while i < len(args) and not args[i].startswith("--"):
        allowed.append(args[i]); i += 1

server = subprocess.Popen([config["command"]] + config["args"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          env={**os.environ, **config.get("env", {})}, text=True)
next_id = 0
def request(method, params):
    global next_id
    next_id += 1
    server.stdin.write(json.dumps({"jsonrpc": "2.0", "id": next_id, "method": method, "params": params}) + "\n")
    server.stdin.flush()
    answer = json.loads(server.stdout.readline())
    assert answer["id"] == next_id, answer
    return answer

init = request("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "fake", "version": "1"}})
server.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n")
server.stdin.flush()
tools = [t["name"] for t in request("tools/list", {})["result"]["tools"]]
unknown = request("no/such/method", {})

results = []
def call(name, arguments):
    r = request("tools/call", {"name": name, "arguments": arguments})["result"]
    results.append({"name": name, "error": r["isError"], "text": r["content"][0]["text"]})

if "lösch" in question.lower():
    call("notes", {"action": "delete", "id": 1})
    call("reminders", {"action": "create", "text": "Tee trinken", "due": "2030-01-01T09:00"})
else:
    call("notes", {"action": "create", "title": "Vom Abo", "text": "über Claude Code angelegt"})
server.stdin.close()
server.wait()

with open(os.environ["FAKE_LOG"], "a") as f:
    f.write(json.dumps({"args": args, "question": question, "allowed": allowed, "tools": tools,
                        "server": init["result"]["serverInfo"]["name"], "unknown_error": unknown["error"]["code"],
                        "results": results}) + "\n")
session = (value("--resume") or "fake-session") + "+"
text = "Fertig: " + "; ".join(("FEHLER " if r["error"] else "") + r["text"].split("\n")[0] for r in results)
print(json.dumps({"type": "result", "subtype": "success", "is_error": False, "result": text,
                  "session_id": session, "total_cost_usd": 0.02}))

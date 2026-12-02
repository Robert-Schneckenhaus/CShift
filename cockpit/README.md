# Claude Cockpit

Ein persönlicher Organizer mit Claude als Assistent, geschrieben in CShift. Version 0.3: Notizen und Erinnerungen,
Claude mit Tool-Aufrufen – über einen API-Schlüssel oder das Claude-Abo (Claude Code) –, Spracheingabe (lokal mit
whisper.cpp), Push aufs Handy über ntfy. Das Konzept und der Fahrplan stehen in [KONZEPT.md](KONZEPT.md).

![Die Startseite](docs/heute.png)

## Was geht schon

- **Fenster** mit Heute-Ansicht, Notizen, Erinnerungen, Tools, Protokoll und Einstellungen; rechts der Assistent.
- **Claude** (Modell `claude-opus-5-5`) bedient die Tools selbst: „Erinnere mich morgen um 9 an den Zahnarzt“,
  „Timer 12 Minuten“, „Notiere: …“, „Was steht diese Woche an?“. Vor dem Löschen fragt das Cockpit nach (pro Tool
  einstellbar). Der Aufruf läuft in einem Thread, das Fenster bleibt bedienbar. Zwei Verbindungen:
  - **Claude Code (Abo):** ohne API-Schlüssel, über das Claude-Abo, mit dem Claude Code angemeldet ist (siehe unten).
  - **API-Schlüssel:** die Messages API direkt; etwas schneller, wird pro Token bezahlt.
- **Spracheingabe:** F2 oder „Sprechen“ startet die Aufnahme, Stille (1,5 s) oder ein zweiter Druck beendet sie;
  F2 *halten* heißt: sprechen, solange gedrückt. Erkannt wird auf dem eigenen PC mit whisper.cpp, ohne Internet; der
  Text geht direkt an Claude (abschaltbar). Auf der Konsole: `cockpit sprich` und `cockpit diktat`.
- **Tools mit Tags:** jedes Tool hat Tags, eine Rückfrage-Stufe und lässt sich abschalten. Ein *Modus* (z. B.
  `zeit`) legt fest, welche Tools Claude bekommt.
- **Erinnerungen** einmalig oder wiederkehrend (täglich, werktags, wöchentlich, monatlich, jährlich), mit Dialog, Ton
  und Push aufs Handy; erledigen, um 10 Minuten oder eine Stunde verschieben.
- **Handy (ntfy):** Erinnerungen und Antworten kommen als Push. Was man in den Eingangskanal schreibt, landet im
  Cockpit: `Notiz: …` wird direkt eine Notiz, alles andere beantwortet Claude per Push.
- **Helles und dunkles Design**, oder automatisch wie Windows („App-Modus“). Der Knopf unten in der Navigation
  oder Strg+D schaltet um, die Wahl wird sofort gespeichert. Unter Windows wird auch die Titelleiste dunkel.
- **Protokoll** aller Tool-Aufrufe (Fenster, Claude, Handy), auch in `protokoll.log`.
- **Kommandozeile** für alles ohne Fenster, und `cockpit wache` als Dienst ohne Bildschirm.

## Bauen und starten

Es braucht `cshiftc` aus diesem Repository (die Standardbibliothek mit `System.Net.Http` ist neuer als Release 0.41):

```
cshiftc run cockpit                 # Linux
cshiftc build cockpit               # Windows: cockpit\bin\cockpit.exe
```

Unter *Einstellungen → Claude* die Verbindung wählen: *Claude Code (Abo)* oder *API-Schlüssel* (eintragen oder
`ANTHROPIC_API_KEY` setzen).

```
cockpit                              Fenster
cockpit frage "Erinnere mich in 20 Minuten an den Tee"
cockpit sprich                       aufnehmen, erkennen, Claude fragen
cockpit diktat                       aufnehmen und den erkannten Text ausgeben
cockpit notizen [Suchbegriff]
cockpit erinnerungen
cockpit tool notes '{"action":"list"}'
cockpit tools
cockpit wache                        ohne Fenster: Erinnerungen und Handy-Eingang
cockpit mcp [tools]                  die Tools als MCP-Server (startet Claude Code selbst)
cockpit bild datei.png [ansicht]     das Fenster als Bild (ohne Bildschirm)
```

## Daten

Alles liegt in einem Ordner: `%APPDATA%\ClaudeCockpit` (Windows), `~/.config/claude-cockpit` (Linux), oder dort, wo
`COCKPIT_HOME` hinzeigt.

| Datei | Inhalt |
|---|---|
| `data.json` | Notizen und Erinnerungen (wird bei jeder Änderung über eine Zwischendatei geschrieben) |
| `settings.json` | Verbindung, API-Schlüssel, Modell, Aufwand, ntfy, Modus, Design (`"theme": "auto"`, `"hell"` oder `"dunkel"`) |
| `tools.json` | Tags, Rückfrage-Stufe und An/Aus der Tools |
| `protokoll.log` | jeder Tool-Aufruf, eine Zeile, tabulatorgetrennt |
| `frage.txt`, `system-prompt.txt`, `mcp.json`, `claude-fehler.txt` | Abo-Modus: die Dateien des letzten Aufrufs von Claude Code |
| `diktat.wav`, `whisper-fehler.txt` | Spracheingabe: die letzte Aufnahme und die Meldungen von whisper.cpp |
| `aktiv.txt`, `bestaetigung*.json/.antwort` | Abo-Modus: Rückfragen zwischen MCP-Server und Fenster |

## Spracheingabe einrichten

Die Sprache wird lokal erkannt, mit [whisper.cpp](https://github.com/ggml-org/whisper.cpp). Die Aufnahme bleibt auf
dem PC. Einmalig:

1. **whisper.cpp:** Unter Windows aus den Releases von whisper.cpp `whisper-bin-x64.zip` laden und entpacken; darin
   liegt `whisper-cli.exe`. Unter Linux selbst bauen (`cmake -B build && cmake --build build --target whisper-cli`)
   oder aus der Paketverwaltung.
2. **Ein Modell** in den Datenordner legen (`%APPDATA%\ClaudeCockpit`), z. B. von
   `https://huggingface.co/ggerganov/whisper.cpp`: `ggml-small.bin` (466 MB) erkennt Deutsch gut, `ggml-base.bin`
   (142 MB) ist schneller und ungenauer. Das Cockpit nimmt das größte `ggml-*.bin` im Datenordner, oder das unter
   *Einstellungen → Spracheingabe* eingetragene.
3. Unter *Einstellungen → Spracheingabe → Befehl* den Pfad zu `whisper-cli` eintragen, wenn er nicht im `PATH` liegt
   (Pfade mit Leerzeichen in Anführungszeichen).

Aufgenommen wird mit 16 kHz mono vom Standard-Mikrofon des Systems (`System.Audio.AudioInput`). Windows fragt beim
ersten Mal, ob das Programm das Mikrofon benutzen darf. Die letzte Aufnahme liegt als `diktat.wav` im Datenordner,
Meldungen von whisper.cpp in `whisper-fehler.txt`.

## Abo-Modus: Claude Code statt API-Schlüssel

Voraussetzung: Claude Code ist installiert und einmal angemeldet (`claude` im Terminal starten, mit dem Claude-Konto
einloggen; `claude --version` muss funktionieren). Dann unter *Einstellungen → Claude → Verbindung* „Claude Code
(Abo)“ wählen und speichern.

So läuft eine Frage:

1. Das Cockpit schreibt die Frage, den Systemprompt und eine MCP-Konfiguration in den Datenordner (`frage.txt`,
   `system-prompt.txt`, `mcp.json`) und startet in einem Thread
   `claude -p --output-format json --tools "" --strict-mcp-config --mcp-config mcp.json --allowedTools mcp__cockpit__… < frage.txt`.
2. Claude Code startet das Cockpit selbst als MCP-Server (`cockpit mcp notes,reminders`). Andere Werkzeuge hat Claude
   Code dabei nicht: keine Shell, keine Dateien, keine anderen MCP-Server, kein CLAUDE.md eines Projekts.
3. Muss eine Aktion bestätigt werden (Löschen), schreibt der MCP-Server `bestaetigung.json`. Das Fenster (oder
   `cockpit frage` auf der Konsole) zeigt die Rückfrage und antwortet mit `bestaetigung-<id>.antwort`. Ohne offenes
   Fenster wird abgelehnt. Das Fenster meldet sich dafür alle 5 Sekunden in `aktiv.txt`.
4. Die Antwort von Claude Code (JSON mit `result` und `session_id`) erscheint im Assistenten. Die nächste Frage geht
   mit `--resume` im selben Gespräch weiter; „Neues Gespräch“ beginnt ein neues.

Der MCP-Server liest und schreibt `data.json` selbst. Das Fenster lädt die Datei neu, sobald sie sich ändert.

**Die Cockpit-Tools in anderen Programmen:** `cockpit mcp` ist ein gewöhnlicher MCP-Server (stdio). In Claude
Desktop (`claude_desktop_config.json`) oder in Claude Code (`claude mcp add cockpit -- <Pfad>\cockpit.exe mcp`)
eingetragen, kann Claude dort die Notizen und Erinnerungen ebenso benutzen. Rückfragen gehen dann an ein offenes
Cockpit-Fenster.

## Handy einrichten

1. Die App **ntfy** installieren (Android, iOS) – oder einen eigenen ntfy-Server betreiben.
2. Im Cockpit unter *Einstellungen → Handy* auf „Zufällige Themen vorschlagen“, speichern.
3. In der ntfy-App das Thema abonnieren, „Testnachricht senden“.
4. Zum Schreiben ans Cockpit in der ntfy-App an das Eingangs-Thema senden.

Auf ntfy.sh kann jeder ein Thema lesen und beschreiben, der seinen Namen kennt. Darum lange zufällige Namen, oder
ein eigener Server mit Zugangstoken. Das Handy erreicht das Cockpit nur, solange es läuft (Fenster oder `wache`).

## Aufbau

| Datei | Inhalt |
|---|---|
| `src/store.cshift` | Notizen, Erinnerungen, Wiederholungen, `data.json` |
| `src/tools.cshift` | Tool-Registry: Tags, Rückfrage, Auswahl nach Modus, Aufruf |
| `src/tool_notes.cshift`, `src/tool_reminders.cshift` | die beiden Tools (JSON-Schemas in `src/schemas/`) |
| `src/claude.cshift` | Messages API: Anfrage, Antwort, Kosten |
| `src/claude_code.cshift` | Abo-Modus: Aufruf von Claude Code, Antwort, Rückfragen über Dateien |
| `src/voice.cshift` | Spracheingabe: Aufnahme, Stille-Erkennung, WAV, whisper.cpp |
| `src/mcp.cshift` | `cockpit mcp`: die Tools als MCP-Server (JSON-RPC über stdin/stdout) |
| `src/app.cshift` | Zustand, Tool-Schleife mit Rückfragen, Erinnerungen, Handy |
| `src/phone.cshift` | ntfy: Push und Eingang |
| `src/ui.cshift` | das Fenster (System.Ui) |
| `src/theme.cshift` | die Farben (hell, dunkel) und welche gilt |
| `src/main.cshift` | Kommandozeile |

Die eingebauten Funktionen sind Tools im selben Format wie spätere eigene: Was das Fenster tut, geht durch dieselben
Tool-Aufrufe wie bei Claude und steht im selben Protokoll.

## Tests

```
cockpit/tests/run.sh cshiftc
```

Das Skript führt die Unit-Tests aus (`test`-Blöcke in den Quellen). Danach läuft ein ganzes Gespräch mit Tool-Aufrufen,
Rückfrage und Ablehnung gegen `tests/fake_claude.py`, einen nachgebauten API-Server auf 127.0.0.1. Die
Handy-Anbindung wird gegen `tests/fake_ntfy.py` geprüft. Der Abo-Modus läuft gegen `tests/fake_claude_code.py`: Das
Skript tut, was Claude Code tut. Es startet den echten MCP-Server aus `mcp.json` und ruft die Tools über MCP auf,
einschließlich Rückfrage und Ablehnung. Die Spracheingabe nimmt (unter Linux) von ALSAs Datei-Plugin auf und lässt
`tests/fake_whisper.py` die WAV-Datei prüfen. Dafür braucht es weder einen Schlüssel noch Internet.

## Grenzen von 0.1

- Notizen werden im Fenster einzeilig bearbeitet (Absatz = `¶`), weil `System.Ui` noch kein mehrzeiliges Textfeld hat.
- Spracheingabe nur im Fenster und auf der Konsole, nicht als globales Tastenkürzel, wenn das Fenster im Hintergrund
  ist (dafür braucht `System.Ui` noch `RegisterHotKey`). Antworten werden noch nicht vorgelesen.
- Die Mikrofon-Aufnahme unter Windows (waveIn) ist kompiliert, aber noch nicht mit einem echten Mikrofon getestet.
- Unter Windows öffnet sich neben dem Fenster eine Konsole (CShift baut noch keine Programme für das GUI-Subsystem).
- Der API-Schlüssel steht im Klartext in `settings.json` (später: Windows-Anmeldeinformationsverwaltung).
- Abo-Modus unter Windows: Liegt der Datenordner unter einem Pfad mit Umlauten (Benutzername „Jörg“), kann der Aufruf
  von Claude Code scheitern, weil `cmd.exe` die Befehlszeile in der ANSI-Codepage liest. Abhilfe: `COCKPIT_HOME` auf
  einen Ordner ohne Umlaute setzen.
- Rückfragen lassen sich vom Handy aus noch nicht bestätigen; das Cockpit lehnt solche Aktionen dann ab.
- „Automatisch“ beim Design kennt nur die Einstellung von Windows; unter Linux bleibt es dann hell.
- Windows-Build: kompiliert und linkt (WinHTTP, Win32), wurde aber noch nicht auf einem echten Windows gestartet.

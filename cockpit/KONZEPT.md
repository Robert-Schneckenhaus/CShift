# Claude Cockpit – Konzept (v0.2)

Ein Desktop-Tool (zuerst Windows), in dem ein Sprachassistent auf Basis von Claude Termine, Erinnerungen, Timer,
Notizen, Todos und Listen verwaltet und eine erweiterbare, getaggte Toolsammlung nutzt – alles in einer Oberfläche.

---

## 0. Entscheidungen (2.12.2026)

| Frage | Entscheidung | Folge |
|---|---|---|
| Assistent für eigene Tools oder Fernsteuerung von Claude Code? | **beides** | Assistent mit eigenen Tools, wahlweise über die Messages API (Schlüssel) oder über **Claude Code mit dem Abo** (0.2: `claude -p` mit dem Cockpit als MCP-Server). Später: Claude-Code-Sitzungen in Projekten als Tool. |
| Termine/Todos eigen oder synchronisiert? | **nur in der App** | eigene Datenhaltung (`data.json`), kein Kalender-Sync; Export (iCal, Markdown) später, damit nichts eingesperrt ist |
| Handy? | **ja** | über **ntfy**: Push für Erinnerungen und Antworten, ein Eingangs-Thema für Nachrichten ans Cockpit – ohne eigene Handy-App |
| Technik | **CShift**, die Sprache wird erweitert, wo nötig | erste Erweiterung: `System.Net.Http` (WinHTTP/libcurl) in der Standardbibliothek |
| Erste Tools | **Notizen, Erinnerung** | beide fertig in 0.1; weitere später |

Stand der Umsetzung: siehe [README.md](README.md). Was die Sprache als Nächstes braucht: mehrzeiliges Textfeld,
Mikrofon-Eingabe, GUI-Subsystem unter Windows, HTTP unter macOS ([Todo.md](../Todo.md)).

---

## 1. Leitidee

> **Alles ist ein Tool.** Auch die eingebauten Funktionen („Erinnerung anlegen“, „Film zur Liste hinzufügen“) sind
> Tools im selben Format wie die selbst ergänzten. Claude bekommt pro Anfrage die passenden Tools vorgelegt und ruft sie
> auf. Die Oberfläche ist nur eine zweite, gleichberechtigte Bedienung derselben Tools.

Daraus folgt: Es gibt **einen** Mechanismus (Tool-Aufruf mit Schema, Rechte, Protokoll), egal ob per Sprache, Tastatur
oder Klick ausgelöst. Das hält das System klein und macht jede neue Funktion sofort sprachsteuerbar.

---

## 2. Funktionsumfang

### 2.1 Sprachsteuerung
- **Push-to-Talk** per globalem Hotkey (z. B. `Strg+Leertaste` gedrückt halten) – Start-Variante, zuverlässig, kein
  Dauer-Mikrofon.
- Später optional **Wake-Word** („Hey Cockpit“), lokal erkannt (openWakeWord / Porcupine) – nichts verlässt den PC,
  bevor das Wort fällt.
- **Spracherkennung (STT):** lokal mit whisper.cpp (Deutsch gut, offline, kostenlos; braucht etwas CPU/GPU) oder
  Cloud-STT als Option.
- **Sprachausgabe (TTS):** lokal mit Piper (deutsche Stimmen) oder Windows-eigenes SAPI; Antworten kurz halten.
- **Text-Eingabe** immer gleichwertig: Eine Befehlszeile à la Spotlight (`Alt+Leertaste`) für leise Umgebungen.
- **Bestätigungskarte** statt blindem Ausführen: „Erinnerung *Zahnarzt anrufen*, morgen 9:00 – OK?“ mit
  Rückgängig-Knopf für 10 Sekunden.

### 2.2 Zeit: Termine, Erinnerungen, Timer
- Termine (Start/Ende, Ort, Wiederholung nach RRULE), Erinnerungen (Zeitpunkt, optional wiederkehrend), Timer
  (Countdown, benannt, mehrere parallel), Wecker.
- Natürliche Sprache: „Erinnere mich jeden zweiten Dienstag ans Altpapier“, „Timer 12 Minuten Nudeln“.
- Benachrichtigung über **Windows-Toasts** + Ton + optional Sprachansage; Schlummern per Toast-Knopf oder Sprache.
- Läuft als **Tray-App** im Hintergrund, damit Erinnerungen auch bei geschlossenem Fenster feuern.

### 2.3 Notizen & Todos
- Notizen in **Markdown**, mit Tags und Volltextsuche; Diktat „Notiz: …“ landet in einer Inbox.
- Todos mit Fälligkeit, Priorität, Projekt/Tag, Unteraufgaben; Todo mit Datum erzeugt automatisch eine Erinnerung.

### 2.4 Listen
- **Generische Listen mit eigenem Schema**: Bücher (Autor, Status gelesen/lese/will lesen, Bewertung), Filme (Jahr,
  gesehen, wo streamen), Einkauf, Geschenkideen …
- Listen-Vorlagen mitliefern; neue Liste per Sprache: „Leg eine Liste Brettspiele an mit Spieleranzahl und Dauer“ –
  Claude schlägt das Schema vor.
- Optional Anreicherung: Claude ergänzt Autor/Jahr/Kurzbeschreibung (Web-Suche-Tool).

### 2.5 Toolsammlung
Ein **Tool** ist ein Eintrag mit:

| Feld | Bedeutung |
|---|---|
| `name`, `beschreibung` | Was das Tool tut – Claude wählt danach aus |
| `tags` | z. B. `datei`, `web`, `foto`, `arbeit`, `privat`, `gefährlich` |
| `eingabe_schema` | JSON-Schema der Parameter |
| `art` | `skript` (PowerShell/Python), `programm` (exe mit Argumenten), `http` (API-Aufruf), `mcp` (MCP-Server), `prompt` (Prompt-Vorlage), `intern` (eingebaut) |
| `rechte` | `frei` / `bestätigen` / `nie automatisch` |
| `version`, `quelle` | selbst geschrieben, importiert, von Claude erzeugt |

**Wichtigste Designentscheidung:** Als Austauschformat für externe Tools **MCP (Model Context Protocol)** verwenden.
Damit funktioniert jede vorhandene MCP-Integration (Dateisystem, Browser, GitHub, Home Assistant, …) sofort, und eigene
Tools sind auch in Claude Code/Claude Desktop nutzbar. Skripte und exe-Programme werden vom Cockpit selbst in dasselbe
Schema verpackt.

**Tool-Auswahl per Tags (zweistufig):**
1. *Vorfilter:* Aus der Anfrage (oder einem gewählten „Modus“ wie *Arbeit*, *Haushalt*) ergeben sich Tags → nur Tools
   mit passenden Tags kommen in Frage. Tags mit Ausschlusswirkung (`gefährlich`, `arbeit` im Privatmodus) filtern
   heraus.
2. *Feinauswahl:* Claude sieht Namen + Beschreibung der verbleibenden Tools und lädt nur die benötigten vollständig
   (Claude-API-Funktion „Tool Search“ mit `defer_loading` – spart Tokens bei großen Sammlungen).

**Tools wachsen lassen:** „Bau mir ein Tool, das alle PDFs im Download-Ordner nach Datum umbenennt“ → Claude schreibt
das Skript, schlägt Tags/Schema vor, testet es im Probelauf, **du gibst es frei**, es landet in der Sammlung.

### 2.6 Die Oberfläche („Cockpit“)
```
┌───────────────┬──────────────────────────────────────┬──────────────────┐
│ Navigation    │  Hauptbereich                        │  Assistent       │
│  Heute        │  (Kalender / Liste / Notiz / Tool)   │  Gesprächsverlauf│
│  Kalender     │                                      │  Bestätigungs-   │
│  Todos        │                                      │  karten          │
│  Notizen      │                                      │  🎤 Push-to-Talk │
│  Listen  ▸    │                                      │                  │
│  Tools        │                                      │                  │
│  Protokoll    │                                      │                  │
├───────────────┴──────────────────────────────────────┴──────────────────┤
│ Statusleiste: laufende Timer · nächste Erinnerung · Mikrofon · Kosten    │
└─────────────────────────────────────────────────────────────────────────┘
```
- **Heute-Ansicht** als Startseite: Termine, fällige Todos, laufende Timer, Inbox.
- **Protokoll:** jeder Tool-Aufruf mit Eingabe, Ergebnis, Zeit und Kosten – nachvollziehbar und rückgängig machbar.

---

## 3. Architektur

```
 Mikrofon ─▶ Wake-Word/PTT ─▶ STT (whisper.cpp) ─┐
 Tastatur/Befehlszeile ──────────────────────────┤
                                                 ▼
                                    ┌──────── Orchestrator ────────┐
                                    │ Kontext (Datum, Modus, Heute)│
                                    │ Tag-Vorfilter → Toolauswahl  │
                                    │ Claude API (Tool-Use-Schleife)│
                                    │ Rechteprüfung / Bestätigung  │
                                    └──────┬───────────────┬───────┘
                                           ▼               ▼
                                   Tool-Registry      TTS / UI-Antwort
                       ┌───────────┬──────┴─────┬────────────┐
                    intern     Skript/exe      HTTP        MCP-Server
                (Kalender,   (Sandbox, Timeout)
                 Todos, …)
                       ▼
                 SQLite (lokal)  +  Scheduler (Erinnerungen/Timer)  →  Windows-Toasts
```

- **Daten lokal** in einer SQLite-Datei (Notizen zusätzlich als Markdown-Dateien möglich → kompatibel mit Obsidian).
- **Scheduler** unabhängig von Claude: Erinnerungen feuern auch ohne Internet.
- **Claude-Anbindung:** Messages API mit Tool Use; Modell `claude-opus-5-5` als Standard. Für Kosten/Latenz könnte
  später ein schnelleres Modell einfache Befehle übernehmen – das ist eine bewusste Entscheidung, keine Voreinstellung.
- **API-Schlüssel** im Windows Credential Manager, nicht in einer Konfigurationsdatei.
- **Prompt-Caching** für Systemprompt + Toolliste (stabile Reihenfolge), damit jede Sprachanfrage billig und schnell
  bleibt.

### 3.1 Technologie-Optionen (entschieden: CShift)

| Option | Vorteile | Nachteile |
|---|---|---|
| **A: Tauri 2 (Rust-Kern) + Web-UI (TypeScript)** – *Empfehlung* | klein, schnell, native Tray/Hotkeys/Toasts, später macOS/Linux, große UI-Freiheit | zwei Sprachen |
| B: Electron + TypeScript | sehr viele fertige Bausteine, offizielles Anthropic-TS-SDK | groß, speicherhungrig |
| C: .NET (WinUI 3/WPF) + C# | sehr gute Windows-Integration, offizielles C#-SDK | Windows-gebunden |
| D: **CShift + System.Ui** | Eigenes Ökosystem, „Dogfooding“ für die Sprache | Es fehlen noch TLS/HTTPS, Mikrofon-Eingabe, Toasts, JSON-Schema-Tooling → viel Infrastrukturarbeit vor dem ersten Nutzen |

Entschieden ist D: Das Cockpit treibt die fehlenden CShift-Bibliotheken voran. HTTPS ist erledigt (WinHTTP unter
Windows, libcurl unter Linux). Als Nächstes folgen Mikrofon (waveIn/ALSA) und ein mehrzeiliges Textfeld.

---

## 4. Erweiterungsideen

1. **Tagesbriefing** morgens per Sprache: Termine, Wetter, fällige Todos, Geburtstage.
2. **Universelle Inbox:** „Merk dir …“ – Claude sortiert später in Notiz/Todo/Liste/Termin.
3. **Routinen/Automationen:** „Wenn ich ‚Feierabend‘ sage: Timer stoppen, Arbeitsnotizen zusammenfassen, Musik an.“
   Routinen sind selbst wieder Tools (Ketten von Tools).
4. **Bildschirm & Zwischenablage:** „Was steht da?“ (Screenshot an Claude), „Fasse den kopierten Text zusammen“.
5. **Gedächtnis:** Claude kennt Vorlieben („Ich mag keine Horrorfilme“) und kann in Notizen/Listen suchen (lokale
   Volltext- bzw. Vektorsuche als Tool).
6. **Integrationen:** Outlook/Google-Kalender, E-Mail-Entwürfe, Home Assistant, Spotify, Dateisystem, Browser.
7. **Mobile Begleitung:** Erinnerungen aufs Handy (Push über ntfy/Telegram-Bot), Diktat unterwegs, das ins Cockpit
   synchronisiert.
8. **Tool-Marktplatz light:** Tools als Datei/Ordner exportieren und teilen; Import mit Sicherheitsprüfung.
9. **Kostenanzeige & Budget:** Tokens/Euro pro Tag, Warnung bei Überschreitung.
10. **Agent-Modus:** längere Aufgaben („Recherchiere drei Staubsauger unter 300 € und leg eine Vergleichsliste an“)
    laufen im Hintergrund mit Fortschrittsanzeige.

---

## 5. Was an der Idee noch nicht ausgereift ist

1. **„Claude steuern“ ist zweideutig.** Meinst du (a) einen Assistenten, der über die Claude-API *deine Cockpit-Tools*
   bedient, oder (b) die Fernsteuerung von *Claude Code / Claude Desktop* (Agenten, die auf dem PC Dateien bearbeiten,
   programmieren)? (a) ist der Kern dieses Konzepts; (b) wäre ein zusätzliches Tool („Starte Claude-Code-Sitzung im
   Projekt X“). Das muss früh entschieden werden.
2. **Die Erinnerungen leben nur auf dem PC.** Ein Wecker, der nur klingelt, wenn der Rechner an ist und du davor sitzt,
   ist für „Erinnere mich um 17 Uhr ans Einkaufen“ oft nutzlos. Entweder Kalender-Sync (Google/Outlook/CalDAV), damit
   das Handy mitklingelt, oder eine Push-Lösung. Ohne das wird das Cockpit eine weitere Insel neben dem Handykalender.
3. **Eigene Daten vs. vorhandene Dienste.** Willst du Termine/Todos *im Cockpit besitzen* oder *bestehende Dienste
   steuern* (Outlook, Google Calendar, Todoist, Notion)? Doppelte Datenhaltung ist die häufigste Falle solcher Projekte.
4. **„Tool“ ist noch nicht definiert.** Ein Link? Ein Skript? Ein Programm? Eine Prompt-Vorlage? Ein MCP-Server? Ohne
   klare Definition (Schema, Ausführung, Rückgabewert) kann Claude Tools nicht zuverlässig benutzen. Vorschlag oben:
   MCP als gemeinsamer Nenner.
5. **Tags allein reichen Claude nicht.** Tags sind gut zum Vorfiltern und für Rechte, aber Claude wählt anhand von
   *Beschreibung + Parametern*. Außerdem verwildern freie Tags (`foto`, `fotos`, `bilder`). Nötig: ein kleines
   Tag-Vokabular, Synonyme, und Tags, die Bedeutung haben (`gefährlich`, `offline`, `kostet-geld`).
6. **Sicherheit bei ausführbaren Tools.** Ein falsch verstandenes Sprachkommando plus ein Tool „Dateien löschen“ ist ein
   echtes Risiko. Braucht: Rechte-Stufen, Bestätigung, Probelauf, Sandbox/Timeout, Protokoll, Rückgängig. Auch
   Prompt-Injection: Ein Tool, das Webseiten liest, darf nicht dazu führen, dass Text auf der Seite andere Tools auslöst.
7. **Datenschutz & Offline.** Notizen, Termine und Spracheingaben gehen an die Claude-API. Was darf das Haus verlassen?
   Was passiert ohne Internet (Timer/Erinnerungen ja, Verstehen von Sprache nein – oder lokales Fallback mit simplen
   Mustern wie „Timer X Minuten“)?
8. **Kosten & Latenz eines Sprachassistenten.** Jede Anfrage ist ein API-Aufruf mit Toolliste. Für „Timer 5 Minuten“
   ist eine Sekunden-Verzögerung und ein paar Cent spürbar. Lösungen: Prompt-Caching, lokaler Schnellpfad für
   Standardbefehle, Kostenanzeige.
9. **Sprach-UX ist schwieriger als Text.** Rückfragen („Welcher Dienstag?“), Fehlerkennung von Namen, Unterbrechen
   („Stopp!“), wann spricht der Assistent, wann zeigt er nur an? Push-to-Talk zuerst, Wake-Word erst wenn der Rest
   sitzt.
10. **Einzelplatz oder mehrere Geräte/Personen?** Sync zwischen PC und Laptop, geteilte Einkaufsliste mit Familie –
    beeinflusst die Datenarchitektur grundlegend (lokal-first mit Sync vs. Server).
11. **Backup & Export.** Wenn hier dein Leben organisiert ist, braucht es automatische Backups und offene Formate
    (Markdown, iCal, CSV), damit du nie eingesperrt bist.

---

## 6. Vorgeschlagener Fahrplan

| Phase | Inhalt | Stand |
|---|---|---|
| **0 – Entscheidungen** | Fragen aus Kapitel 5 klären, Tech-Stack festlegen | ✅ Kapitel 0 |
| **1 – Text-Kern** | Oberfläche, Datenhaltung, Claude mit internen Tools per Texteingabe, Protokoll | ✅ 0.1 (JSON statt SQLite) |
| **2 – Zeit** | Erinnerungen, Timer, Wiederholungen, Scheduler, Handy-Push | ✅ 0.1 (Erinnerungen/Timer); offen: Termine mit Dauer, Windows-Toasts, Tray |
| **3 – Sprache** | Push-to-Talk, Mikrofon in `System.Audio`, whisper.cpp, TTS | ✅ 0.3 (F2, `AudioInput`, whisper.cpp lokal); offen: globales Tastenkürzel, Vorlesen (TTS), Wake-Word |
| **4 – Toolsammlung** | Tool-Registry, Tags, Rechte ✅; offen: Skript-/exe-/MCP-Tools, Tool Search bei vielen Tools, Claude Code als Tool | teilweise |
| **5 – Wachstum** | Todos, Listen, Claude erzeugt Tools, Routinen, Briefing, Export | offen |

---

## 7. Offene Fragen an dich (beantwortet: Kapitel 0)

1. Assistent für eigene Tools (a) oder Fernsteuerung von Claude Code (b) – oder beides?
2. Sollen Termine/Todos im Cockpit leben oder mit Google/Outlook/… synchronisiert werden? Welche Dienste nutzt du?
3. Ist Handy-Benachrichtigung ein Muss?
4. Lokale Spracherkennung (Datenschutz, offline) oder Cloud (einfacher, evtl. genauer)?
5. Welche ersten 5 Tools hättest du gern in der Sammlung? (Hilft, das Tool-Format realistisch zu entwerfen.)
6. Tech-Stack: Tauri/TypeScript (Empfehlung), .NET – oder bewusst in CShift?
7. Nur du, oder auch Familie/mehrere Geräte?

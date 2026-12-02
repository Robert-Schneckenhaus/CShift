#!/usr/bin/env bash
# The tests of the cockpit: the unit tests (cshiftc test) and a whole turn with Claude's tool loop against
# tests/fake_claude.py (a stand-in for the API on 127.0.0.1), through the command line.
#
#   cockpit/tests/run.sh [cshiftc] [more options for cshiftc, e.g. --cc clang --stdlib ../stdlib]
set -euo pipefail
DIR="$(cd "$(dirname "$0")/.." && pwd)"
C="${1:-cshiftc}"
shift || true
cd "$DIR"
"$C" test "$@"
"$C" build "$@"

TMP="$(mktemp -d)"
trap 'kill $SERVER 2>/dev/null || true; rm -rf "$TMP"' EXIT
PORT=$((20000 + RANDOM % 20000))
python3 tests/fake_claude.py "$PORT" "$TMP/requests.jsonl" &
SERVER=$!
sleep 0.5
export COCKPIT_HOME="$TMP/home" COCKPIT_API_URL="http://127.0.0.1:$PORT/v1/messages" ANTHROPIC_API_KEY="test-key"
bin/cockpit tool notes '{"action":"create","title":"Alt","text":"weg damit"}' > /dev/null
# "j": the deletion is confirmed on the console
echo j | bin/cockpit frage "Lösch die alte Notiz und erinnere mich an Tee" > "$TMP/out.txt"
cat "$TMP/out.txt"
fail() { echo "FAIL: $1"; exit 1; }
grep -q "Claude: Erledigt." "$TMP/out.txt" || fail "no final answer"
grep -q "Tool: Notizen: Gelöscht: #1 Alt" "$TMP/out.txt" || fail "the note was not deleted"
grep -q "Tool: Erinnerungen: Angelegt" "$TMP/out.txt" || fail "no reminder"
bin/cockpit notizen | grep -q "Alt" && fail "the note is still there"
bin/cockpit erinnerungen | grep -q "Tee trinken" || fail "the reminder was not saved"
python3 - "$TMP/requests.jsonl" <<'PY'
import json, sys
reqs = [json.loads(l) for l in open(sys.argv[1])]
assert len(reqs) == 2, len(reqs)
h, b = reqs[0]["headers"], reqs[0]["body"]
assert h["x-api-key"] == "test-key" and h["anthropic-version"] == "2026-10-21", h
assert h["anthropic-beta"] == "server-side-fallback-2026-07-01", h
assert b["model"] == "claude-opus-5-5" and [t["name"] for t in b["tools"]] == ["notes", "reminders"], b
second = reqs[1]["body"]["messages"]
assert second[1]["role"] == "assistant" and second[1]["content"][0]["type"] == "thinking"   # sent back unchanged
assert [x["tool_use_id"] for x in second[2]["content"]] == ["toolu_a", "toolu_b"]
print("requests ok")
PY
# "n": the deletion is refused, and Claude is told so
bin/cockpit tool notes '{"action":"create","title":"Bleibt","text":"x"}' > /dev/null
echo n | bin/cockpit frage "nochmal" > "$TMP/out2.txt"
grep -q "Abgelehnt: Notiz" "$TMP/out2.txt" || fail "the refusal was not shown"
python3 - "$TMP/requests.jsonl" <<'PY'
import json, sys
reqs = [json.loads(l) for l in open(sys.argv[1])]
results = reqs[3]["body"]["messages"][2]["content"]
assert results[0]["is_error"] and "abgelehnt" in results[0]["content"], results
print("refusal ok")
PY
# the phone: a reminder that is due goes out as a push, a message in the inbox becomes a note
NPORT=$((PORT + 1))
python3 tests/fake_ntfy.py "$NPORT" "$TMP/ntfy.jsonl" &
NTFY=$!
trap 'kill $SERVER $NTFY 2>/dev/null || true; rm -rf "$TMP"' EXIT
sleep 0.5
cat > "$COCKPIT_HOME/settings.json" <<JSON
{"ntfy_server": "http://127.0.0.1:$NPORT", "ntfy_topic": "handy", "ntfy_inbox": "eingang", "ntfy_token": "geheim"}
JSON
bin/cockpit tool reminders '{"action":"create","text":"Wäsche aufhängen","due":"2020-01-01T08:00"}' > /dev/null
timeout 4 bin/cockpit wache > "$TMP/watch.txt" 2>&1 || true
cat "$TMP/watch.txt"
grep -q "Erinnerung: Wäsche aufhängen" "$TMP/watch.txt" || fail "the reminder did not go off"
bin/cockpit notizen | grep -q "Milch kaufen" || fail "the phone's note is missing"
python3 - "$TMP/ntfy.jsonl" <<'PY'
import json, sys
posts = [json.loads(l) for l in open(sys.argv[1])]
alarm = [p for p in posts if p["body"]["title"] == "Erinnerung"]
assert alarm and alarm[0]["body"]["topic"] == "handy" and "Wäsche aufhängen" in alarm[0]["body"]["message"], posts
assert all(p["auth"] == "Bearer geheim" for p in posts), posts
assert any("Milch kaufen" in p["body"]["message"] for p in posts), posts   # the confirmation of the note
print("phone ok")
PY
# the subscription mode: Claude Code (here tests/fake_claude_code.py) with the cockpit as its MCP server
export FAKE_LOG="$TMP/claude-code.jsonl"
rm -rf "$COCKPIT_HOME"; mkdir -p "$COCKPIT_HOME"
cat > "$COCKPIT_HOME/settings.json" <<JSON
{"backend": "abo", "claude_command": "python3 $DIR/tests/fake_claude_code.py"}
JSON
bin/cockpit tool notes '{"action":"create","title":"Alt","text":"weg damit"}' > /dev/null
echo j | env -u ANTHROPIC_API_KEY bin/cockpit frage "Lösch die alte Notiz und erinnere mich an Tee" > "$TMP/abo.txt" 2>&1
cat "$TMP/abo.txt"
grep -q "Bestätigen: Notiz \"Alt\" löschen" "$TMP/abo.txt" || fail "abo: no confirmation"
grep -q "Claude: Fertig: Gelöscht: #1 Alt" "$TMP/abo.txt" || fail "abo: the note was not deleted"
grep -q "Tool: Erinnerungen: Angelegt" "$TMP/abo.txt" || fail "abo: the tool calls are not shown"
bin/cockpit erinnerungen | grep -q "Tee trinken" || fail "abo: the reminder was not saved"
# refused: the note stays
bin/cockpit tool notes '{"action":"create","title":"Bleibt","text":"x"}' > /dev/null
echo n | env -u ANTHROPIC_API_KEY bin/cockpit frage "lösch sie" > "$TMP/abo2.txt" 2>&1
grep -q "FEHLER Abgelehnt" "$TMP/abo2.txt" || fail "abo: the refusal did not reach Claude Code"
bin/cockpit notizen | grep -q "Bleibt" || fail "abo: the refused note is gone"
python3 - "$FAKE_LOG" <<'PY'
import json, sys
runs = [json.loads(l) for l in open(sys.argv[1])]
assert len(runs) == 2, runs
r = runs[0]
assert r["server"] == "cockpit" and r["tools"] == ["notes", "reminders"], r
assert r["allowed"] == ["mcp__cockpit__notes", "mcp__cockpit__reminders"], r
assert r["unknown_error"] == -32601, r
assert "--tools" in r["args"] and r["args"][r["args"].index("--tools") + 1] == "", r
assert "--permission-prompts" in r["args"], r
assert r["question"].startswith("["), r["question"]
assert "--resume" not in r["args"], r
print("subscription mode ok")
PY
# speech: ALSA's file plugin as the microphone (a tone, then silence), tests/fake_whisper.py as whisper.cpp
if [ "$(uname -s)" = "Linux" ] && ldconfig -p 2>/dev/null | grep -q libasound.so.2; then
    mkdir -p "$TMP/voice/data"
    python3 -c "
import math, struct
tone = b''.join(struct.pack('<h', int(8000 * math.sin(2 * math.pi * 300 * i / 16000))) for i in range(16000))
open('$TMP/voice/in.raw', 'wb').write(b'\\0\\0' * 4000 + tone + b'\\0\\0' * 48000)"
    printf 'pcm.!default { type file; slave.pcm "null"; file "/dev/null"; infile "%s/in.raw"; format "raw" }\n' "$TMP/voice" > "$TMP/voice/.asoundrc"
    printf 'lmgg' > "$TMP/voice/data/ggml-test.bin"
    echo "{\"whisper_command\": \"python3 $DIR/tests/fake_whisper.py\"}" > "$TMP/voice/data/settings.json"
    HOME="$TMP/voice" COCKPIT_HOME="$TMP/voice/data" timeout 30 bin/cockpit diktat > "$TMP/voice.txt" 2>&1 || true
    cat "$TMP/voice.txt"
    grep -q "Gesagt: Erinnere mich morgen um neun an den Zahnarzt." "$TMP/voice.txt" || fail "speech: no text"
    echo "speech ok"
else
    echo "speech: skipped (no ALSA)"
fi
echo "cockpit tests passed"

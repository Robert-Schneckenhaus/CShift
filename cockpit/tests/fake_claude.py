#!/usr/bin/env python3
"""A stand-in for Claude's Messages API, for testing the cockpit's tool loop without a key or the network.

   python3 tests/fake_claude.py PORT LOGFILE

Turn 1: answers with a tool call that deletes note 1 (needs a confirmation) and one that creates a reminder.
Turn 2: checks that both tool results came back and answers with text.
Every request (headers and body) is appended to LOGFILE as one JSON line, for the test to check.
"""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

port, logfile = int(sys.argv[1]), sys.argv[2]

class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        with open(logfile, "a") as f:
            f.write(json.dumps({"headers": {k.lower(): v for k, v in self.headers.items()}, "body": body}) + "\n")
        last = body["messages"][-1]
        if isinstance(last["content"], str):
            reply = {"type": "message", "role": "assistant", "model": "claude-opus-5-5", "stop_reason": "tool_use",
                     "content": [
                         {"type": "thinking", "thinking": "", "signature": "sig"},
                         {"type": "text", "text": "Ich lösche die Notiz und lege die Erinnerung an."},
                         {"type": "tool_use", "id": "toolu_a", "name": "notes", "input": {"action": "delete", "id": 1}},
                         {"type": "tool_use", "id": "toolu_b", "name": "reminders",
                          "input": {"action": "create", "text": "Tee trinken", "due": "2030-01-01T09:00"}}],
                     "usage": {"input_tokens": 1000, "output_tokens": 100}}
        else:
            ids = sorted(b["tool_use_id"] for b in last["content"] if b["type"] == "tool_result")
            text = "Erledigt." if ids == ["toolu_a", "toolu_b"] else "FEHLER: tool results " + repr(ids)
            reply = {"type": "message", "role": "assistant", "model": "claude-opus-5-5", "stop_reason": "end_turn",
                     "content": [{"type": "text", "text": text}],
                     "usage": {"input_tokens": 1200, "output_tokens": 20, "cache_read_input_tokens": 900}}
        data = json.dumps(reply).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

HTTPServer(("127.0.0.1", port), Handler).serve_forever()

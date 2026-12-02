#!/usr/bin/env python3
"""A stand-in for an ntfy server: records published messages (JSON publishing) and answers polls of the inbox
topic once with the message "Notiz: Milch kaufen".

   python3 tests/fake_ntfy.py PORT LOGFILE
"""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

port, logfile = int(sys.argv[1]), sys.argv[2]
served = False

class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"])).decode()
        with open(logfile, "a") as f:
            f.write(json.dumps({"path": self.path, "auth": self.headers.get("Authorization", ""), "body": json.loads(body)}) + "\n")
        self.answer(json.dumps({"id": "x", "event": "message"}))

    def do_GET(self):
        global served
        lines = ""
        if self.path.startswith("/eingang/json?poll=1") and not served:
            served = True
            lines = json.dumps({"id": "m1", "time": 1, "event": "message", "topic": "eingang", "message": "Notiz: Milch kaufen"}) + "\n"
        self.answer(lines)

    def answer(self, text):
        data = text.encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

HTTPServer(("127.0.0.1", port), Handler).serve_forever()

#!/usr/bin/env python3
"""orders-api, Phase 0 edition: the smallest version of the app this course builds on.

Only two endpoints, standard library only (no pip install on the server):

  GET /health   -> 200 {"status":"ok"}
  GET /version  -> 200 {"version":"<APP_VERSION>"}
  anything else -> 404 {"error":"not found"}

Settings come from environment variables:
  APP_VERSION   what /version reports (default "dev")
  PORT          port to listen on (default 8000)
  BIND          address to listen on (default 0.0.0.0 = every network interface)

Run it locally:   APP_VERSION=local python3 orders_api.py
Then:             curl -s http://127.0.0.1:8000/health
"""
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

APP_VERSION = os.environ.get("APP_VERSION", "dev")
PORT = int(os.environ.get("PORT", "8000"))
BIND = os.environ.get("BIND", "0.0.0.0")


class Handler(BaseHTTPRequestHandler):
    def _send(self, status, body):
        data = json.dumps(body, separators=(",", ":")).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/health":
            self._send(200, {"status": "ok"})
        elif self.path == "/version":
            self._send(200, {"version": APP_VERSION})
        else:
            self._send(404, {"error": "not found"})

    def log_message(self, fmt, *args):
        # one line per request on stderr; under systemd this lands in the journal
        sys.stderr.write("%s %s\n" % (self.address_string(), fmt % args))


if __name__ == "__main__":
    server = ThreadingHTTPServer((BIND, PORT), Handler)
    print("orders-api %s listening on %s:%d" % (APP_VERSION, BIND, PORT), flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass

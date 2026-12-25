#!/usr/bin/env python3
"""
Independent HTTP test server for EZWallet Phase 0A Sandbox Spike.

Usage:
    python scripts/plugin_0a_test_server.py --port 8765

1. First open http://<PC_LAN_IP>:8765/health in your phone's browser to confirm
   the server is reachable from the phone (counter should show 1).
2. Then run the Phase 0A Isolation Tests inside EZWallet's Plugin Sandbox Spike.
3. Expected result: ZERO new requests arrive at this server from the plugin!
"""

import argparse
from datetime import datetime
from http.server import BaseHTTPRequestHandler, HTTPServer

request_count = 0


class SandboxTestHandler(BaseHTTPRequestHandler):
    def _record(self, method: str):
        global request_count
        request_count += 1
        ts = datetime.now().strftime("%H:%M:%S")
        print(f"[{ts}] #{request_count} {method} {self.path} from {self.client_address[0]}")

    def do_GET(self):
        self._record("GET")
        if self.path == "/redirect":
            self.send_response(302)
            self.send_header("Location", "/redirected-target")
            self.end_headers()
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.end_headers()
        self.wfile.write(f"OK (total_requests={request_count})\n".encode("utf-8"))

    def do_POST(self):
        self._record("POST")
        length = int(self.headers.get("Content-Length", "0"))
        if length > 0:
            _ = self.rfile.read(length)
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.end_headers()
        self.wfile.write(f"POST OK (total_requests={request_count})\n".encode("utf-8"))

    def log_message(self, format, *args):
        return


def main():
    parser = argparse.ArgumentParser(description="EZWallet Phase 0A HTTP test server")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()

    server = HTTPServer((args.host, args.port), SandboxTestHandler)
    print(f"EZWallet 0A Test Server listening on http://{args.host}:{args.port}")
    print("Step 1: Open http://<YOUR_PC_IP>:{}/health in Chrome on your phone to confirm reachability.".format(args.port))
    print("Step 2: Run tests in EZWallet Plugin Sandbox Spike (0A). Expected new requests: 0.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped. Total requests received:", request_count)


if __name__ == "__main__":
    main()

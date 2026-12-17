"""Serve tool/aso/listings_v2.json on 127.0.0.1:8765 with CORS, so the Play Console page can load it."""
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

FILE = Path(__file__).parent / 'listings_v2.json'


class H(BaseHTTPRequestHandler):
    def _head(self, code=200):
        self.send_response(code)
        self.send_header('Access-Control-Allow-Origin', 'https://play.google.com')
        self.send_header('Access-Control-Allow-Private-Network', 'true')
        self.send_header('Access-Control-Allow-Methods', 'GET, OPTIONS')
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.end_headers()

    def do_OPTIONS(self):
        self._head(204)

    def do_GET(self):
        self._head()
        self.wfile.write(FILE.read_bytes())

    def log_message(self, *a):
        pass


HTTPServer(('127.0.0.1', 8765), H).serve_forever()

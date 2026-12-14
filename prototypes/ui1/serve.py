"""Serve only this local prototype and its assets."""
import argparse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from ipaddress import ip_address, ip_network
from pathlib import Path

ROOT = Path(__file__).resolve().parent / "site"
ALLOWED = {".html", ".css", ".js", ".png", ".txt"}
PRIVATE = tuple(ip_network(spec) for spec in ("127.0.0.0/8", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))


class Prototype(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def send_head(self):
        client = ip_address(self.client_address[0])
        if not any(client in network for network in PRIVATE):
            self.send_error(403)
            return None
        path = Path(self.translate_path(self.path)).resolve()
        if path == ROOT:
            path = ROOT / "index.html"
        if ROOT not in path.parents or path.suffix.lower() not in ALLOWED or not path.is_file():
            self.send_error(404)
            return None
        return super().send_head()

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        super().end_headers()

    def log_message(self, format, *args):
        pass


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="127.0.0.1", help="Use 0.0.0.0 for trusted LAN devices.")
    parser.add_argument("--port", type=int, default=4173)
    args = parser.parse_args()
    with ThreadingHTTPServer((args.host, args.port), Prototype) as server:
        print(f"PrivateDocs UI-1: {args.host}:{server.server_port}", flush=True)
        server.serve_forever()

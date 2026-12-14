"""Trusted LAN only. Read a heartbeat and serve only the two beta archives."""
import argparse
import json
from ipaddress import IPv4Address, IPv4Interface
import shutil
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from package import SYSTEMS, VERSION, filename


def status(path):
    try:
        if 0 <= time.time() - path.stat().st_mtime < 8:
            data = json.loads(path.read_text())
            players, chapter = data["players"], data["chapter"]
            if type(players) is int and type(chapter) is int and 0 <= players <= 2 and chapter >= 0:
                return dict(online=True, players=players, chapter=chapter)
    except (OSError, ValueError, TypeError, KeyError):
        pass
    return dict(online=False, players=None, chapter=None)


class Handler(BaseHTTPRequestHandler):
    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        path = self.path.partition("?")[0]
        if path == "/":
            body = self.server.page
            mime = "text/html; charset=utf-8"
        elif path == "/status.json":
            body = json.dumps(status(self.server.status)).encode()
            mime = "application/json"
        elif path in self.server.archives:
            try:
                source = IPv4Address(self.client_address[0])
                folder = self.server.downloads
                for lan in self.server.lans:
                    if source in lan.network:
                        folder = folder / str(lan.ip)
                        break
                stream = (folder / self.server.archives[path]).open("rb")
            except OSError:
                self.send_error(404)
                return
            with stream:
                self.headers_for("application/zip", stream.seek(0, 2))
                if self.command == "GET":
                    stream.seek(0)
                    shutil.copyfileobj(stream, self.wfile)
            return
        else:
            self.send_error(404)
            return
        self.headers_for(mime, len(body))
        if self.command == "GET":
            self.wfile.write(body)

    def headers_for(self, mime, size):
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(size))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()


def server(bind, port, downloads, heartbeat, lans=()):
    page = Path(__file__).with_name("index.html").read_text(encoding="utf8")
    http = ThreadingHTTPServer((bind, port), Handler)
    http.status = heartbeat
    http.downloads = downloads
    http.lans = sorted(lans, key=lambda lan: -lan.network.prefixlen)
    http.archives = {}
    for system in SYSTEMS:
        name = filename(system)
        page = page.replace("@" + system, name)
        http.archives["/" + name] = name
    http.page = page.replace("@version", VERSION).encode()
    return http


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--downloads", type=Path, default=Path("dist"))
    parser.add_argument("--status", type=Path, required=True)
    parser.add_argument("--lan", action="append", type=IPv4Interface, default=[], metavar="IP/PREFIX")
    args = parser.parse_args()
    with server(args.bind, args.port, args.downloads, args.status, args.lan) as http:
        http.serve_forever()

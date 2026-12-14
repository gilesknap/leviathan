import json
import os
import tempfile
import threading
import unittest
from http.client import HTTPConnection
from io import BytesIO
from ipaddress import IPv4Interface
from pathlib import Path
from zipfile import ZipFile

from package import SYSTEMS, VERSION, filename, package
from serve import server, status


class BetaTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.heartbeat = self.root / "status.json"

    def test_status(self):
        self.assertFalse(status(self.heartbeat)["online"])
        for body in ("{", "null", '{"players":3,"chapter":2}'):
            self.heartbeat.write_text(body)
            self.assertFalse(status(self.heartbeat)["online"])
        self.heartbeat.write_text('{"players":2,"chapter":1,"secret":"hidden"}')
        self.assertEqual(status(self.heartbeat), dict(online=True, players=2, chapter=1))
        os.utime(self.heartbeat, (1, 1))
        self.assertFalse(status(self.heartbeat)["online"])

    def build(self, directory, address=""):
        directory.mkdir(exist_ok=True)
        for name in ("Leviathan.exe", "Leviathan.x86_64", "NOTICES.txt", "play-preview.sh", "server.txt"):
            (directory / name).write_text("test")
        package(directory, address)

    def check_solo(self, archive, system):
        root = Path(__file__).resolve().parents[1]
        launcher = "play-solo.sh" if system == "Linux" else "play-solo.cmd"
        for name in ("SOLO.md", launcher):
            self.assertEqual(archive.read(name), (root / name).read_bytes())
        if system == "Linux":
            self.assertEqual((archive.getinfo(launcher).external_attr >> 16) & 0o777, 0o755)

    def test_archives(self):
        self.build(self.root)
        with ZipFile(self.root / filename("Site")) as site:
            self.assertEqual(set(site.namelist()), {"serve.py", "package.py", "index.html"})
        for system in SYSTEMS:
            with ZipFile(self.root / filename(system)) as archive:
                self.check_solo(archive, system)
                self.assertNotIn("server.txt", archive.namelist())
                self.assertIn("Leviathan." + SYSTEMS[system], archive.namelist())

    def test_downloads(self):
        lans = [IPv4Interface("127.0.0.2/8"), IPv4Interface("127.0.0.3/24")]
        self.build(self.root)
        for lan in lans:
            self.build(self.root / str(lan.ip), str(lan.ip))
        with server("127.0.0.1", 0, self.root, self.heartbeat, lans) as http:
            thread = threading.Thread(target=http.serve_forever)
            thread.start()
            try:
                def get(path, expected=200):
                    conn = HTTPConnection(*http.server_address, timeout=4)
                    conn.request("GET", path, headers={"X-Forwarded-For": "127.1.0.1"})
                    response = conn.getresponse()
                    self.assertEqual(response.status, expected)
                    return response.read()

                page = get("/")
                for label in (VERSION.encode(), b"play-solo.cmd", b"play-solo.sh", b"SOLO.md"):
                    self.assertIn(label, page)
                self.assertFalse(json.loads(get("/status.json"))["online"])
                get("/../server.txt", 404)
                for system in SYSTEMS:
                    path = "/" + filename(system)
                    with ZipFile(BytesIO(get(path))) as archive:
                        self.check_solo(archive, system)
                        self.assertEqual(archive.read("server.txt"), b"127.0.0.3\n")
                http.lans = [IPv4Interface("127.1.0.1/24")]
                with ZipFile(BytesIO(get(path))) as archive:
                    self.assertNotIn("server.txt", archive.namelist())
            finally:
                http.shutdown()
                thread.join()


if __name__ == "__main__":
    unittest.main()

"""Wrap the verified build outputs, keeping LAN configuration opt-in."""
import os
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

VERSION = "v0.1.0-beta.1"
SYSTEMS = {"Linux": "x86_64", "Windows": "exe"}


def filename(system):
    return f"Leviathan-{VERSION}-{system}.zip"


def package(out, host):
    if host and (len(host) > 253 or any(c.isspace() for c in host)):
        raise ValueError("Expected one server address without whitespace")
    root = Path(__file__).resolve().parents[1]
    site = out / filename("Site")
    temp = site.with_suffix(".tmp")
    with ZipFile(temp, "w", ZIP_DEFLATED) as archive:
        for name in ("serve.py", "package.py", "index.html"):
            archive.write(Path(__file__).with_name(name), name)
    temp.replace(site)
    print(site)
    for system, extension in SYSTEMS.items():
        destination = out / filename(system)
        temp = destination.with_suffix(".tmp")
        with ZipFile(temp, "w", ZIP_DEFLATED, compresslevel=4) as archive:
            for source in (out / f"Leviathan.{extension}", out / "NOTICES.txt",
                           root / "QUICKSTART.md", root / "SOLO.md"):
                archive.write(source, source.name)
            if system == "Linux":
                archive.write(out / "play-preview.sh", "play-preview.sh")
                launcher = ZipInfo.from_file(root / "play-solo.sh", "play-solo.sh")
                launcher.create_system = 3
                launcher.external_attr = 0o100755 << 16
                archive.writestr(launcher, (root / launcher.filename).read_bytes())
            else:
                archive.write(root / "play-solo.cmd", "play-solo.cmd")
            if host:
                archive.writestr("server.txt", host + "\n")
        temp.replace(destination)
        print(destination, "LAN" if host else "public")


if __name__ == "__main__":
    package(Path(os.getenv("LEVIATHAN_OUT", "dist")), os.getenv("LEVIATHAN_SERVER", "").strip())

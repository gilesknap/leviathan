#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export LEVIATHAN_OUT="$(realpath -m "${LEVIATHAN_OUT:-dist}")"
mkdir -p "$LEVIATHAN_OUT"
engine="${GODOT:-godot}"
"$engine" --headless --path game --import
"$engine" --headless --path game --export-release Linux "$LEVIATHAN_OUT/Leviathan.x86_64"
"$engine" --headless --path game --export-release Windows "$LEVIATHAN_OUT/Leviathan.exe"
# Load each embedded pack with the editor, including the Windows resources
# on a Linux build host. Check every collection present in the source.
voice_args=(--packaged)
for collection in pair records; do
    if [[ -f game/voice/$collection.gd ]]; then
        voice_args+=("--$collection")
    fi
done
for ext in x86_64 exe; do
    "$engine" --headless --main-pack "$LEVIATHAN_OUT/Leviathan.$ext" \
        --script "$PWD/tests/voice_catalog.gd" -- "${voice_args[@]}"
done
"$engine" --headless --path game --script ../tests/notices.gd
install -m 755 play-preview.sh "$LEVIATHAN_OUT/play-preview.sh"
python3 - <<'PY'
from os import environ
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

out = Path(environ["LEVIATHAN_OUT"])
for system, extension in (("Linux", "x86_64"), ("Windows", "exe")):
    with ZipFile(out / f"Leviathan-{system}.zip", "w", ZIP_DEFLATED, compresslevel=4) as archive:
        for file in (out / f"Leviathan.{extension}", Path("QUICKSTART.md"), out / "NOTICES.txt"):
            archive.write(file, file.name)
        if system == "Linux":
            archive.write(out / "play-preview.sh", "play-preview.sh")
PY

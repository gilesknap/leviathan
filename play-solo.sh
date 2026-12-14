#!/usr/bin/env bash
set -eu
cd -- "$(dirname -- "$0")"
if [[ -f ./Leviathan.x86_64 ]]; then
    if [[ ! -x ./Leviathan.x86_64 ]]; then
        echo "Run chmod +x Leviathan.x86_64 play-solo.sh and try again." >&2
        exit 1
    fi
    exec ./Leviathan.x86_64 -- --solo
fi
exec "${GODOT:-godot}" --path game -- --solo

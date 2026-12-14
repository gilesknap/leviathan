#!/usr/bin/env bash
# Exercise the packaged launcher contract using source or an extracted Linux beta.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
if [[ -n ${BUILD:-} ]]; then
    export ENGINE="$(realpath "$BUILD")"
    launcher="$(dirname "$ENGINE")/play-solo.sh"
    test -x "$launcher"
else
    ENGINE="$(command -v "${GODOT:-godot}")"
    export ENGINE
    launcher=play-solo.sh
fi
export PROJECT=$PWD
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export XDG_DATA_HOME="$work/data"
save="$XDG_DATA_HOME/godot/app_userdata/Leviathan"
mkdir -p "$save" "$work/ZIP folder"
for name in story calibration preview player player-second; do
    echo "untouched $name" > "$save/$name.cfg"
done
cp "$launcher" "$work/ZIP folder/"
cat > "$work/ZIP folder/Leviathan.x86_64" <<'WRAPPER'
#!/usr/bin/env bash
[[ $# == 2 && $1 == -- && $2 == --solo ]] || exit 1
echo $$ > "$XDG_DATA_HOME/pid"
source_args=()
if [[ -z ${BUILD:-} ]]; then source_args=(--path "$PROJECT/game"); fi
exec "$ENGINE" --headless --fixed-fps 60 "${source_args[@]}" --script "$PROJECT/tests/solo.gd" "$@"
WRAPPER
chmod +x "$work/ZIP folder/Leviathan.x86_64"
timeout 90 "$work/ZIP folder/play-solo.sh" 2>&1 | tee "$work/log"
grep -q '^SOLO COMPLETE' "$work/log"
! grep -E 'ERROR:|ObjectDB instances leaked' "$work/log" || exit 1
if kill -0 "$(cat "$XDG_DATA_HOME/pid")" 2>/dev/null; then exit 1; fi
for name in story calibration preview player player-second; do
    grep -Fxq "untouched $name" "$save/$name.cfg"
done
test -s "$save/solo-player.cfg"

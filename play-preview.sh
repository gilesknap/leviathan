#!/usr/bin/env bash
# Start a loopback preview with independent local saves and client shader caches.
set -eu
cd -- "$(dirname -- "$0")"
exe=./Leviathan.x86_64
[[ -x $exe ]] || { echo "Extract beside Leviathan.x86_64 and run chmod +x Leviathan.x86_64" >&2; exit 1; }
data="${XDG_DATA_HOME:-$HOME/.local/share}/leviathan-preview"
mkdir -p "$data"/{host,human,robot}
port=29419
log=$(mktemp "$data/host/server.XXXXXX")
cleanup() {
    trap '' INT TERM HUP
    # Only this launcher's active jobs, including a client still starting up.
    local pid
    for pid in $(jobs -pr); do
        kill "$pid" 2>/dev/null || true
    done
    wait || true
    rm -f -- "$log"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
XDG_DATA_HOME="$data/host" stdbuf -oL "$exe" --headless -- --server --preview \
    --bind=127.0.0.1 --port="$port" >"$log" 2>&1 &
server=$!

# Do not send either player to a different host already using this port.
for _ in {1..100}; do
    grep -q "^LISTENING $port " "$log" && break
    kill -0 "$server" 2>/dev/null || break
    sleep .1
done
if ! kill -0 "$server" 2>/dev/null || ! grep -q "^LISTENING $port " "$log"; then
    cat "$log" >&2
    echo "Preview host failed. Check UDP $port." >&2
    exit 1
fi
XDG_DATA_HOME="$data/human" "$exe" --resolution 960x540 --position 20,40 -- --port="$port" --join-local &
human=$!
XDG_DATA_HOME="$data/robot" "$exe" --resolution 960x540 --position 300,140 -- --port="$port" --join-local --second &
robot=$!
status=0
wait "$human" || status=$?
wait "$robot" || status=$?
exit "$status"

#!/usr/bin/env bash
# Interrupt only the launcher, leaving it responsible for every child.
set -eu
dir=$(mktemp -d)
trap 'rm -rf -- "$dir"' EXIT
cp "$(dirname "$0")/../play-preview.sh" "$dir/"
cd "$dir"
export XDG_DATA_HOME=$dir
cat > Leviathan.x86_64 <<'STUB'
#!/usr/bin/env bash
echo "$$" >> children
if [[ "$1" == --headless ]]; then
    echo "LISTENING 29419 test"
fi
exec sleep 15
STUB
chmod +x Leviathan.x86_64
bash play-preview.sh &
launcher=$!
for _ in {1..100}; do
    [[ -f children && $(wc -l < children) == 3 ]] && break
    sleep .03
done
kill -TERM "$launcher"
wait "$launcher" && exit 1
[[ $(wc -l < children) == 3 ]]
while read -r pid; do
    if kill -0 "$pid" 2>/dev/null; then
        echo "Child still running: $pid" >&2
        exit 1
    fi
done < children
! compgen -G 'leviathan-preview/host/server.*' >/dev/null || exit 1
echo "Interrupted preview cleaned up both clients and server"

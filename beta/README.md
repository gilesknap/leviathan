# LAN beta distribution

From the repository root with Godot and its export templates installed, run these commands for public archives.

```sh
bash tests/build.sh
env -u LEVIATHAN_SERVER python3 beta/package.py
```

Publish only the three versioned ZIPs under dist. The script accepts LEVIATHAN_OUT like the build. It reads the exported executables, notices, launcher and quick start directly. It never copies arbitrary files from the build directory.

Both versioned game ZIPs include SOLO.md and a launcher for First Breath. Extract the whole archive and run `./play-solo.sh` on Linux or open `play-solo.cmd` on Windows. Solo starts fresh with a local Robot, ignores the LAN host and ends after chapter one. For shared play, launch the game executable directly. At the chapter break either player can finish or both can vote to continue. Rejoining with the same roles resumes the saved second chapter.

For private LAN downloads only, keep a separate output directory. Copy the build products there, then package again with LEVIATHAN_SERVER set to the game host's reachable address. This writes server.txt inside both ZIPs. Never publish those archives. The filenames match the public ones.

```sh
mkdir -p dist/lan
cp dist/Leviathan.exe dist/Leviathan.x86_64 dist/NOTICES.txt dist/play-preview.sh dist/lan/
LEVIATHAN_OUT=dist/lan LEVIATHAN_SERVER="$GAME_HOST" python3 beta/package.py
```

Start the following in separate terminals on the host. Use an absolute path writable by the game and readable by the website for status. Restrict HTTP and UDP 29418 to a trusted LAN. The Python standard library server has no authentication or TLS.

```sh
dist/Leviathan.x86_64 --headless -- --server --story --playtest --status="$PWD/dist/status.json"
python3 beta/serve.py --bind 0.0.0.0 --port 8080 --status "$PWD/dist/status.json" --downloads dist/lan
```

Open the host's HTTP address on port 8080. Keep the beta directory together. The service exposes only the landing page, versioned ZIPs and /status.json. The host replaces its heartbeat every two seconds. Missing, invalid or eight-second-old samples report offline. Players count active inputs, including idle connected clients. Chapter is one-based (zero for calibration) and shows the saved destination at the break.

Run `python3 beta/test_beta.py` for packaging and HTTP checks. Run `PLAYTEST=finish python3 tests/network.py` and repeat with `PLAYTEST=continue` for two real clients, rejoin and host restart. Set GODOT to the editor executable or BUILD to the exported Linux executable.

The Site ZIP contains the service and page at its root. Extract it separately from the downloads folder. To serve different private builds from one website, pass `--lan IP/PREFIX` once per host interface. Each matching client gets both downloads from `<downloads>/<IP>/`, using the interface address exactly as a directory name. The most specific network wins. Unmatched clients get the root archives. When serving multiple networks, keep the public ZIPs at the root and the private copies in the per-address folders. Only the socket peer address is used. Preserve it through the network path, since forwarded headers are ignored. Missing tailored archives return 404.

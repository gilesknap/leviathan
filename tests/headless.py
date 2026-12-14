"""Run standalone Godot checks, treating script errors and hangs as failures."""
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

TESTS = Path(__file__).resolve().parent
SUITE = """
controls ui score story_voice voice_catalog campaign_audio recovery rejoin transitions rides motion companion pulse
cooperation checkpoint paper_fleet preview passage crossing travel travel_rejoin
road_canopy road_sky road_music road_descent road_harbour road_heart
atlas canopy vista vista_robot grove grove_cinema rain prism aerie wing silk whistle cochlea loom
clock eclipse city highstreet tide lowstreet berth springs resonance helm wake horizon
""".split()


def run(name, env):
    script = "vista" if name == "vista_robot" else name
    command = [env.get("GODOT", "godot"), "--headless", "--path", str(TESTS.parent / "game"),
               "--script", str(TESTS / f"{script}.gd")]
    if name == "vista_robot":
        command.extend(["--", "--robot"])
    timeout = 150 if name == "travel" else 60
    try:
        result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                env=env, timeout=timeout)
    except subprocess.TimeoutExpired as error:
        print((error.stdout or b"").decode(errors="replace"), file=sys.stderr)
        raise SystemExit(f"{name} timed out after {timeout} seconds") from None
    # An assertion in a helper can return control to a caller that exits 0.
    if result.returncode or b"ERROR:" in result.stdout or b"ObjectDB instances leaked" in result.stdout:
        print(result.stdout.decode(errors="replace"), file=sys.stderr)
        raise SystemExit(f"{name} failed (Godot exit {result.returncode})")
    print(f"{name} passed", flush=True)


if __name__ == "__main__":
    with TemporaryDirectory() as data:
        for test in sys.argv[1:] or SUITE:
            if test not in SUITE:
                raise SystemExit(f"Unknown test {test}. Choose from {' '.join(SUITE)}")
            run(test, dict(os.environ, XDG_DATA_HOME=data))

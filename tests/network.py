"""Real ENet processes. Run from the repository root with GODOT set."""
import os
import socket
import subprocess
import tempfile
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from link import Link

processes = []
command = ([os.environ["BUILD"]] if "BUILD" in os.environ else
           [os.environ.get("GODOT", "godot"), "--path", "game"])


def launch(name, *args, executable=command):
    log = work / name
    with log.open("w") as output:
        proc = subprocess.Popen(["stdbuf", "-oL", *executable, "--headless", "--", f"--port={port}", *args],
                                stdout=output, stderr=subprocess.STDOUT)
    processes.append((proc, log))
    return proc, log


def wait_for(item, text, timeout=12):
    proc, log = item
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if text in log.read_text():
            print(log.name, text.rstrip(), flush=True)
            return
        if proc.poll() is not None:
            break
        time.sleep(0.05)
    raise AssertionError((text, log.read_text()[-1500:]))


def stop(item):
    proc, _ = item
    proc.terminate()
    proc.wait(timeout=4)


def route():
    # Query the executable under test so an export cannot silently use the
    # working tree's chapter numbers after a new region is inserted.
    listing = subprocess.check_output([*command, "--headless", "--", "--list-regions"],
                                      timeout=15, text=True)
    roster = next((line for line in listing.splitlines() if line.startswith("CAMPAIGN ")), None)
    if not roster:
        raise RuntimeError("The game did not report its campaign list")
    names = roster.removeprefix("CAMPAIGN ").split(",")

    def index(value):
        if value in names:
            return names.index(value)
        if value.isdecimal() and int(value) < len(names):
            return int(value)
        raise ValueError(f"Unknown region {value!r}. Available regions: {names}")

    first = index(os.environ.get("REGION", "0"))
    last = index(os.environ.get("THROUGH", str(first) if "REGION" in os.environ else names[-1]))
    if first > last:
        raise ValueError("THROUGH must be at or after REGION")
    return names, first, last


def parallel_routes(names, first, last, jobs):
    # Partition edges, not chapters. Sharing each boundary chapter exercises
    # every transition even when neighbouring routes use separate servers.
    count = min(jobs, last - first)
    edges = [first + (last - first) * i // count for i in range(count + 1)]

    def check(i):
        start, end = names[edges[i]], names[edges[i + 1]]
        print(f"Testing {start} through {end}", flush=True)
        env = dict(os.environ, REGION=start, THROUGH=end, STORY_JOBS="1",
                   LOSSY_ROLE=str((i + int(os.getenv("LOSSY_ROLE", "1"))) % 2))
        env.pop("PREVIOUS_BUILD", None)
        result = subprocess.run([sys.executable, __file__], env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True)
        print(f"{start} through {end}\n{result.stdout}", flush=True)
        result.check_returncode()

    with ThreadPoolExecutor(max_workers=count) as pool:
        list(pool.map(check, range(count)))


def passage():
    names, region, last = route()
    print("Route", names[region:last+1], flush=True)
    lossy = int(os.getenv("LOSSY_ROLE", "1"))
    if lossy not in (0, 1):
        raise ValueError("LOSSY_ROLE must be 0 or 1")
    jobs = int(os.getenv("STORY_JOBS", "1"))
    if jobs < 1:
        raise ValueError("STORY_JOBS must be positive")
    if jobs > 1 and last - region > 1:
        return parallel_routes(names, region, last, jobs)
    host = launch("story", f"--test-region={region}", "--server", "--bind=127.0.0.1", "--story", f"--save={work}/story.cfg")
    wait_for(host, "LISTENING")
    link = Link(port)
    link.start()
    pair = [launch(f"player{i}", "--probe", f"--through={last}", f"--role={i}",
                   f"--port={link.port if i == lossy else port}") for i in range(2)]
    for chapter in range(region, last+1):
        # A region gets its own budget. Long campaigns can still fail fast
        # when a transition breaks or one of the two probes gets stuck.
        for member in pair:
            wait_for(member, f"CLEARED {names[chapter]}\n", 240)
    for member in pair:
        wait_for(member, "FINISHED", 10)
        if member[0].wait(timeout=8) != 0:
            raise AssertionError(member[1].read_text()[-1500:])
    assert link.lost > 0
    print("Simulated loss:", link.lost, "datagrams")
    stop(host)


def playtest():
    save = work / "story.cfg"
    server = ("--server", "--story", "--playtest", "--bind=127.0.0.1",
              f"--save={save}", f"--status={work}/status.json")
    host = launch("story", *server)
    wait_for(host, "LISTENING")
    first = launch("first", "--probe", "--role=0")
    second = launch("second", "--probe", "--role=1", "--wait")
    wait_for(second, "PAUSED 1", 240)
    assert 'region="grove"' in save.read_text()
    assert "CONTINUED" not in host[1].read_text()
    stop(second)
    finish = os.environ["PLAYTEST"] == "finish"
    returning = launch("return", "--probe", "--role=1", "--finish" if finish else "--through=1")
    if finish:
        for client in (first, returning):
            wait_for(client, "Saved. Rejoin")
            assert client[0].wait(timeout=5) == 0
        resumed = launch("resume", "--probe", "--role=0")
        wait_for(resumed, "CHAPTER 1")
        stop(resumed)
    else:
        wait_for(host, "PLAYTEST CONTINUED")
        wait_for(returning, "AT ")
        stop(first)
        stop(returning)
    stop(host)
    restarted = launch("restart", *server)
    wait_for(restarted, "LISTENING")
    for role in range(2):
        client = launch(f"resume{role}", "--probe", f"--role={role}")
        wait_for(client, "CHAPTER 1")
        wait_for(client, "AT ")
        assert "PAUSED" not in client[1].read_text()


def preview():
    # Both clients use the unmodified game scene and normal join buttons.
    client = [os.environ.get("GODOT", "godot"), "--path", "game", "--script", "../tests/preview.gd"]
    story = work / "story.cfg"
    story.write_text('[station]\nstory=true\nchapter=0\n[roles]\n0="' + 'a'*32 + '"\n')
    original = story.read_bytes()
    for run in range(2):
        conflicts = ["--story", "--test-region=0", "--reset-roles", f"--save={story}"] if not run else []
        host = launch(f"host{run}", "--server", "--bind=127.0.0.1", "--preview", *conflicts)
        wait_for(host, "LISTENING")
        flags = ["--network", "--restart", "--join-local"] if run else ["--network"]
        first = launch(f"player{run}-0", *flags, executable=client)
        if not run:
            wait_for(first, "WAITED FOR PARTNER", 30)
        pair = [first, launch(f"player{run}-1", *flags, "--second", executable=client)]
        for i, member in enumerate(pair):
            wait_for(member, f"PREVIEW COMPLETE {i}", 30 if run else 240)
            assert member[0].wait(timeout=8) == 0
        stop(host)
        assert story.read_bytes() == original


def mixed_versions(previous):
    for index, (host_cmd, client_cmd) in enumerate(((command, [previous]), ([previous], command))):
        server = launch(f"host{index}", "--server", "--bind=127.0.0.1",
                        f"--save={work}/mixed{index}.cfg", executable=host_cmd)
        wait_for(server, "LISTENING")
        stale = launch(f"stale{index}", "--probe", "--role=1", executable=client_cmd)
        wait_for(stale, "ERROR Update both PCs and the server to the same build.")
        assert "JOIN " not in server[1].read_text()
        stop(stale)
        stop(server)

    # A later region whose snapshot Alpha understands must still be safe
    # from an older server rewriting the file and discarding shared progress.
    path = work / "upgrade.cfg"
    host = ("--server", "--story", "--bind=127.0.0.1")
    # The shipped Alpha CLI accepts only a numeric --test-region.
    alpha = launch("alpha", *host, "--test-region=1", f"--save={path}", executable=[previous])
    wait_for(alpha, "LISTENING")
    stop(alpha)
    assert "passage=" in path.read_text()
    beta = launch("upgrade", *host, f"--save={path}")
    wait_for(beta, "LISTENING")
    stop(beta)
    upgraded = path.read_text()
    assert 'region="grove"' in upgraded and "checkpoint=" in upgraded and "passage=" not in upgraded
    path.write_text(upgraded.replace("[station]", "[station]\nkeepsake=1"))
    beta = launch("reopen", *host, f"--save={path}")
    wait_for(beta, "LISTENING")
    stop(beta)
    protected = path.read_bytes()
    assert b"keepsake=1" in protected
    copy = work / "downgrade.cfg"
    copy.write_bytes(protected)
    old = launch("downgrade", *host, f"--save={copy}", "--reset-roles", executable=[previous])
    wait_for(old, "ERROR Unrecognized campaign checkpoint")
    assert old[0].wait(timeout=8) == 2 and copy.read_bytes() == protected


def exercise():
    server = ("--server", "--bind=127.0.0.1", f"--save={work}/save.cfg")
    host = launch("server", *server)
    wait_for(host, "LISTENING")
    first = launch("mistake", "--probe", "--role=1", "--profile=" + "0"*32)
    wait_for(first, "ACCEPT 1")
    stop(first)
    human = launch("human", "--probe", "--role=0")
    wait_for(human, "STATE 1 0 (-3.0, -")
    assert "TUNED" not in host[1].read_text()
    duplicate = launch("duplicate", "--probe", "--role=0", "--profile=" + "f"*32)
    wait_for(duplicate, "ERROR Role taken")
    robot = launch("robot", "--probe", "--role=1")
    wait_for(robot, "STATE 3 3")
    wait_for(human, "STATE 3 3")
    stop(robot)
    wait_for(human, "STATE 1 3", 3)
    stranger = launch("stranger", "--probe", "--role=1", "--profile=" + "d"*32)
    wait_for(stranger, "ERROR Role taken")
    returning = launch("rejoin", "--probe", "--role=1")
    wait_for(returning, "STATE 3 3", 3)
    stop(returning)
    returning = launch("instant", "--probe", "--role=1")
    wait_for(returning, "STATE 3 3", 3)
    stop(human)
    stop(returning)
    stop(host)
    restarted = launch("restart", *server)
    wait_for(restarted, "tuned=3")
    for role in range(2):
        client = launch(f"resume{role}", "--probe", f"--role={role}")
        wait_for(client, f"ACCEPT {role} progress=3")
    wait_for(client, "STATE 3 3")


with tempfile.TemporaryDirectory() as directory:
    work = Path(directory)
    os.environ["XDG_DATA_HOME"] = directory
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    try:
        if os.getenv("PREVIOUS_BUILD"):
            mixed_versions(os.environ["PREVIOUS_BUILD"])
        if os.getenv("PLAYTEST"):
            playtest()
        elif os.getenv("PREVIEW"):
            preview()
        elif os.getenv("STORY"):
            passage()
        else:
            exercise()
    finally:
        for item in processes:
            stop(item)
        for _, log in processes:
            for line in log.read_text().splitlines():
                # Alpha's ConfigFile logs the missing legacy key before
                # refusing the upgrade. Require the refusal and intact copy above.
                if log.name == "downgrade" and line == (
                    'ERROR: Couldn\'t find the given section "station" and key "passage", and no default was given.'
                ):
                    continue
                if "ERROR:" in line:
                    raise AssertionError((log.name, log.read_text()[-1200:]))

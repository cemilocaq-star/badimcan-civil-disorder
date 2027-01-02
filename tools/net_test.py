#!/usr/bin/env python3
"""Runs a real multiplayer session: one host and N-1 clients, each its own headless game.

    python3 tools/net_test.py 8              direct connection (ENet)
    python3 tools/net_test.py 16 relay       through server/relay.py (needs: pip install websockets)

Set GODOT to the editor binary. Each process has its own HOME so profiles stay apart.
One game needs about 400 MB, so 16 players need about 7 GB of free memory.
"""
import os, shutil, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get("GODOT", "godot")


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 8
    transport = sys.argv[2] if len(sys.argv) > 2 else "lan"
    work = tempfile.mkdtemp(prefix="badimcan_net_")
    shared = os.path.join(work, "shared")
    os.makedirs(shared)
    port = 24600 + n
    relay_port = 8800 + n
    relay = None
    if transport == "relay":
        relay = subprocess.Popen([sys.executable, os.path.join(ROOT, "server", "relay.py")],
                                 env={**os.environ, "PORT": str(relay_port)},
                                 stdout=open(os.path.join(work, "relay.log"), "w"), stderr=subprocess.STDOUT)
        time.sleep(1.5)
    players = []
    start = time.time()
    for i in range(n):
        home = os.path.join(work, "p%d" % i)
        os.makedirs(home)
        env = {**os.environ, "HOME": home, "XDG_DATA_HOME": os.path.join(home, "data"),
               "ROLE": "host" if i == 0 else "client", "IDX": str(i), "N": str(n), "DIR": shared,
               "TRANSPORT": transport, "PORT": str(port), "RELAY": "ws://127.0.0.1:%d" % relay_port}
        players.append(subprocess.Popen([GODOT, "--headless", "--max-fps", "20", "--path", ROOT, "-s", "res://tests/test_net.gd"],
                                        env=env, stdout=open(os.path.join(work, "p%d.log" % i), "w"), stderr=subprocess.STDOUT))
        time.sleep(1.0)
    try:
        players[0].wait(timeout=900)
        for p in players[1:]:
            p.wait(timeout=60)
    except subprocess.TimeoutExpired:
        print("TIMEOUT")
    finally:
        for p in players:
            if p.poll() is None:
                p.kill()
        if relay:
            relay.terminate()
    problems = []
    oversize = 0
    for i in range(n):
        for line in open(os.path.join(work, "p%d.log" % i), errors="replace"):
            if line.startswith(("FAIL", "-- ", "HOST RESULT", "ping ms")):
                print(line.rstrip())
            oversize += "above the MTU" in line
            if line.startswith(("SCRIPT ERROR", "USER SCRIPT ERROR")) or "Parse Error" in line:
                problems.append("p%d: %s" % (i, line.strip()))
    for line in sorted(set(problems))[:12]:
        print(line)
    if oversize:
        print("packets larger than the network MTU: %d warnings" % oversize)
    codes = [p.returncode for p in players]
    ok = all(c == 0 for c in codes) and not problems
    print("%d players over %s: %s in %d s (exit codes %s, logs in %s)" %
          (n, transport, "PASS" if ok else "FAIL", time.time() - start, sorted(set(codes), key=str), work))
    if ok:
        shutil.rmtree(work)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()

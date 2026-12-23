#!/usr/bin/env python3
"""Launches the app on one simulator while that simulator's nsurlsessiond is
paused, and prints when each launch step ran.

  scripts/measure.py <simulator UDID> [--runs 5] [--hold 5] [--cases a,b]

For each run: SIGSTOP the simulator's nsurlsessiond, launch the app, wait
--hold seconds, SIGCONT. --hold 0 never pauses it. Only the nsurlsessiond
whose parent is this simulator's launchd_sim is signalled.
"""
import argparse
import json
import os
import signal
import statistics
import subprocess
import sys
import time

APP_ID = "org.reactjs.native.example.HotUpdaterSessionRepro"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CASES = {  # name: (app, -mode)
    "original": ("original", "hot-updater"),
    "fixed": ("fixed", "hot-updater"),
    "embedded": ("original", "embedded"),
    "default-session": ("original", "default-session"),
    "background-session": ("original", "background-session"),
}


def run(*args, check=True):
    return subprocess.run(args, check=check, capture_output=True, text=True).stdout


def daemon(udid):
    """The pid of nsurlsessiond in this simulator, or None."""
    rows = [r.split(None, 2) for r in run("ps", "-axo", "pid=,ppid=,command=").splitlines()]
    roots = {r[0] for r in rows if "launchd_sim" in r[2] and udid in r[2]}
    pids = [int(r[0]) for r in rows if r[1] in roots and "RuntimeRoot/usr/libexec/nsurlsessiond" in r[2]]
    if len(pids) > 1:
        sys.exit(f"more than one nsurlsessiond under {udid}: {pids}")
    return pids[0] if pids else None


def output_file(udid):
    """An unused file in the simulator's /tmp, where simctl writes --stdout."""
    data = os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{udid}/data")
    return f"{data}/tmp/launch-{time.time_ns()}.txt"


def launch(udid, mode, out):
    # simctl resolves the path inside the simulator.
    out = "/tmp/" + os.path.basename(out)
    return subprocess.Popen(
        ["xcrun", "simctl", "launch", "--terminate-running-process", f"--stdout={out}", udid, APP_ID, "-mode", mode],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def terminate(udid):
    run("xcrun", "simctl", "terminate", udid, APP_ID, check=False)


def events(path):
    found = {}
    if os.path.exists(path):
        with open(path) as lines:
            for line in lines:
                parts = line.split()
                if len(parts) == 3 and parts[1].isdigit():
                    found.setdefault(parts[0], (int(parts[1]), parts[2]))
    return found


def wait_for(path, event, timeout):
    end = time.time() + timeout
    while time.time() < end and event not in events(path):
        time.sleep(0.05)
    return events(path)


def running_daemon(udid):
    """The simulator's nsurlsessiond, started by a background session if needed."""
    pid = daemon(udid)
    if pid is None:
        out = output_file(udid)
        launch(udid, "background-session", out).wait()
        wait_for(out, "first-screen", 30)
        terminate(udid)
        time.sleep(1)
        pid = daemon(udid)
    if pid is None:
        sys.exit("nsurlsessiond is not running")
    return pid


def one_run(udid, mode, hold):
    terminate(udid)
    pid = running_daemon(udid)
    out = output_file(udid)
    if hold:
        os.kill(pid, signal.SIGSTOP)
    try:
        process = launch(udid, mode, out)
        time.sleep(hold)
        before = "first-screen" in events(out)
    finally:
        if hold:
            os.kill(pid, signal.SIGCONT)
    process.wait()
    found = wait_for(out, "first-screen", 30)
    terminate(udid)
    return found, before


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("udid")
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--hold", type=float, default=5)
    parser.add_argument("--cases", default="original,fixed,embedded")
    options = parser.parse_args()
    installed = None
    for case in options.cases.split(","):
        app, mode = CASES[case]
        if app != installed:
            run("xcrun", "simctl", "install", options.udid, f"{ROOT}/out/{app}.app")
            installed = app
        url, screen, early = [], [], 0
        for index in range(options.runs):
            found, before = one_run(options.udid, mode, options.hold)
            if "first-screen" not in found:
                print(json.dumps({"case": case, "run": index + 1, "events": found, "error": "no first screen"}), flush=True)
                continue
            took = found["bundle-url-end"][0] - found["bundle-url-start"][0]
            url.append(took)
            screen.append(found["first-screen"][0])
            early += before
            print(json.dumps({"case": case, "run": index + 1, "hold": options.hold, "bundleURL_ms": took,
                              "thread": found["bundle-url-start"][1], "first_screen_ms": found["first-screen"][0],
                              "shown_while_paused": before}), flush=True)
        if screen:
            print(f"# {case}: hold={options.hold}s runs={len(screen)} bundleURL() median {statistics.median(url)} ms "
                  f"[{min(url)}-{max(url)}], first screen median {statistics.median(screen)} ms "
                  f"[{min(screen)}-{max(screen)}], shown while paused {early}/{len(screen)}", flush=True)


if __name__ == "__main__":
    main()

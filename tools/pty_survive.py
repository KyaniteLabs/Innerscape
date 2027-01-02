#!/usr/bin/env python3
"""Does the server the installer starts outlive the terminal session it was started from?

The installer runs the way the one line runs it: inside a terminal (a pty), as a child of
the session-leader shell, its script on stdin. Then the session ends one of two ways, and
/health must still answer.

    python3 tools/pty_survive.py --scenario leader-exit  --home DIR --installer install.sh \\
        --cwd DIR --out DIR [--answer TEXT | INNERSCAPE_DATABASE_URL in the environment]
    python3 tools/pty_survive.py --scenario master-close --home DIR --installer install.sh \\
        --cwd DIR --out DIR [...]

  leader-exit   the session leader (what a login shell is) exits while the terminal stays open
  master-close  the terminal hangs up (a closed tab, an SSH drop) while the leader is alive, and
                the leader ends as a login shell does: it was reading, sees the end, and exits

--answer TEXT is typed at the installer's one question ("" is Enter: the Postgres container
the installer starts, which needs Docker). Without --answer, INNERSCAPE_DATABASE_URL from this
process's environment answers the question ahead of time (the CI path). Either way HOME is DIR,
a sandbox. --cwd is where the installer runs: a checkout, or an empty directory with --ref.

Exit 0 when the server survived; 1 when it did not, or when the installer did not start the
server in this session (a server that was already up would prove nothing).
"""

import argparse
import errno
import json
import os
import pty
import re
import select
import shlex
import signal
import sys
import time
import urllib.request

HEALTH = "http://127.0.0.1:3001/health"
LEADER_SECONDS = 12  # leader-exit: how long the leader lives after the installer exits
CLOSE_DELAY = 3      # master-close: how long the leader lives after the installer exits
INSTALLER_DEADLINE = 15 * 60


def health():
    """The status /health answers with, or the name of the error it raised."""
    try:
        with urllib.request.urlopen(HEALTH, timeout=3) as response:
            return response.status
    except OSError as error:
        return type(error).__name__


def alive(pid):
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    return True


def process_name(pid):
    try:
        with open(f"/proc/{pid}/comm", encoding="utf-8") as handle:
            return handle.read().strip()
    except OSError:
        return ""


def reap(pid, deadline):
    """The leader's wait status once it has exited, or None past the deadline."""
    while time.time() < deadline:
        try:
            done, status = os.waitpid(pid, os.WNOHANG)
        except ChildProcessError:
            return -1
        if done == pid:
            return status
        time.sleep(0.2)
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--scenario", choices=("leader-exit", "master-close"), required=True)
    parser.add_argument("--home", required=True, help="HOME for the installer (a sandbox)")
    parser.add_argument("--installer", required=True, help="path to install.sh, fed to bash on stdin")
    parser.add_argument("--cwd", required=True, help="where the installer runs")
    parser.add_argument("--out", required=True, help="where the transcript and the summary go")
    parser.add_argument("--ref", default="", help="the installer's --ref: pins the clone the one line makes")
    parser.add_argument("--answer", default=None, help="what is typed at the one question ('' is Enter)")
    args = parser.parse_args()

    home, cwd, out = (os.path.abspath(path) for path in (args.home, args.cwd, args.out))
    script = os.path.abspath(args.installer)
    if not os.path.isfile(script):
        sys.exit(f"installer not found: {script}")
    if not os.path.isdir(cwd):
        sys.exit(f"--cwd is not a directory: {cwd}")
    if args.answer is None and not os.environ.get("INNERSCAPE_DATABASE_URL"):
        sys.exit("give --answer, or set INNERSCAPE_DATABASE_URL")
    for path in (home, out):
        os.makedirs(path, exist_ok=True)
    if health() == 200:
        sys.exit("something already answers /health on port 3001: stop it first, the test must start the server itself")

    leader_seconds = LEADER_SECONDS
    if args.scenario == "leader-exit":
        # The leader lives its seconds and exits; this process keeps the terminal open.
        tail = f"sleep {leader_seconds}; echo LEADER_DONE"
    else:
        # A login shell ends when its terminal hangs up: it is reading, sees the end and exits.
        tail = "echo LEADER_WAITING; read -t 600 _; echo LEADER_SAW_EOF; echo LEADER_DONE"
    inner = (
        f"bash -s --{' --ref ' + shlex.quote(args.ref) if args.ref else ''} < {shlex.quote(script)}; "
        f"echo INSTALLER_EXIT=$?; {tail}"
    )
    # The one line's environment: a terminal, HOME, PATH, and nothing else of this process's,
    # except what answers the question ahead of time and the npm cache (speed only).
    env = {"HOME": home, "PATH": os.environ["PATH"], "TERM": "dumb"}
    for name in ("INNERSCAPE_DATABASE_URL", "INNERSCAPE_REPO", "INNERSCAPE_HOME", "NPM_CONFIG_CACHE", "npm_config_cache"):
        if os.environ.get(name):
            env[name] = os.environ[name]

    started = time.time()
    timeline = []

    def mark(what, value):
        timeline.append([round(time.time() - started, 1), what, str(value)])
        print(f"[{timeline[-1][0]:7.1f}s] {what}: {value}", flush=True)

    pid, master = pty.fork()
    if pid == 0:
        # Python ignores these; the one line's shell must not inherit that.
        signal.signal(signal.SIGPIPE, signal.SIG_DFL)
        signal.signal(signal.SIGXFSZ, signal.SIG_DFL)
        os.chdir(cwd)
        os.execvpe("bash", ["bash", "-c", inner], env)

    transcript = bytearray()
    state = {"answered": False, "installer_exit": None}

    def read_until(predicate, deadline):
        """Read the terminal into the transcript until the predicate holds or the deadline passes."""
        while True:
            if predicate():
                return True
            if time.time() >= deadline or master is None:
                return False
            ready, _, _ = select.select([master], [], [], 0.5)
            if not ready:
                continue
            try:
                chunk = os.read(master, 65536)
            except OSError as error:  # EIO once nothing holds the terminal open any more
                mark("terminal", f"read: {error.strerror or errno.errorcode.get(error.errno)}")
                return predicate()
            if not chunk:
                return predicate()
            transcript.extend(chunk)
            if args.answer is not None and not state["answered"] and b"Where is the database?" in transcript:
                state["answered"] = True
                os.write(master, args.answer.encode() + b"\n")
                mark("question", "typed the answer" if args.answer else "Enter (the default)")
            if state["installer_exit"] is None:
                found = re.search(rb"INSTALLER_EXIT=(\d+)", transcript)
                if found:
                    state["installer_exit"] = int(found.group(1))
                    mark("installer", f"exit {state['installer_exit']}")

    def drain():
        """Whatever the terminal still holds, after the leader is gone."""
        while master is not None:
            ready, _, _ = select.select([master], [], [], 0.5)
            if not ready:
                return
            try:
                chunk = os.read(master, 65536)
            except OSError:
                return
            if not chunk:
                return
            transcript.extend(chunk)

    def server_pid():
        roots = (cwd, os.path.join(home, "innerscape"), os.environ.get("INNERSCAPE_HOME", home))
        for root in roots:
            path = os.path.join(root, ".innerscape", "api.pid")
            if os.path.exists(path):
                try:
                    with open(path, encoding="utf-8") as handle:
                        return int(handle.read().strip())
                except (OSError, ValueError):
                    return None
        return None

    checks = {}
    summary = {"scenario": args.scenario, "checks": checks, "timeline": timeline}

    def finish():
        api_pid = server_pid()
        if api_pid is not None and alive(api_pid):
            os.kill(api_pid, signal.SIGTERM)
            for _ in range(50):
                if not alive(api_pid):
                    break
                time.sleep(0.2)
            if alive(api_pid):
                os.kill(api_pid, signal.SIGKILL)
            mark("cleanup", f"stopped the server (pid {api_pid})")
        with open(os.path.join(out, f"survive-{args.scenario}.txt"), "w", encoding="utf-8") as handle:
            handle.write(transcript.decode("utf-8", "replace"))
        passed = all(checks.values())
        summary["exit"] = 0 if passed else 1
        with open(os.path.join(out, f"survive-{args.scenario}.json"), "w", encoding="utf-8") as handle:
            json.dump(summary, handle, indent=2)
            handle.write("\n")
        print(f"RESULT {args.scenario}: {'PASS' if passed else 'FAIL'}")
        for name, value in checks.items():
            print(f"  {'ok  ' if value else 'FAIL'} {name}")
        sys.exit(summary["exit"])

    installer_ran = read_until(
        lambda: state["installer_exit"] is not None and b"Innerscape is running" in transcript,
        started + INSTALLER_DEADLINE,
    )
    checks["the installer printed Innerscape is running"] = b"Innerscape is running" in transcript
    checks["the installer exited 0"] = state["installer_exit"] == 0
    checks["the installer started the server in this session"] = (
        b"Building and starting the server" in transcript and b"The server is already running" not in transcript
    )
    if not installer_ran:
        mark("installer", "did not finish in time" if state["installer_exit"] is None else "did not start the server")
        return finish()
    before = health()
    mark("health while the leader lives", before)
    checks["/health answers while the leader lives"] = before == 200

    if args.scenario == "leader-exit":
        # The leader sleeps its remaining seconds and exits; this process keeps the terminal open.
        status = reap(pid, time.time() + leader_seconds + 60)
        drain()
        mark("session leader", f"wait status {status}; the terminal is still open: {master is not None}")
        checks["the session leader exited while the terminal stayed open"] = status is not None and master is not None
        time.sleep(3)  # let any SIGHUP land
        after = health()
        mark("health after the session leader exited", after)
        checks["/health answers after the session leader exited"] = after == 200
    else:
        waiting = read_until(lambda: b"LEADER_WAITING" in transcript, time.time() + 60)
        if not waiting:
            mark("session leader", "never reached its read of the terminal")
            checks["the leader was reading the terminal when it hung up"] = False
            return finish()
        checks["the leader was reading the terminal when it hung up"] = True
        time.sleep(CLOSE_DELAY)
        leader_alive = alive(pid)
        os.close(master)
        master = None
        mark("terminal", f"hung up (master closed); the leader was alive at that moment: {leader_alive}")
        checks["the leader was alive when the terminal hung up"] = leader_alive
        status = reap(pid, time.time() + 60)
        mark("session leader", f"wait status {status} after the hang-up")
        checks["the session leader exited after the hang-up"] = status is not None
        time.sleep(3)
        after = health()
        mark("health after the terminal hung up", after)
        checks["/health answers after the terminal hung up"] = after == 200

    api_pid = server_pid()
    mark("pid file", f"api.pid names {api_pid}")
    checks[".innerscape/api.pid names a live process"] = api_pid is not None and alive(api_pid)
    checks["that process is node"] = api_pid is not None and process_name(api_pid) == "node"
    final = health()
    mark("health, final", final)
    checks["/health answers at the end"] = final == 200
    return finish()


if __name__ == "__main__":
    main()

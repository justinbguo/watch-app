#!/usr/bin/env python3
"""Serialize local Supabase operations across worktrees on macOS and Linux.

The descriptor is inherited by children so nested verification can reuse it and
the kernel retains the lock if the launcher exits before its child. No packages.
"""
import fcntl
import os
from pathlib import Path
import signal
import subprocess
import sys

LOCK_PATH = Path(f"/tmp/timebox-local-backend-{os.getuid()}.lock")
FD_ENV = "TIMEBOX_BACKEND_LOCK_FD"


def inherited_fd():
    try:
        fd = int(os.environ[FD_ENV])
        if fd < 3:
            return None
        inherited = os.fstat(fd)
        expected = LOCK_PATH.stat()
        if (inherited.st_dev, inherited.st_ino) == (expected.st_dev, expected.st_ino):
            # Matching an open file alone is not proof of ownership. Re-locking
            # the inherited open-file description succeeds; another owner does not.
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return fd
    except (KeyError, ValueError, OSError):
        pass
    return None


def run(command, fd):
    env = dict(os.environ, **{FD_ENV: str(fd)})
    # A separate process group lets cancellation reach the command and its helpers.
    child = subprocess.Popen(command, env=env, pass_fds=(fd,), start_new_session=True)

    def forward(signum, _frame):
        try:
            os.killpg(child.pid, signum)
        except ProcessLookupError:
            pass

    previous = {sig: signal.signal(sig, forward) for sig in (signal.SIGINT, signal.SIGTERM)}
    try:
        result = child.wait()
        return result if result >= 0 else 128 - result
    finally:
        for sig, handler in previous.items():
            signal.signal(sig, handler)


def main():
    command = sys.argv[1:]
    fd = inherited_fd()
    if command == ["--check-held"]:
        return 0 if fd is not None else 1
    if not command:
        print("Usage: with-backend-lock.py command [args...]", file=sys.stderr)
        return 2
    try:
        if fd is not None:
            return run(command, fd)
        # Never unlink the lock file: waiters must keep referring to the same inode.
        with LOCK_PATH.open("a") as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                print("Another local backend operation is running; waiting for it to finish.", file=sys.stderr, flush=True)
                fcntl.flock(lock, fcntl.LOCK_EX)
            return run(command, lock.fileno())
    except FileNotFoundError as error:
        print(f"Command or lock path not found: {error.filename}", file=sys.stderr)
        return 127
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())

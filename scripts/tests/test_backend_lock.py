"""Exercise real subprocess/descriptor behavior without touching local Supabase."""
import os
from pathlib import Path
import signal
import select
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[2]


class BackendLockTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)
        self.driver = self.directory / "lock_driver.py"
        # Inject a private test path into the real module, not a production bypass.
        self.driver.write_text(
            "import importlib.util, pathlib, sys\n"
            f"spec = importlib.util.spec_from_file_location('lock', {str(ROOT / 'scripts/with-backend-lock.py')!r})\n"
            "module = importlib.util.module_from_spec(spec)\n"
            "spec.loader.exec_module(module)\n"
            f"module.LOCK_PATH = pathlib.Path({str(self.directory / 'backend.lock')!r})\n"
            "sys.exit(module.main())\n"
        )
        self.env = {key: value for key, value in os.environ.items() if key != "TIMEBOX_BACKEND_LOCK_FD"}
        self.env["PYTHONDONTWRITEBYTECODE"] = "1"

    def command(self, *args):
        return [sys.executable, str(self.driver), *args]

    def run_lock(self, *args, **kwargs):
        return subprocess.run(self.command(*args), env=self.env, capture_output=True, text=True, timeout=8, **kwargs)

    def start(self, *args):
        child = subprocess.Popen(self.command(*args), env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

        def cleanup():
            if child.poll() is None:
                child.terminate()
            try:
                child.communicate(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.communicate()

        self.addCleanup(cleanup)
        return child

    def wait_for(self, path):
        deadline = time.monotonic() + 5
        while not path.exists():
            if time.monotonic() >= deadline:
                self.fail(f"Timed out waiting for {path.name}")
            time.sleep(0.01)

    def test_serializes_competing_commands(self):
        entered = self.directory / "entered"
        release = self.directory / "release"
        second_entered = self.directory / "second"
        first = self.start(sys.executable, "-c", (
            "from pathlib import Path; import time; "
            f"Path({str(entered)!r}).touch()\n"
            f"while not Path({str(release)!r}).exists(): time.sleep(0.01)\n"
        ))
        self.wait_for(entered)
        second = self.start(sys.executable, "-c", f"from pathlib import Path; Path({str(second_entered)!r}).touch()")
        # Waiting is explicit evidence that the second process attempted the lock.
        self.assertTrue(select.select([second.stderr], [], [], 5)[0], "Waiter did not report lock contention")
        self.assertIn("waiting", second.stderr.readline())
        self.assertFalse(second_entered.exists())
        release.touch()
        self.assertEqual(first.wait(timeout=5), 0)
        self.assertEqual(second.wait(timeout=5), 0)
        self.assertTrue(second_entered.exists())

    def test_nested_shell_calls_reuse_lock(self):
        result = self.run_lock("bash", "-c", '"$1" "$2" --check-held && "$1" "$2" "$1" -c "print(42)"', "test", sys.executable, str(self.driver))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "42")

    def test_failure_exit_and_arguments_are_preserved(self):
        result = self.run_lock(sys.executable, "-c", "import sys; print(sys.argv[1]); sys.exit(23)", "an argument with spaces")
        self.assertEqual(result.returncode, 23)
        self.assertEqual(result.stdout.strip(), "an argument with spaces")
        self.assertEqual(self.run_lock(sys.executable, "-c", "pass").returncode, 0)

    def test_missing_command_releases_lock(self):
        self.assertEqual(self.run_lock(str(self.directory / "missing")).returncode, 127)
        self.assertEqual(self.run_lock(sys.executable, "-c", "pass").returncode, 0)

    def test_stale_descriptor_cannot_skip_lock(self):
        self.env["TIMEBOX_BACKEND_LOCK_FD"] = "999999"
        self.assertEqual(self.run_lock("--check-held").returncode, 1)
        self.assertEqual(self.run_lock(sys.executable, "-c", "pass").returncode, 0)

    def test_cancellation_reaches_child_and_releases_lock(self):
        entered = self.directory / "entered"
        stopped = self.directory / "stopped"
        child = self.start(sys.executable, "-c", (
            "import signal, time, sys; from pathlib import Path\n"
            f"def stop(*args):\n Path({str(stopped)!r}).touch()\n sys.exit(0)\n"
            "signal.signal(signal.SIGTERM, stop)\n"
            f"Path({str(entered)!r}).touch()\n"
            "while True: time.sleep(0.01)\n"
        ))
        self.wait_for(entered)
        child.send_signal(signal.SIGTERM)
        self.assertEqual(child.wait(timeout=5), 0)
        self.assertTrue(stopped.exists())
        self.assertEqual(self.run_lock(sys.executable, "-c", "pass").returncode, 0)


if __name__ == "__main__":
    unittest.main()

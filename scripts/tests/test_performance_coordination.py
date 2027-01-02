"""Performance tools must queue before touching a simulator or shared database."""
import fcntl
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import time
import unittest


ROOT = Path(__file__).resolve().parents[2]
PERF = Path(".cursor/skills/verify-watch-app/scripts")


@unittest.skipUnless(sys.platform == "darwin", "uses the macOS simulator lockf utility")
class PerformanceCoordinationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / PERF).mkdir(parents=True)
        (self.root / "scripts").mkdir()
        self.sim_lock = self.root / "sim.lock"
        self.backend_lock = self.root / "backend.lock"
        for name in ["perf-reel.sh", "perf-drive.sh", "perf-idle.sh", "verify-lock.sh"]:
            text = (ROOT / PERF / name).read_text()
            text = text.replace("/tmp/watch-app-verify.lock", str(self.sim_lock))
            (self.root / PERF / name).write_text(text)
        wrapper = (ROOT / "scripts/with-backend-lock.py").read_text()
        wrapper = wrapper.replace(
            'Path(f"/tmp/timebox-local-backend-{os.getuid()}.lock")',
            f"Path({str(self.backend_lock)!r})",
        )
        (self.root / "scripts/with-backend-lock.py").write_text(wrapper)
        self.marker = self.root / "simulator-touched"
        fake_bin = self.root / "bin"
        fake_bin.mkdir()
        xcrun = fake_bin / "xcrun"
        xcrun.write_text(
            '#!/bin/bash\nprintf touched > "$PERF_TEST_MARKER"\n'
            'printf "iPhone Fixture (00000000-0000-0000-0000-000000000000) (Shutdown)\\n"\nexit 73\n'
        )
        xcrun.chmod(0o755)
        self.env = dict(os.environ, PATH=f"{fake_bin}:{os.environ['PATH']}", PERF_TEST_MARKER=str(self.marker))
        self.env.pop("WATCH_SIM_UDID", None)
        self.env.pop("TIMEBOX_BACKEND_LOCK_FD", None)
        self.app = self.root / "WatchApp.app"
        self.app.mkdir()
        (self.app / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": "test.fixture"}))

    def assert_queues(self, script, resource):
        self.marker.unlink(missing_ok=True)
        with resource.open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            args = [str(self.app if script == "perf-idle.sh" else self.root / "derived-data")]
            if script != "perf-reel.sh":
                args.append(str(self.root))
            process = subprocess.Popen(
                ["bash", str(self.root / PERF / script), *args],
                env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            )
            try:
                time.sleep(0.25)
                self.assertIsNone(process.poll(), "tool exited instead of waiting for the lock")
                self.assertFalse(self.marker.exists(), "tool touched the simulator while a resource was busy")
                fcntl.flock(lock, fcntl.LOCK_UN)
                output, error = process.communicate(timeout=5)
                self.assertEqual(process.returncode, 73, (output, error))
                self.assertTrue(self.marker.exists(), "tool did not resume after the resource became available")
            finally:
                if process.poll() is None:
                    process.terminate()
                    process.communicate(timeout=5)

    def test_all_performance_tools_wait_for_simulator(self):
        for script in ["perf-reel.sh", "perf-drive.sh", "perf-idle.sh"]:
            with self.subTest(script=script):
                self.assert_queues(script, self.sim_lock)

    def test_live_performance_tools_wait_for_backend(self):
        for script in ["perf-drive.sh", "perf-idle.sh"]:
            with self.subTest(script=script):
                self.assert_queues(script, self.backend_lock)


if __name__ == "__main__":
    unittest.main()

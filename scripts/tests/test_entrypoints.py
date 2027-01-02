"""Smoke-test routing and failure behavior with fake tools and a tiny checkout."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class EntrypointTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / "checkout with spaces"
        self.root.mkdir()
        self.bin = Path(self.temp.name) / "bin"
        self.bin.mkdir()
        self.log = Path(self.temp.name) / "commands"
        self.env = dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}", TEST_LOG=str(self.log))
        self.env.pop("BASE", None)
        for file in ("scripts/setup.sh", "scripts/check.sh", "scripts/check-local-backend.sh", "Makefile"):
            target = self.root / file
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / file, target)
            target.chmod(0o755)
        for command in ("xcodebuild", "xcodegen", "python3", "deno", "docker", "supabase", "node", "npm"):
            self.stub(self.bin / command)
        for file in (
            "apps/ios/scripts/generate-project.sh",
            ".cursor/skills/verify-watch-app/scripts/run-ui-tests.sh",
            "supabase/scripts/verify-db.sh",
            "supabase/scripts/verify-functions.sh",
        ):
            self.stub(self.root / file)
        for directory in ("apps/admin", "supabase/functions/health", "tools/scan-lab"):
            (self.root / directory).mkdir(parents=True, exist_ok=True)
        (self.root / "supabase/functions/health/index.ts").touch()
        (self.root / ".env.example").write_text("PUBLIC_URL=example\n")
        (self.root / "apps/admin/.env.example").write_text("PUBLIC_URL=admin-example\n")
        (self.root / "supabase/seed.sql").write_text("-- fixture\n")

    def stub(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text('''#!/usr/bin/env bash
printf '%s|%s|%s\n' "${0##*/}" "$PWD" "$*" >> "$TEST_LOG"
if [[ "${FAIL_TOOL:-}" == "${0##*/}" ]]; then exit 19; fi
''')
        path.chmod(0o755)

    def run_script(self, name, scope, **env):
        return subprocess.run(["bash", str(self.root / "scripts" / name), scope], cwd=self.root.parent, env=dict(self.env, **env), capture_output=True, text=True, timeout=5)

    def calls(self):
        return self.log.read_text().splitlines() if self.log.exists() else []

    def test_setup_preserves_existing_envs(self):
        for scope, file in (("backend", ".env"), ("admin", "apps/admin/.env.local")):
            with self.subTest(scope=scope):
                target = self.root / file
                target.write_text("existing local configuration\n")
                result = self.run_script("setup.sh", scope)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(target.read_text(), "existing local configuration\n")

    def test_setup_creates_missing_templates(self):
        self.assertEqual(self.run_script("setup.sh", "backend").returncode, 0)
        self.assertEqual((self.root / ".env").read_text(), "PUBLIC_URL=example\n")
        self.assertEqual(self.run_script("setup.sh", "admin").returncode, 0)
        self.assertEqual((self.root / "apps/admin/.env.local").read_text(), "PUBLIC_URL=admin-example\n")

    def test_ios_setup_and_checks_delegate(self):
        self.assertEqual(self.run_script("setup.sh", "ios").returncode, 0)
        self.assertTrue(self.calls()[-1].startswith("generate-project.sh|"))
        self.assertEqual(self.run_script("check.sh", "ios").returncode, 0)
        self.assertTrue(self.calls()[-1].endswith("--only WatchAppTests"))
        self.assertEqual(self.run_script("check.sh", "ui").returncode, 0)
        self.assertTrue(self.calls()[-1].endswith("--base origin/main"))
        self.assertEqual(self.run_script("check.sh", "ui", BASE="feat/dependency").returncode, 0)
        self.assertTrue(self.calls()[-1].endswith("--base feat/dependency"))

    def test_backend_checks_include_scan_lab_and_importer(self):
        result = self.run_script("check.sh", "backend")
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = self.calls()
        self.assertEqual(len(calls), 4)
        self.assertIn("supabase/functions|check health/index.ts _shared", calls[0])
        self.assertTrue(calls[1].endswith("test --allow-env _shared"))
        self.assertIn("tools/scan-lab|task test", calls[2])
        self.assertIn("supabase/scripts/import-catalog.test.ts", calls[3])

    def test_failed_check_stops_remaining_steps(self):
        result = self.run_script("check.sh", "admin", FAIL_TOOL="npm")
        self.assertEqual(result.returncode, 19)
        self.assertEqual(len(self.calls()), 1)
        self.assertTrue(self.calls()[0].endswith("run lint"))

    def test_db_entrypoint_wraps_entire_suite(self):
        self.assertEqual(self.run_script("check.sh", "db").returncode, 0)
        self.assertEqual(len(self.calls()), 1)
        self.assertTrue(self.calls()[0].endswith("scripts/with-backend-lock.py bash scripts/check-local-backend.sh"))

    def test_local_suite_order_and_reset_without_remote_target(self):
        self.assertEqual(self.run_script("check-local-backend.sh", "").returncode, 0)
        calls = self.calls()
        self.assertTrue(calls[0].endswith("scripts/with-backend-lock.py --check-held"))
        self.assertTrue(calls[1].endswith("db reset"))
        self.assertIn("supabase_db_watch-app", calls[2])
        self.assertTrue(calls[3].startswith("verify-db.sh|"))
        self.assertTrue(calls[4].startswith("verify-functions.sh|"))

    def test_invalid_scope_fails_without_running_tools(self):
        for script in ("setup.sh", "check.sh"):
            self.assertEqual(self.run_script(script, "unknown").returncode, 2)
        self.assertEqual(self.calls(), [])

    def test_failed_reset_stops_before_seed_and_tests(self):
        result = self.run_script("check-local-backend.sh", "", FAIL_TOOL="supabase")
        self.assertEqual(result.returncode, 19)
        self.assertEqual(len(self.calls()), 2)
        self.assertTrue(self.calls()[-1].endswith("db reset"))

    def test_make_help_is_default_and_check_routes(self):
        result = subprocess.run(["make"], cwd=self.root, env=self.env, capture_output=True, text=True, timeout=5)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("RESET local data", result.stdout)
        self.assertEqual(self.calls(), [])
        result = subprocess.run(["make", "check", "SCOPE=ui", "BASE=feat/dependency"], cwd=self.root, env=self.env, capture_output=True, text=True, timeout=5)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(self.calls()[-1].endswith("--base feat/dependency"))


if __name__ == "__main__":
    unittest.main()

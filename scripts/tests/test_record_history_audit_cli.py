"""Standalone auditor must not import app startup or mutate a supplied copy."""

from contextlib import closing
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
PYTHON = ROOT / "server/.venv/bin/python"
SCRIPT = ROOT / "scripts/audit-record-history.py"
SECRET = "Private note which must never appear in audit output"


def fixture(path, count=1):
    with closing(sqlite3.connect(path)) as database, database:
        database.executescript("""
            CREATE TABLE pets (id TEXT PRIMARY KEY, user_id TEXT);
            CREATE TABLE weight_records (id TEXT PRIMARY KEY, pet_id TEXT);
            CREATE TABLE expense_records (id TEXT PRIMARY KEY, pet_id TEXT);
            CREATE TABLE event_records (id TEXT PRIMARY KEY, pet_id TEXT);
            CREATE TABLE photos (id TEXT PRIMARY KEY, pet_id TEXT, record_id TEXT, record_type TEXT);
            CREATE TABLE sync_changes (
                id TEXT PRIMARY KEY, change_id INTEGER UNIQUE, user_id TEXT,
                entity_type TEXT, entity_id TEXT, action TEXT, data TEXT, updated_at TEXT
            );
            INSERT INTO pets VALUES ('pet-a', 'account-a');
        """)
        for index in range(count):
            timestamp = "2026-11-05T00:00:00.123456Z"
            payload = dict(id=f"record-{index}", pet_id="pet-a", weight=42.5, unit="g",
                           date="2026-11-05", notes=SECRET, images=None,
                           created_at=timestamp, updated_at=timestamp)
            database.execute("INSERT INTO sync_changes VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                             (f"log-{index}", index + 1, "account-a", "weight",
                              payload["id"], "create", json.dumps(payload), timestamp))


class RecordHistoryAuditCliTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="haypet-audit-cli-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.database = self.root / "copy ?mode=rw#private.sqlite"
        fixture(self.database)
        self.before = (self.database.read_bytes(), self.database.stat().st_mtime_ns)

    def run_cli(self, *args, database=None):
        environment = dict(os.environ, PYTHONDONTWRITEBYTECODE="1",
                           DATABASE_URL="not-a-runtime-database-url",
                           DATA_DIR=str(self.root / "must-not-initialize"),
                           BOOTSTRAP_ADMIN_PASSWORD=SECRET)
        result = subprocess.run(
            [str(PYTHON if PYTHON.exists() else Path(sys.executable)), str(SCRIPT),
             "--database-copy", str(database or self.database), "--user-id", "account-a", *args],
            cwd=self.root, env=environment, capture_output=True, text=True, timeout=10,
        )
        self.assertNotIn(SECRET, result.stdout + result.stderr)
        self.assertFalse((self.root / "must-not-initialize").exists())
        return result

    def assert_unchanged(self):
        self.assertEqual((self.database.read_bytes(), self.database.stat().st_mtime_ns), self.before)
        for suffix in ("-wal", "-shm", "-journal"):
            self.assertFalse(Path(str(self.database) + suffix).exists())

    def test_old_schema_cli_is_read_only_and_never_bootstraps(self):
        result = self.run_cli()
        self.assertEqual(result.returncode, 0, result.stderr)
        report = json.loads(result.stdout)
        self.assertTrue(report["read_only"])
        self.assertFalse(report["automatic_recovery_allowed"])
        self.assertEqual(report["source_sha256"], hashlib.sha256(self.before[0]).hexdigest())
        self.assertEqual(report["counts"], {"needs_confirmation": 1})
        self.assertEqual(report["items"][0]["selected_updated_at"], "2026-11-05T00:00:00.123456Z")
        self.assert_unchanged()

    def test_report_output_requires_new_file(self):
        report = self.root / "report.json"
        result = self.run_cli("--output", str(report))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "")
        contents = report.read_bytes()
        again = self.run_cli("--output", str(report))
        self.assertEqual(again.returncode, 1)
        self.assertEqual(json.loads(again.stderr)["error"], "output_exists")
        self.assertEqual(report.read_bytes(), contents)
        self.assert_unchanged()

    def test_output_cannot_replace_database_or_create_its_sidecars(self):
        for suffix in ("", "-wal", "-shm", "-journal"):
            with self.subTest(suffix=suffix):
                result = self.run_cli("--output", str(self.database) + suffix)
                self.assertEqual(result.returncode, 1)
                self.assertEqual(json.loads(result.stderr)["error"], "output_is_database")
                self.assert_unchanged()

    def test_missing_database_is_not_created(self):
        missing = self.root / "absent.sqlite"
        result = self.run_cli(database=missing)
        self.assertEqual(result.returncode, 1)
        self.assertFalse(missing.exists())
        self.assert_unchanged()

    def test_dirty_copy_with_any_sidecar_is_refused(self):
        for suffix in ("-wal", "-shm", "-journal"):
            with self.subTest(suffix=suffix):
                sidecar = Path(str(self.database) + suffix)
                sidecar.write_bytes(b"Do not modify this sidecar")
                result = self.run_cli()
                self.assertEqual(result.returncode, 1)
                self.assertEqual(json.loads(result.stderr)["error"], "database_copy_has_sidecars")
                self.assertEqual(sidecar.read_bytes(), b"Do not modify this sidecar")
                sidecar.unlink()
                self.assert_unchanged()

    def test_closed_wal_main_file_cannot_create_a_new_sidecar(self):
        with closing(sqlite3.connect(self.database)) as database, database:
            database.execute("PRAGMA journal_mode = WAL")
        self.before = (self.database.read_bytes(), self.database.stat().st_mtime_ns)
        result = self.run_cli()
        self.assertEqual(result.returncode, 1)
        self.assertEqual(json.loads(result.stderr)["error"], "database_copy_not_standalone")
        self.assert_unchanged()

    def test_pagination_is_explicit_and_bound_to_the_copy(self):
        larger = self.root / "larger.sqlite"
        fixture(larger, count=3)
        first = self.run_cli("--max-entities", "1", database=larger)
        self.assertEqual(first.returncode, 2, first.stderr)
        page = json.loads(first.stdout)
        self.assertFalse(page["coverage"]["entire_scope"])
        cursor = page["coverage"]["next_cursor"]
        second = self.run_cli("--max-entities", "1", "--cursor", cursor, database=larger)
        self.assertEqual(second.returncode, 2, second.stderr)
        self.assertNotEqual(json.loads(second.stdout)["items"][0]["entity_id"], page["items"][0]["entity_id"])
        different = self.run_cli("--cursor", cursor)
        self.assertEqual(different.returncode, 1)
        self.assertEqual(json.loads(different.stderr)["error"], "invalid_cursor")
        self.assert_unchanged()

    def test_limits_and_incomplete_history_never_claim_success(self):
        invalid = self.run_cli("--max-entities", "0")
        self.assertEqual(invalid.returncode, 1)
        self.assertEqual(json.loads(invalid.stderr)["error"], "invalid_limits")
        payload_limit = self.run_cli("--max-payload-bytes", "1")
        self.assertEqual(payload_limit.returncode, 2, payload_limit.stderr)
        report = json.loads(payload_limit.stdout)
        self.assertFalse(report["coverage"]["page_complete"])
        self.assertEqual(report["items"][0]["status"], "quarantined")
        self.assert_unchanged()


if __name__ == "__main__":
    unittest.main()

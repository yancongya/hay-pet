"""Exercise wrapper exit handling without downloading Flutter dependencies."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class FlutterTestRunnerTest(unittest.TestCase):
    def run_flutter(self, body):
        with tempfile.TemporaryDirectory() as directory:
            flutter = Path(directory) / 'flutter'
            flutter.write_text('#!/usr/bin/env bash\n' + body + '\n')
            flutter.chmod(0o755)
            env = dict(os.environ, PATH=directory + os.pathsep + os.environ['PATH'])
            return subprocess.run(
                ['bash', str(ROOT / 'scripts/run-flutter-test.sh'), 'test/example.dart'],
                env=env, capture_output=True, text=True, timeout=10,
            )

    def test_success_and_arguments(self):
        result = self.run_flutter('test "$1" = test && test "$2" = test/example.dart || exit 2\necho "All tests passed!"')
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_nonzero_exit_is_preserved(self):
        self.assertEqual(self.run_flutter('exit 7').returncode, 7)

    def test_native_asset_failure_with_zero_exit_is_rejected(self):
        result = self.run_flutter('echo "Building native assets failed." >&2\nexit 0')
        self.assertEqual(result.returncode, 1)
        self.assertIn('despite a zero exit code', result.stderr)

    def test_hook_failure_with_zero_exit_is_rejected(self):
        self.assertEqual(self.run_flutter('echo "build.dart returned with exit code: -2."').returncode, 1)

    def test_interrupted_failed_reporter_with_zero_exit_is_rejected(self):
        result = self.run_flutter('echo "00:06 +56 -1: loading example_test.dart [E]"\nexit 0')
        self.assertEqual(result.returncode, 1)
        self.assertIn('despite a zero exit code', result.stderr)

    def test_disk_full_with_zero_exit_is_rejected(self):
        result = self.run_flutter('echo "FileSystemException: No space left on device" >&2\nexit 0')
        self.assertEqual(result.returncode, 1)


if __name__ == '__main__':
    unittest.main()

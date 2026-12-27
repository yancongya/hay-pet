"""Exercise wrapper exit handling without downloading Flutter dependencies."""
import os
from pathlib import Path
import subprocess
import shutil
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class FlutterTestRunnerTest(unittest.TestCase):
    def run_flutter(self, body, windows_body, arguments=None):
        with tempfile.TemporaryDirectory() as directory:
            if sys.platform == 'win32':
                shell = shutil.which('pwsh') or shutil.which('powershell')
                self.assertIsNotNone(shell, 'PowerShell is required for the Windows runner')
                flutter = Path(directory) / 'flutter.cmd'
                flutter.write_text('@echo off\n' + windows_body + '\n', encoding='utf-8')
                command = [shell, '-NoProfile', '-File',
                           str(ROOT / 'scripts/run-flutter-test.ps1')]
            else:
                flutter = Path(directory) / 'flutter'
                flutter.write_text('#!/usr/bin/env bash\n' + body + '\n', encoding='utf-8')
                flutter.chmod(0o755)
                command = ['bash', str(ROOT / 'scripts/run-flutter-test.sh')]
            env = dict(os.environ, PATH=directory + os.pathsep + os.environ['PATH'])
            return subprocess.run(
                command + (arguments if arguments is not None else ['test/example.dart']),
                env=env, capture_output=True, text=True, timeout=20,
            )

    def test_success_and_arguments(self):
        result = self.run_flutter(
            'test "$1" = test && test "$2" = test/example.dart || exit 2\necho "All tests passed!"',
            'if not "%~1"=="test" exit /b 2\nif not "%~2"=="test/example.dart" exit /b 2\necho All tests passed!',
        )
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_dart_define_url_as_separate_argument(self):
        result = self.run_flutter(
            'test "$1" = test && test "$2" = --dart-define && '
            'test "$3" = HAYPET_API_BASE_URL=http://10.0.2.2:18081/api/v1 || exit 2',
            f'"{sys.executable}" -c "import sys; '
            "sys.exit(0 if sys.argv[1:4] == ['test', '--dart-define', "
            "'HAYPET_API_BASE_URL=http://10.0.2.2:18081/api/v1'] else 2)"
            '" %*',
            ['--dart-define', 'HAYPET_API_BASE_URL=http://10.0.2.2:18081/api/v1',
             'integration_test/app_navigation_test.dart'],
        )
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_nonzero_exit_is_preserved(self):
        self.assertEqual(self.run_flutter('exit 7', 'exit /b 7').returncode, 7)

    def test_native_asset_failure_with_zero_exit_is_rejected(self):
        result = self.run_flutter('echo "Building native assets failed." >&2\nexit 0', 'echo Building native assets failed. 1>&2\nexit /b 0')
        self.assertEqual(result.returncode, 1)
        self.assertIn('despite a zero exit code', result.stderr)

    def test_hook_failure_with_zero_exit_is_rejected(self):
        self.assertEqual(self.run_flutter('echo "build.dart returned with exit code: -2."', 'echo build.dart returned with exit code: -2.').returncode, 1)

    def test_interrupted_failed_reporter_with_zero_exit_is_rejected(self):
        result = self.run_flutter('echo "00:06 +56 -1: loading example_test.dart [E]"\nexit 0', 'echo 00:06 +56 -1: loading example_test.dart [E]\nexit /b 0')
        self.assertEqual(result.returncode, 1)
        self.assertIn('despite a zero exit code', result.stderr)

    def test_disk_full_with_zero_exit_is_rejected(self):
        result = self.run_flutter('echo "FileSystemException: No space left on device" >&2\nexit 0', 'echo FileSystemException: No space left on device 1>&2\nexit /b 0')
        self.assertEqual(result.returncode, 1)


if __name__ == '__main__':
    unittest.main()

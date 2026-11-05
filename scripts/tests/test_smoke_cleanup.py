"""Run the configuration smoke's failure cleanup without Flutter or real data."""
import json
import os
from pathlib import Path
import re
import signal
import socket
import subprocess
import sys
import tempfile
import time
import unittest


ROOT = Path(__file__).resolve().parents[2]


class SmokeCleanupTest(unittest.TestCase):
    def test_canonical_static_server_cleanup_preserves_build(self):
        source = (ROOT / 'scripts/smoke-sync-e2e.sh').read_text()
        functions = '\n'.join(re.search(
            rf'^{name}\(\) \{{.*?^\}}', source,
            re.MULTILINE | re.DOTALL).group(0)
            for name in ['start_static_server_if_needed', 'cleanup'])
        for exit_code in [0, 27]:
            with self.subTest(exit_code=exit_code), tempfile.TemporaryDirectory(
                    prefix='haypet-static-cleanup-') as directory:
                fixture = Path(directory)
                build = fixture / 'flutter/build/web'
                build.mkdir(parents=True)
                marker = build / 'index.html'
                marker.write_text('reusable build')
                runtime = fixture / 'runtime'
                runtime.mkdir()
                metadata = fixture / 'server.pid'
                command = functions + '''
SERVER_PIDS=()
TEMP_DIRS=("$RUNTIME_TMP")
trap cleanup EXIT
start_static_server_if_needed 0
printf '%s' "${SERVER_PIDS[0]}" > "$HAYPET_CLEANUP_METADATA"
for _ in $(seq 1 50); do
  [[ -f "$RUNTIME_TMP/flutter-0.log" ]] && break
  sleep 0.02
done
test -f "$RUNTIME_TMP/flutter-0.log"
kill -0 "${SERVER_PIDS[0]}"
exit "$HAYPET_CLEANUP_EXIT"
'''
                try:
                    result = subprocess.run(['bash', '-eu', '-c', command],
                        env={**os.environ, 'ROOT_DIR': str(fixture),
                             'RUNTIME_TMP': str(runtime),
                             'HAYPET_CLEANUP_METADATA': str(metadata),
                             'HAYPET_CLEANUP_EXIT': str(exit_code)},
                        capture_output=True, text=True, timeout=10)
                    self.assertEqual(result.returncode, exit_code,
                                     result.stdout + result.stderr)
                    self.assertFalse(self._alive(int(metadata.read_text())))
                    self.assertFalse(runtime.exists())
                    self.assertEqual(marker.read_text(), 'reusable build')
                finally:
                    if metadata.exists() and self._alive(int(metadata.read_text())):
                        os.kill(int(metadata.read_text()), signal.SIGTERM)

    def test_config_backend_and_temporary_data_exit_on_api_failure(self):
        with tempfile.TemporaryDirectory(prefix='haypet-cleanup-test-') as directory:
            fixture = Path(directory)
            metadata = fixture / 'backend.json'
            executable = fixture / 'fake-python'
            executable.write_text(f'#!{sys.executable}\n' + '''
import json
import os
from pathlib import Path
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b'{}')
    def do_POST(self):
        self.send_response(503)
        self.end_headers()
    def log_message(self, *args):
        pass

port = int(sys.argv[sys.argv.index('--port') + 1])
with HTTPServer(('127.0.0.1', port), Handler) as server:
    Path(os.environ['HAYPET_CLEANUP_METADATA']).write_text(json.dumps({
        'pid': os.getpid(), 'data': os.environ['DATA_DIR']}))
    server.serve_forever()
''')
            executable.chmod(0o700)
            with socket.socket() as listener:
                listener.bind(('127.0.0.1', 0))
                port = listener.getsockname()[1]
            environment = {
                **os.environ,
                'HAYPET_SERVER_PYTHON': str(executable),
                'HAYPET_PET_CONFIG_API_PORT': str(port),
                'HAYPET_CLEANUP_METADATA': str(metadata),
            }
            process = subprocess.Popen(
                ['bash', str(ROOT / 'scripts/smoke-pet-config-sync.sh')],
                env=environment, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                text=True, start_new_session=True)
            backend_pid = None
            legacy_log = Path(f'/tmp/haypet-pet-config-{port}.log')
            try:
                stdout, stderr = process.communicate(timeout=35)
                self.assertEqual(process.returncode, 22, stdout + stderr)
                self.assertTrue(metadata.exists(), stdout + stderr)
                backend = json.loads(metadata.read_text())
                backend_pid = backend['pid']
                deadline = time.monotonic() + 2
                while self._alive(backend_pid) and time.monotonic() < deadline:
                    time.sleep(0.02)
                self.assertFalse(self._alive(backend_pid),
                                 'Configuration smoke left its backend running')
                self.assertFalse(Path(backend['data']).parent.exists(),
                                 'Configuration smoke retained its temporary data')
                self.assertFalse(legacy_log.exists(),
                                 'Configuration smoke leaked a global raw log')
            finally:
                if metadata.exists() and backend_pid is None:
                    backend_pid = json.loads(metadata.read_text())['pid']
                if backend_pid is not None and self._alive(backend_pid):
                    os.kill(backend_pid, signal.SIGTERM)
                if process.poll() is None:
                    os.killpg(process.pid, signal.SIGTERM)
                    process.communicate(timeout=5)
                legacy_log.unlink(missing_ok=True)

    @staticmethod
    def _alive(pid):
        try:
            os.kill(pid, 0)
            return True
        except ProcessLookupError:
            return False


if __name__ == '__main__':
    unittest.main()

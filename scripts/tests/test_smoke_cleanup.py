"""Exercise smoke routing and cleanup; canonical mode tests need no services."""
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


class CanonicalSmokeModeTest(unittest.TestCase):
    """Run the unchanged shell entry with command/socket doubles, not servers."""

    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix='haypet-smoke-modes-')
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name)
        self.root = self.directory / 'workspace with spaces'
        self.bin = self.directory / 'bin'
        self.runtime = self.directory / 'runtime'
        self.events_path = self.directory / 'events.jsonl'
        self.service_pids = set()
        for path in [self.bin, self.runtime, self.root / 'scripts',
                     self.root / 'server', self.root / 'frontend/node_modules/.bin',
                     self.root / 'flutter/build/web']:
            path.mkdir(parents=True)
        self.script = self.root / 'scripts/smoke-sync-e2e.sh'
        self.script.write_text((ROOT / 'scripts/smoke-sync-e2e.sh').read_text())
        self.build = self.root / 'flutter/build/web/index.html'
        self.build.write_text('reusable build')
        self.stamp = self.root / 'flutter/.dart_tool/flutter_build/current/web_entrypoint.stamp'
        self.stamp.parent.mkdir(parents=True)
        stub = self.bin / 'command-double'
        stub.write_text(f'#!{sys.executable}\n' + '''
import json
import os
from pathlib import Path
import signal
import socket
import sys
import tempfile
import time
from urllib.parse import urlsplit

command = Path(sys.argv[0]).name
args = sys.argv[1:]
log = Path(os.environ['SMOKE_TEST_EVENTS'])

def record(kind, **details):
    entry = {'kind': kind, 'command': command, 'args': args,
             'pid': os.getpid(), **details}
    fd = os.open(log, os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o600)
    try:
        os.write(fd, (json.dumps(entry) + '\\n').encode())
    finally:
        os.close(fd)

def wait_for_service_ports(ports):
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        events = [json.loads(line) for line in log.read_text().splitlines()]
        started = {event['port'] for event in events if event['kind'] == 'service'}
        if set(ports) <= started:
            return
        time.sleep(0.01)
    raise SystemExit('Command double did not start: ' + repr(ports))

record('command')
if command == 'mktemp':
    assert args == ['-d']
    directory = tempfile.mkdtemp(prefix='owned-', dir=os.environ['SMOKE_TEST_RUNTIME'])
    record('temporary', path=directory)
    print(directory)
    raise SystemExit(0)
if command == 'server-python' and args[0] == '-':
    # Execute the actual embedded guard, but never bind a user's real port.
    blocked = json.loads(os.environ['SMOKE_TEST_BLOCKED_PORTS'])
    class Probe:
        def __enter__(self):
            return self
        def __exit__(self, *exc):
            pass
        def setsockopt(self, *args):
            pass
        def bind(self, address):
            record('port-probe', port=address[1])
            if address[1] in blocked:
                raise OSError('simulated occupied user port')
    socket.socket = Probe
    sys.argv = args
    exec(compile(sys.stdin.read(), '<canonical-port-guard>', 'exec'))
    raise SystemExit(0)

role = None
if command == 'server-python' and args[:2] == ['-m', 'uvicorn']:
    role = 'backend'
    port = int(args[args.index('--port') + 1])
elif command == 'python3' and args[:2] == ['-m', 'http.server']:
    role = 'static'
    port = int(args[2])
elif command == 'vite':
    role = 'vue'
    port = int(args[args.index('--port') + 1])
if role:
    record('service', role=role, port=port,
           data=os.environ.get('DATA_DIR'), database=os.environ.get('DATABASE_URL'))
    # This owned child has no socket or HTTP server; cleanup must still stop it.
    while True:
        signal.pause()

if command == 'bash' and 'test/record_sync_real_account_smoke_test.dart' in args:
    record('native-record', api=os.environ.get('HAYPET_NATIVE_RECORD_API_BASE'),
           evidence=os.environ.get('HAYPET_NATIVE_RECORD_EVIDENCE_DIR'))
    outcome = os.environ['SMOKE_TEST_NATIVE_EXIT']
    if outcome in ['INT', 'TERM']:
        os.kill(os.getppid(), getattr(signal, 'SIG' + outcome))
    else:
        raise SystemExit(int(outcome))
elif command == 'curl':
    wait_for_service_ports([urlsplit(args[-1]).port])
elif command == 'sleep' and args == ['2']:
    wait_for_service_ports([int(os.environ['HAYPET_WEB_PORT_A']),
                            int(os.environ['HAYPET_WEB_PORT_B'])])
''')
        stub.chmod(0o700)
        for name in ['bash', 'server-python', 'python3', 'curl', 'sleep', 'mktemp',
                     'npm', 'node', 'git']:
            (self.bin / name).symlink_to(stub)
        (self.root / 'frontend/node_modules/.bin/vite').symlink_to(stub)
        self.addCleanup(self._stop_doubles)

    def _events(self):
        if not self.events_path.exists():
            return []
        return [json.loads(line) for line in self.events_path.read_text().splitlines()]

    def _stop_doubles(self):
        self.service_pids.update(event['pid'] for event in self._events()
                                 if event['kind'] == 'service')
        for pid in self.service_pids:
            if SmokeCleanupTest._alive(pid):
                os.kill(pid, signal.SIGTERM)

    def _run(self, *, native=False, auth=False, web=False, native_exit=0,
             blocked=(), api_port=28180):
        self.events_path.write_text('')
        self.stamp.write_text('unchanged plugin entrypoint')
        environment = {
            'PATH': str(self.bin) + ':/usr/bin:/bin',
            'HOME': str(self.directory), 'TMPDIR': str(self.runtime),
            'HAYPET_SERVER_PYTHON': str(self.bin / 'server-python'),
            'HAYPET_RUN_NATIVE_RECORD_SMOKE': str(int(native)),
            'HAYPET_RUN_AUTH_JOURNEY': str(int(auth)),
            'HAYPET_RUN_WEB_SMOKE': str(int(web)),
            'HAYPET_API_PORT': str(api_port), 'HAYPET_MCP_API_PORT': '28185',
            'HAYPET_PET_CONFIG_API_PORT': '28182',
            'HAYPET_USER_TAG_API_PORT': '28183',
            'HAYPET_WEB_PORT_A': '28190', 'HAYPET_WEB_PORT_B': '28191',
            'HAYPET_VUE_PORT': '28177', 'HAYPET_UI_AUDIT_DIR': 'evidence/native',
            'SMOKE_TEST_EVENTS': str(self.events_path),
            'SMOKE_TEST_RUNTIME': str(self.runtime),
            'SMOKE_TEST_NATIVE_EXIT': str(native_exit),
            'SMOKE_TEST_BLOCKED_PORTS': json.dumps(list(blocked)),
        }
        process = subprocess.Popen(['/bin/bash', str(self.script)],
            env=environment, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True, start_new_session=True)
        try:
            stdout, stderr = process.communicate(timeout=20)
        finally:
            if process.poll() is None:
                os.killpg(process.pid, signal.SIGKILL)
                process.communicate(timeout=5)
            self.service_pids.update(event['pid'] for event in self._events()
                                     if event['kind'] == 'service')
        result = subprocess.CompletedProcess(process.args, process.returncode,
                                             stdout, stderr)
        return result, self._events()

    def _assert_cleaned(self, events):
        for event in events:
            if event['kind'] == 'temporary':
                self.assertFalse(Path(event['path']).exists(), event)
            if event['kind'] == 'service':
                self.assertFalse(SmokeCleanupTest._alive(event['pid']), event)
                if event['data']:
                    self.assertFalse(Path(event['data']).parent.exists())
        self.assertEqual(list(self.runtime.iterdir()), [])
        self.assertEqual(self.build.read_text(), 'reusable build')

    def _assert_native_once(self, events):
        native = [event for event in events if event['kind'] == 'native-record']
        self.assertEqual(len(native), 1)
        self.assertEqual(native[0]['api'], 'http://127.0.0.1:28180/api/v1')
        self.assertEqual(native[0]['evidence'], str(self.root / 'evidence/native'))
        entries = [arg for arg in native[0]['args'] if arg.endswith('_test.dart')]
        self.assertCountEqual(entries, [
            'test/record_sync_real_account_smoke_test.dart',
            'test/photo_sync_real_account_smoke_test.dart',
            'test/settings_sync_real_account_smoke_test.dart',
            'test/media_upload_real_account_smoke_test.dart',
            'test/catalog_sync_real_account_smoke_test.dart',
        ])
        backends = [event for event in events
                    if event['kind'] == 'service' and event['role'] == 'backend']
        self.assertEqual(len(backends), 1)
        backend = backends[0]
        temporary = Path(backend['data']).parent
        self.assertEqual(temporary.parent, self.runtime)
        self.assertEqual(backend['database'], 'sqlite:///' + str(temporary / 'haypet.db'))
        self.assertEqual(backend['port'], 28180)

    def _assert_no_browser(self, events):
        self.assertFalse(any(event['command'] in ['npm', 'node', 'vite']
                             for event in events))
        self.assertFalse(any('flutter build' in ' '.join(event['args'])
                             for event in events))
        self.assertFalse(any(event['kind'] == 'service' and
                             event['role'] in ['static', 'vue'] for event in events))
        self.assertEqual(self.stamp.read_text(), 'unchanged plugin entrypoint')

    def test_native_only_skips_browser_and_ignores_occupied_browser_ports(self):
        result, events = self._run(native=True, blocked=[28190, 28191, 28177])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self._assert_native_once(events)
        self._assert_no_browser(events)
        self.assertEqual([event['port'] for event in events if event['kind'] == 'port-probe'],
                         [28182, 28183, 28185, 28180])
        self._assert_cleaned(events)

    def test_native_failure_and_signals_clean_owned_backend_and_data(self):
        for outcome, expected in [(27, 27), ('INT', 130), ('TERM', 143)]:
            with self.subTest(outcome=outcome):
                result, events = self._run(native=True, native_exit=outcome)
                self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
                self._assert_native_once(events)
                self._assert_no_browser(events)
                self._assert_cleaned(events)

    def test_auth_preserves_http_then_vue_and_shared_modes_run_once(self):
        for native in [False, True]:
            for web in [False, True]:
                with self.subTest(native=native, web=web):
                    result, events = self._run(native=native, auth=True, web=web)
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                    self._assert_native_once(events)
                    builds = [event for event in events if event['kind'] == 'command'
                              and 'flutter build web' in ' '.join(event['args'])]
                    self.assertEqual(len(builds), 1)
                    self.assertIn('HAYPET_DEMO_PREVIEW=false', ' '.join(builds[0]['args']))
                    self.assertEqual(sum(event['command'] == 'npm' for event in events), 1)
                    native_index = next(i for i, event in enumerate(events)
                                        if event['kind'] == 'native-record')
                    vue_index = next(i for i, event in enumerate(events)
                                     if event['kind'] == 'service' and event['role'] == 'vue')
                    journey_index = next(i for i, event in enumerate(events)
                                         if 'scripts/smoke-authenticated-sync-journey.mjs'
                                         in event['args'])
                    self.assertLess(native_index, vue_index)
                    self.assertLess(vue_index, journey_index)
                    self.assertEqual([event['port'] for event in events
                                      if event['kind'] == 'port-probe'],
                                     [28182, 28183, 28185, 28190, 28191, 28180, 28177])
                    self.assertFalse(self.stamp.exists())
                    self._assert_cleaned(events)

    def test_occupied_or_duplicate_api_port_fails_before_services(self):
        for options, message in [({'blocked': [28180]}, 'Port 28180 is occupied'),
                                 ({'api_port': 28182}, 'Test ports must be distinct')]:
            with self.subTest(options=options):
                result, events = self._run(native=True, **options)
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assertIn(message, result.stderr)
                self.assertFalse(any(event['kind'] in ['service', 'native-record']
                                     for event in events))
                self._assert_no_browser(events)
                self._assert_cleaned(events)

    def test_default_mode_keeps_native_opt_in_and_includes_private_media_tests(self):
        result, events = self._run()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertFalse(any(event['kind'] in ['service', 'native-record'] for event in events))
        group = [event for event in events
                 if 'test/native_media_migration_test.dart' in event['args']]
        self.assertEqual(len(group), 1)
        for entry in ['test/media_use_test.dart', 'test/native_media_lifecycle_test.dart']:
            self.assertEqual(group[0]['args'].count(entry), 1)
        self.assertEqual([event['port'] for event in events if event['kind'] == 'port-probe'],
                         [28182, 28183, 28185])
        self._assert_no_browser(events)
        self._assert_cleaned(events)


if __name__ == '__main__':
    unittest.main()

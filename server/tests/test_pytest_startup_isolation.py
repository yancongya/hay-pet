"""Exercise conftest in fresh processes, never against developer data."""

from contextlib import closing
import hashlib
import os
from pathlib import Path
import shutil
import sqlite3
import subprocess
import sys
import textwrap

import pytest


SERVER_DIR = Path(__file__).resolve().parents[1]
STARTUP_ENV = (
    "APP_ENV", "DATA_DIR", "DATABASE_URL", "WEB_STATIC_DIR", "JWT_SECRET",
    "BOOTSTRAP_ADMIN_EMAIL", "BOOTSTRAP_ADMIN_PASSWORD",
)

CHILD_RUNNER = """
import os
from pathlib import Path
import sys
import pytest

keys = sys.argv[1].split(',')
original_env = {key: os.environ.get(key) for key in keys}
original_cwd = Path.cwd()
protected = Path(os.environ['PROTECTED_USER_DIR']).resolve()
accesses = []

def audit(event, args):
    if event not in {'open', 'sqlite3.connect', 'os.mkdir', 'os.remove',
                     'os.rmdir', 'os.rename', 'os.chmod'}:
        return
    paths = args[:2] if event == 'os.rename' else args[:1]
    for value in paths:
        if isinstance(value, (str, bytes)):
            path = Path(os.fsdecode(value)).resolve()
            if path.is_relative_to(protected):
                accesses.append((event, str(path.relative_to(protected))))

sys.addaudithook(audit)
result = pytest.main(sys.argv[2:])
assert {key: os.environ.get(key) for key in keys} == original_env
assert Path.cwd() == original_cwd
assert not accesses, f'pytest accessed external user files: {accesses}'
print('STARTUP_ENV_RESTORED')
raise SystemExit(result)
"""

PROBE = """
import os
from pathlib import Path
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import inspect
from src.config import settings
from src.database import engine, get_db, SessionLocal
from src.main import app
from src.models.user import User

startup = Path(settings.DATA_DIR)
assert startup.parent == Path(os.environ['EXPECTED_BASETEMP'])
assert Path(engine.url.database).parent == startup
assert settings.DATABASE_URL == str(engine.url)
assert settings.JWT_SECRET == os.environ['JWT_SECRET']
assert not (startup / '.jwt_secret').exists()
assert not (startup / '.initial_admin_password').exists()
assert (startup / 'uploads').is_dir()
assert (startup / 'backups').is_dir()
assert get_db not in app.dependency_overrides
assert 'session_version' in {col['name'] for col in inspect(engine).get_columns('users')}
with SessionLocal() as db:
    admin = db.query(User).one()
    assert admin.is_admin
    assert admin.email == 'pytest-bootstrap@haypet.invalid'
Path(os.environ['COLLECT_MARKER']).write_text('collected', encoding='utf-8')
if os.environ['PROBE_MODE'] == 'collection-error':
    raise RuntimeError('intentional collection failure')

@pytest.mark.parametrize('iteration', [1, 2])
def test_request_database_still_isolated(tmp_path, iteration):
    dependency = app.dependency_overrides[get_db]()
    db = next(dependency)
    try:
        assert Path(db.get_bind().url.database) == tmp_path / 'haypet_test.db'
        assert db.get_bind() is not engine
        assert db.query(User).count() == 0
    finally:
        dependency.close()
    client = TestClient(app)
    try:
        response = client.post('/api/v1/auth/register', json={
            'username': 'isolated-request', 'email': 'request@example.com',
            'password': 'disposable-request-password',
        })
        assert response.status_code == 200
        token = response.json()['access_token']
        assert client.get('/api/v1/auth/me', headers={
            'Authorization': f'Bearer {token}',
        }).status_code == 200
    finally:
        client.close()
    with SessionLocal() as db:
        assert db.query(User).count() == 1
        assert db.query(User).one().email == 'pytest-bootstrap@haypet.invalid'
    with Path(os.environ['RUN_MARKER']).open('a', encoding='utf-8') as marker:
        marker.write(f'{iteration}\\n')
"""


def _snapshot(root):
    result = {}
    for path in (root, *root.rglob("*")):
        stat = path.stat()
        digest = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None
        result[str(path.relative_to(root))] = (
            stat.st_mode, stat.st_size, stat.st_mtime_ns, stat.st_ctime_ns, digest,
        )
    return result


@pytest.mark.parametrize("mode", [
    "collect", "run", "collection-error", "late-collect", "late-run",
])
@pytest.mark.parametrize("config_source", ["environment", "dotenv", "defaults"])
def test_pytest_startup_leaves_external_user_files_untouched(tmp_path, mode, config_source):
    user_dir = tmp_path / "external-user"
    cwd = user_dir / "workdir"
    cwd.mkdir(parents=True)
    data_dir = cwd / "data" if config_source == "defaults" else user_dir / "configured-data"
    db_path = cwd / "haypet.db" if config_source == "defaults" else user_dir / "configured.db"
    data_dir.mkdir()
    jwt_sentinel = "external-jwt-sentinel-never-use-in-tests-123456789"
    password_sentinel = "external-admin-sentinel-never-use"
    (data_dir / ".jwt_secret").write_text(jwt_sentinel, encoding="utf-8")
    (data_dir / ".initial_admin_password").write_text(password_sentinel, encoding="utf-8")
    with closing(sqlite3.connect(db_path)) as db:
        db.execute("CREATE TABLE sentinel (value TEXT)")
        db.execute("INSERT INTO sentinel VALUES ('synthetic user data')")
        db.commit()

    sandbox = tmp_path / "suite"
    tests = sandbox / "server" / "tests"
    tests.mkdir(parents=True)
    shutil.copyfile(SERVER_DIR / "tests" / "conftest.py", tests / "conftest.py")
    (tests / "test_probe.py").write_text(textwrap.dedent(PROBE), encoding="utf-8")
    (sandbox / "pytest.ini").write_text("[pytest]\n", encoding="utf-8")
    basetemp = tmp_path / "pytest-temp"
    collect_marker = tmp_path / "collected"
    run_marker = tmp_path / "executed"
    env = {key: os.environ[key] for key in (
        "PATH", "SYSTEMROOT", "WINDIR", "LANG", "LC_ALL", "LC_CTYPE",
    ) if key in os.environ}
    env.update({
        "HOME": str(user_dir),
        "USERPROFILE": str(user_dir),
        "PYTHONPATH": str(SERVER_DIR),
        "PYTHONDONTWRITEBYTECODE": "1",
        "PYTEST_DISABLE_PLUGIN_AUTOLOAD": "1",
        "PROTECTED_USER_DIR": str(user_dir),
        "EXPECTED_BASETEMP": str(basetemp),
        "COLLECT_MARKER": str(collect_marker),
        "RUN_MARKER": str(run_marker),
        "PROBE_MODE": mode,
    })
    external_config = {
        "DATA_DIR": str(data_dir),
        "DATABASE_URL": f"sqlite:///{db_path}",
        "JWT_SECRET": jwt_sentinel,
    }
    if config_source == "environment":
        env.update(external_config)
        env.update({
            "BOOTSTRAP_ADMIN_EMAIL": "external-owner@example.com",
            "BOOTSTRAP_ADMIN_PASSWORD": password_sentinel,
        })
    elif config_source == "dotenv":
        (cwd / ".env").write_text(
            "\n".join(f"{key}={value}" for key, value in external_config.items()),
            encoding="utf-8",
        )

    before = _snapshot(user_dir)
    args = [
        sys.executable, "-B", "-c", textwrap.dedent(CHILD_RUNNER),
        ",".join(STARTUP_ENV), "-c", str(sandbox / "pytest.ini"),
        "--basetemp", str(basetemp), "-p", "no:cacheprovider", "-s", "-q",
        "--tb=short", str(sandbox if mode.startswith("late-") else tests),
    ]
    if mode.endswith("collect"):
        args.append("--collect-only")
    result = subprocess.run(
        args, cwd=cwd, env=env, capture_output=True, text=True, timeout=60,
    )
    output = result.stdout + result.stderr
    assert _snapshot(user_dir) == before, "pytest modified external user files"
    assert all(value not in output for value in (
        jwt_sentinel, password_sentinel, "pytest-bootstrap@haypet.invalid",
    )), "pytest printed bootstrap credentials"
    assert result.returncode == (2 if mode == "collection-error" else 0), output
    assert "STARTUP_ENV_RESTORED" in output
    assert collect_marker.read_text(encoding="utf-8") == "collected"
    if mode.endswith("run"):
        assert run_marker.read_text(encoding="utf-8").splitlines() == ["1", "2"]
    else:
        assert not run_marker.exists()

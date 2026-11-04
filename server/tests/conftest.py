from collections.abc import Generator
from contextlib import redirect_stdout
import importlib.util
import io
from pathlib import Path
import secrets
import sys
import types

import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker


def _install_mcp_test_stub() -> None:
    """Keep API contract tests independent from the optional MCP runtime."""

    async def _asgi_404(scope, receive, send):
        if scope["type"] != "http":
            return
        await send(
            {
                "type": "http.response.start",
                "status": 404,
                "headers": [(b"content-type", b"text/plain")],
            }
        )
        await send({"type": "http.response.body", "body": b"MCP disabled in tests"})

    class _FastMCP:
        def __init__(self, *args, **kwargs):
            pass

        def tool(self, *args, **kwargs):
            def _decorator(func):
                return func

            return _decorator

        def sse_app(self):
            return _asgi_404

    class _Context:
        pass

    class _TransportSecuritySettings:
        def __init__(self, *args, **kwargs):
            pass

    mcp_module = types.ModuleType("mcp")
    server_module = types.ModuleType("mcp.server")
    fastmcp_module = types.ModuleType("mcp.server.fastmcp")
    transport_module = types.ModuleType("mcp.server.transport_security")
    fastmcp_module.Context = _Context
    fastmcp_module.FastMCP = _FastMCP
    transport_module.TransportSecuritySettings = _TransportSecuritySettings
    sys.modules.setdefault("mcp", mcp_module)
    sys.modules.setdefault("mcp.server", server_module)
    sys.modules.setdefault("mcp.server.fastmcp", fastmcp_module)
    sys.modules.setdefault("mcp.server.transport_security", transport_module)


if importlib.util.find_spec("mcp") is None:
    _install_mcp_test_stub()


@pytest.hookimpl(trylast=True)
def pytest_configure(config: pytest.Config) -> None:
    if any(name == "src" or name.startswith("src.") for name in sys.modules):
        raise pytest.UsageError(
            "src was imported before test startup isolation; run pytest in a fresh process"
        )

    # Fixtures run too late: collection imports main and bootstraps the instance.
    # pytest has configured its temp factory, also for late conftest discovery.
    startup_dir = config._tmp_path_factory.mktemp("haypet-startup")
    environment = pytest.MonkeyPatch()
    config.add_cleanup(environment.undo)
    for name, value in {
        "APP_ENV": "test",
        "DATA_DIR": str(startup_dir),
        "DATABASE_URL": f"sqlite:///{startup_dir / 'startup.db'}",
        "WEB_STATIC_DIR": str(startup_dir / "static"),
        "JWT_SECRET": secrets.token_hex(32),
        "BOOTSTRAP_ADMIN_EMAIL": "pytest-bootstrap@haypet.invalid",
        "BOOTSTRAP_ADMIN_PASSWORD": secrets.token_urlsafe(24),
    }.items():
        environment.setenv(name, value)

    with pytest.MonkeyPatch.context() as imports:
        imports.syspath_prepend(str(Path(__file__).resolve().parents[1]))
        # Settings reads .env relative to cwd; never read the developer's copy.
        imports.chdir(startup_dir)
        # bootstrap_admin prints its password even when supplied via the environment.
        with redirect_stdout(io.StringIO()):
            from src.database import engine

            config.add_cleanup(engine.dispose)
            import src.main  # noqa: F401


@pytest.fixture(autouse=True)
def isolated_test_db(tmp_path) -> Generator[None, None, None]:
    from src.database import Base, get_db
    from src.main import app

    db_path = tmp_path / "haypet_test.db"
    test_engine = create_engine(
        f"sqlite:///{db_path}",
        connect_args={"check_same_thread": False},
    )
    TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=test_engine)

    Base.metadata.create_all(bind=test_engine)

    def override_get_db() -> Generator[Session, None, None]:
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    try:
        yield
    finally:
        app.dependency_overrides.pop(get_db, None)
        test_engine.dispose()

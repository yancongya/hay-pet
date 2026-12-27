from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, DeclarativeBase, Session
from .config import settings

engine = create_engine(settings.DATABASE_URL, connect_args={"check_same_thread": False})
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


class Base(DeclarativeBase):
    pass


def reserve_sqlite_writer(db: Session) -> None:
    """Reserve SQLite's writer before a read-then-write decision.

    SELECT does not necessarily start a transaction under sqlite3 legacy
    transaction control. This is the shared sync/configuration write boundary.
    Other database dialects keep their own transaction semantics.
    """
    connection = db.connection()
    if (connection.dialect.name == "sqlite"
            and not connection.connection.driver_connection.in_transaction):
        connection.exec_driver_sql("BEGIN IMMEDIATE")


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

from datetime import UTC, datetime


def utc_now() -> datetime:
    """Return naive UTC for existing SQLAlchemy DateTime columns."""
    return datetime.now(UTC).replace(tzinfo=None)

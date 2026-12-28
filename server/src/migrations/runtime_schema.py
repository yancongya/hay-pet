from __future__ import annotations

from sqlalchemy import inspect, text


SQLITE_OPTIONAL_COLUMNS: dict[str, list[tuple[str, str]]] = {
    "users": [
        ("session_version", "INTEGER NOT NULL DEFAULT 0"),
    ],
    "sync_changes": [
        ("request_fingerprint", "VARCHAR(64)"),
    ],
    "photos": [
        ("mime_type", "VARCHAR(100)"),
        ("size_bytes", "INTEGER"),
        ("duration_seconds", "INTEGER"),
        ("storage_key", "VARCHAR"),
        ("metadata", "VARCHAR"),
    ],
    "event_records": [
        ("metadata", "VARCHAR"),
        ("tag_ids", "VARCHAR"),
    ],
    "pets": [
        ("personality_tags", "JSON NOT NULL DEFAULT '[]'"),
        ("habit_tags", "JSON NOT NULL DEFAULT '[]'"),
        ("neutered", "BOOLEAN"),
        ("allergies", "VARCHAR"),
        ("medical_history", "VARCHAR"),
        ("acquisition_price", "FLOAT"),
        ("profile_field_order", "JSON NOT NULL DEFAULT '[]'"),
        ("hidden_profile_fields", "JSON NOT NULL DEFAULT '[]'"),
        ("custom_profile_fields", "JSON NOT NULL DEFAULT '[]'"),
    ],
}


def ensure_runtime_schema(engine) -> None:
    if engine.dialect.name != "sqlite":
        return

    inspector = inspect(engine)
    table_names = set(inspector.get_table_names())

    with engine.begin() as connection:
        for table, columns in SQLITE_OPTIONAL_COLUMNS.items():
            if table not in table_names:
                continue
            existing = {column["name"] for column in inspector.get_columns(table)}
            for name, column_type in columns:
                if name not in existing:
                    connection.execute(
                        text(f"ALTER TABLE {table} ADD COLUMN {name} {column_type}")
                    )
        if "sync_changes" in table_names:
            connection.execute(text(
                "CREATE UNIQUE INDEX IF NOT EXISTS ix_sync_changes_user_request "
                "ON sync_changes (user_id, request_fingerprint)"
            ))

#!/usr/bin/env python3
"""Audit an authorized standalone SQLite copy; never repair or initialize it."""

import argparse
import json
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "server"))

from src.services.record_history_audit import AuditError, AuditLimits, audit_database


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database-copy", required=True, type=Path)
    parser.add_argument("--user-id", action="append", required=True)
    parser.add_argument("--cursor")
    parser.add_argument("--output", type=Path, help="Create a new report file; existing files are never overwritten.")
    parser.add_argument("--max-entities", type=int, default=200)
    parser.add_argument("--max-history", type=int, default=500)
    parser.add_argument("--max-payload-bytes", type=int, default=262144)
    parser.add_argument("--max-total-history", type=int, default=20000)
    parser.add_argument("--max-total-payload-bytes", type=int, default=16777216)
    parser.add_argument("--max-database-bytes", type=int, default=1073741824)
    parser.add_argument("--timeout-seconds", type=float, default=15)
    args = parser.parse_args()
    try:
        limits = AuditLimits(max_entities=args.max_entities, max_history_per_entity=args.max_history,
                             max_payload_bytes=args.max_payload_bytes,
                             max_total_history_rows=args.max_total_history,
                             max_total_payload_bytes=args.max_total_payload_bytes,
                             deadline_seconds=args.timeout_seconds, max_database_bytes=args.max_database_bytes)
        report = audit_database(args.database_copy, user_ids=args.user_id, limits=limits, cursor=args.cursor)
        encoded = json.dumps(report, ensure_ascii=True, indent=2, allow_nan=False) + "\n"
        if args.output:
            source = str(args.database_copy.resolve())
            if str(args.output.resolve()) in {source + suffix for suffix in ("", "-wal", "-shm", "-journal")}:
                raise AuditError("output_is_database")
            try:
                with args.output.open("x", encoding="utf-8") as target:
                    target.write(encoded)
            except FileExistsError:
                raise AuditError("output_exists") from None
            except OSError:
                raise AuditError("output_unavailable") from None
        else:
            print(encoded, end="")
        return 0 if report["coverage"]["entire_scope"] else 2
    except AuditError as error:
        print(json.dumps({"error": error.code, "read_only": True}), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

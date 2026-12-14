#!/usr/bin/env python3
"""Audit two quiescent phone backups without opening their archived SQLite files."""
import argparse
import hashlib
import json
import shutil
import sqlite3
import tempfile
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("before", type=Path)
parser.add_argument("after", type=Path)
parser.add_argument("--output", required=True, type=Path)
args = parser.parse_args()
assert not args.output.exists(), "Keep previous audit evidence"
excluded_tables = {"Z_METADATA", "Z_PRIMARYKEY", "Z_MODELCACHE"}


def snapshot(backup, temporary):
    manifest = json.loads((backup / "manifest.json").read_text())["files"]
    target = temporary / backup.name
    target.mkdir()
    for name in ["default.store", "default.store-wal"]:
        relative = "Library/Application Support/" + name
        source = backup / "container" / relative
        if relative not in manifest:
            assert name.endswith("-wal") and not source.exists()
            continue
        with source.open("rb") as stream:
            assert hashlib.file_digest(stream, "sha256").hexdigest() == manifest[relative]["sha256"]
        shutil.copy2(source, target / name)
    connection = sqlite3.connect(target / "default.store")
    assert connection.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
    return connection


with tempfile.TemporaryDirectory(prefix="v78-exact-audit-") as directory:
    before = snapshot(args.before.resolve(), Path(directory))
    after = snapshot(args.after.resolve(), Path(directory))
    try:
        def tables(connection):
            return {row[0] for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type='table' AND name GLOB 'Z*'"
            )} - excluded_tables

        assert tables(before) == tables(after) and len(tables(before)) == 12
        result = {}
        for table in sorted(tables(before)):
            left_schema = before.execute(f'PRAGMA table_info("{table}")').fetchall()
            right_schema = after.execute(f'PRAGMA table_info("{table}")').fetchall()
            assert left_schema == right_schema, table
            columns = [row[1] for row in left_schema if row[1] != "Z_OPT"]
            projection = ",".join('"' + column + '"' for column in columns)
            query = f'SELECT {projection} FROM "{table}" ORDER BY Z_PK'
            left = before.execute(query).fetchall()
            right = after.execute(query).fetchall()
            result[table] = {"beforeRows": len(left), "afterRows": len(right),
                             "allBusinessColumnsEqual": left == right}
        report = {"passed": all(row["allBusinessColumnsEqual"] for row in result.values()),
                  "scope": "All 12 business/read/queue tables; payload and summary bytes included; only Z_OPT excluded",
                  "originalCoreFilesMatchManifests": True, "tables": result}
        args.output.write_text(json.dumps(report, indent=2))
        print(json.dumps(report))
        assert report["passed"], "Difference preserved in report; investigate before acceptance"
    finally:
        before.close()
        after.close()

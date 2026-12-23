"""Seal and inspect redacted CuePhys receipt metadata, never the actual binaries."""

import argparse
from datetime import datetime
import hashlib
import json
from pathlib import Path
import re
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[2] / "releases"
PRODUCT = "com.youbilliards.cuephys"
IDENTITY = ("product", "version", "build", "receipt", "channel")
CHECKS = tuple(f"T{i:02d}" for i in range(1, 16))
REFERENCES = ("owners", "source", "toolchain", "dependencies", "lfs", "configuration",
              "app_extension", "signatures", "symbols", "difference", "recovery", "services")
STAGES = ("submitted", "approved", "released", "downloadable", "purchasable", "correction")
ID = r"[a-zA-Z0-9][a-zA-Z0-9._-]{0,95}"
VERSION = r"[0-9]{1,10}(?:\.[0-9]{1,10}){0,2}"
SHA = r"[a-f0-9]{64}"
LIMIT = 32 * 1024 * 1024
REDACT = re.compile(r"FAKE_PRIVATE_|PRIVATE KEY-----|/Users/|(?:^|[\"/])\.\./|"
                    r"(?:Bearer|Basic)\s+[a-zA-Z0-9+/=.]{20,}|[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}|"
                    r"(?:api[_-]?key|password|secret|token)[\"']?\s*[:=]\s*\S|javascript:|"
                    r"<\s*/?\s*(script|iframe|img|svg|object|embed)\b", re.I)


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def matches(value, pattern=ID):
    return isinstance(value, str) and bool(re.fullmatch(pattern, value))


def fields(item, required, optional=()):
    require(isinstance(item, dict) and set(required) <= item.keys()
            and item.keys() <= set(required) | set(optional), "invalid fields")


def timestamp(value):
    require(matches(value, r"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}"
                          r"(?:\.[0-9]{1,6})?(?:Z|[+-][0-9]{2}:[0-5][0-9])"),
            "timestamp with timezone required")
    parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    require(parsed.tzinfo is not None, "timezone required")
    return parsed


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def _unique(pairs):
    result = dict(pairs)
    require(len(result) == len(pairs), "duplicate JSON key")
    return result


def decode(raw):
    result = json.loads(raw.decode("utf-8"), object_pairs_hook=_unique,
                        parse_constant=lambda _: require(False, "invalid JSON value"))
    require(not REDACT.search(json.dumps(result, ensure_ascii=False)), "redaction required")
    return result


def _access(value):
    """Reject restricted data even in nested evidence and relationship records."""
    if isinstance(value, list):
        for entry in value:
            _access(entry)
    elif isinstance(value, dict):
        require(value.get("visibility", "internal") in ("internal", "public"), "restricted record")
        for entry in value.values():
            _access(entry)


def encode(data):
    return (json.dumps(data, sort_keys=True, ensure_ascii=False, allow_nan=False) + "\n").encode()


def safe_path(path):
    path = Path(path).absolute()
    # macOS exposes the standard temporary directory via /var or /tmp.
    if sys.platform == "darwin" and len(path.parts) >= 2 and path.parts[1] in ("var", "tmp"):
        expected = Path("/private") / path.parts[1]
        if Path("/", path.parts[1]).resolve() == expected:
            path = expected.joinpath(*path.parts[2:])
    require(".." not in path.parts and not any(p.is_symlink() for p in (path, *path.parents)),
            "relative traversal or symlink")
    return path


def read(path):
    path = safe_path(path)
    require(path.is_file() and path.stat().st_size <= LIMIT, "missing or invalid summary file")
    return path.read_bytes()


def location(root, version, build, receipt):
    require(matches(version, VERSION) and matches(build, VERSION) and matches(receipt),
            "invalid receipt address")
    return safe_path(Path(root) / version / build / receipt)


def reference(value):
    fields(value, ("ref", "sha256"))
    require(matches(value["ref"]) and matches(value["sha256"], SHA), "invalid evidence reference")


def validate(manifest, handbook_bytes):
    """Require identity and provenance. Absent secondary evidence remains visible."""
    fields(manifest, (*IDENTITY, "schema", "received_at", "commit", "inputs_sha256",
                      "handbook_sha256", "artifacts"),
           ("rc", "fixture", "checks", "references"))
    require(type(manifest["schema"]) is int and manifest["schema"] == 1, "unsupported schema")
    require(manifest["product"] == PRODUCT and matches(manifest["channel"])
            and matches(manifest.get("rc", "unknown")) and type(manifest.get("fixture", False)) is bool,
            "invalid product or channel")
    require(matches(manifest["version"], VERSION) and matches(manifest["build"], VERSION)
            and matches(manifest["receipt"]), "invalid receipt ID")
    timestamp(manifest["received_at"])
    require(matches(manifest["commit"], r"[a-f0-9]{40}") and matches(manifest["inputs_sha256"], SHA),
            "source identity required")
    fields(manifest["artifacts"], ("archive",), ("export", "distribution", "dsym"))
    fields(manifest.get("references", {}), (), REFERENCES)
    for evidence in (*manifest["artifacts"].values(), *manifest.get("references", {}).values()):
        reference(evidence)
    checks = manifest.get("checks", {})
    fields(checks, (), CHECKS)
    for check in checks.values():
        fields(check, ("status",), ("evidence",))
        require(check["status"] in ("pass", "fail", "untested", "blocked", "skipped"), "bad test status")
        if check["status"] != "untested" or "evidence" in check:
            reference(check.get("evidence"))
    require(manifest["handbook_sha256"] == digest(handbook_bytes), "handbook digest mismatch")
    book = decode(handbook_bytes)
    require(isinstance(book, dict) and isinstance(book.get("items"), list), "items array required")
    _access(book)
    for key in (*IDENTITY, "commit", "inputs_sha256"):
        if key in book:
            require(book[key] == manifest[key], "handbook identity mismatch")
    schema = book.get("schema", 1)
    require(type(schema) is int and schema in (1, 2), "unsupported handbook schema")
    ids = set()
    for card in book["items"]:
        require(isinstance(card, dict) and all(isinstance(card.get(k), str) and card[k].strip()
                                               for k in ("id", "title")), "invalid card")
        require(card["id"] not in ids, "duplicate card")
        require(type(card.get("schema", 1)) is int and card.get("schema", 1) in (1, 2),
                "unsupported card schema")
        require(matches(card["id"], r"[a-zA-Z0-9][a-zA-Z0-9_.-]*")
                and card["id"] not in ("constructor", "prototype"), "invalid card ID")
        ids.add(card["id"])
    stale = book.get("stale", [])
    require(isinstance(stale, list) and all(isinstance(k, str) and k in ids for k in stale)
            and len(set(stale)) == len(stale), "invalid stale IDs")
    missing = [f"references.{k}" for k in REFERENCES if k not in manifest.get("references", {})]
    missing += [f"checks.{k}" for k in CHECKS if k not in checks]
    missing += [f"artifacts.{k}" for k in ("distribution", "dsym") if k not in manifest["artifacts"]]
    if not ids:
        missing.append("handbook.items")
    if not manifest.get("rc"):
        missing.append("rc")
    return missing


def _seal(folder, files):
    """Write a complete generation privately before publishing the directory."""
    safe_path(folder)
    require(not folder.exists(), "receipt or event already exists")
    folder.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".stage-", dir=folder.parent) as tmp:
        stage = Path(tmp)
        for name, data in files.items():
            (stage / name).write_bytes(data)
        checksums = {name: digest(raw) for name, raw in files.items()}
        (stage / "seal.json").write_bytes(encode(checksums))
        # The sole custodian serializes writes. Never replace a populated directory.
        require(not folder.exists(), "concurrent writer")
        stage.rename(folder)


def _unseal(folder, names):
    files = {name: read(folder / name) for name in names}
    seal = read(folder / "seal.json")
    require(decode(seal) == {n: digest(raw) for n, raw in files.items()}, "seal mismatch")
    return files, digest(seal)


def _snapshot(root, version, build, receipt):
    folder = location(root, version, build, receipt)
    files, seal = _unseal(folder, ("receipt.json", "handbook.json"))
    manifest = decode(files["receipt.json"])
    raw = files["handbook.json"]
    missing = validate(manifest, raw)
    require(not manifest.get("fixture") or ROOT not in folder.parents, "fixture in official tree")
    require((version, build, receipt) == tuple(manifest[k] for k in ("version", "build", "receipt")),
            "misfiled candidate")
    return manifest, raw, seal, missing


def receive(root, manifest_path, handbook_path):
    """Store only a previously reviewed, redacted candidate summary and export."""
    meta, raw = read(manifest_path), read(handbook_path)
    manifest = decode(meta)
    validate(manifest, raw)
    address = tuple(manifest[k] for k in ("version", "build", "receipt"))
    folder = location(root, *address)
    require(not manifest.get("fixture") or ROOT not in folder.parents, "fixture in official tree")
    _seal(folder, {"receipt.json": meta, "handbook.json": raw})
    return verify(root, *address)


def _event_dir(root, version, build, receipt):
    return location(Path(root) / "events", version, build, receipt)


def _validate_event(event, manifest, seal):
    fields(event, (*IDENTITY, "event_id", "kind", "recorded_at", "effective_at",
                   "seal_sha256", "artifact", "artifact_sha256", "evidence"),
           ("regions", "item", "subject", "summary"))
    require(matches(event["event_id"]) and event["kind"] in STAGES, "invalid event")
    require(all(event[k] == manifest[k] for k in IDENTITY) and event["seal_sha256"] == seal,
            "wrong receipt")
    artifact = event["artifact"]
    require(artifact in ("archive", "export", "distribution") and artifact in manifest["artifacts"]
            and event["artifact_sha256"] == manifest["artifacts"][artifact]["sha256"], "wrong binary")
    recorded = timestamp(event["recorded_at"])
    require(recorded >= max(timestamp(manifest["received_at"]), timestamp(event["effective_at"])),
            "invalid event timeline")
    reference(event["evidence"])
    if event["kind"] == "correction":
        require(matches(event.get("subject")) and isinstance(event.get("summary"), str)
                and 0 < len(event["summary"].strip()) <= 240, "correction lacks subject or summary")
    else:
        require("summary" not in event and "subject" not in event, "unexpected correction")
    if event["kind"] in ("released", "downloadable", "purchasable"):
        require(artifact == "distribution" and event.get("regions"), "distribution and regions required")
    if "regions" in event:
        regions = event["regions"]
        require(isinstance(regions, list) and all(matches(r, r"[A-Z]{2,3}") for r in regions)
                and len(set(regions)) == len(regions), "invalid regions")
    if "item" in event or event["kind"] == "purchasable":
        require(matches(event.get("item")), "item ID required")


def add_event(root, event_path):
    raw = read(event_path)
    event = decode(raw)
    require(isinstance(event, dict), "invalid event")
    address = tuple(event.get(k) for k in ("version", "build", "receipt"))
    manifest, _, seal, _ = _snapshot(root, *address)
    _validate_event(event, manifest, seal)
    if event["kind"] != "correction":
        require(not verify(root, *address)["conflicts"], "unresolved candidate conflict")
    _seal(_event_dir(root, *address) / event["event_id"], {"proof.json": raw})
    return verify(root, *address)


def _children(parent):
    if parent.exists():
        for p in sorted(parent.iterdir()):
            if not p.name.startswith("."):
                require(matches(p.name) and not p.is_symlink() and p.is_dir(), "invalid receipt tree")
                yield p


def read_verified(root, version, build, receipt, *, as_of=None):
    """Return (verified handbook bytes, report) without re-opening the frozen book.

    as_of is an inclusive, timezone-aware ISO timestamp of knowledge, not event
    effect. Damage found today remains visible, even in an older view.
    """
    manifest, raw, seal, missing = _snapshot(root, version, build, receipt)
    cutoff = timestamp(as_of) if as_of is not None else None
    require(not cutoff or timestamp(manifest["received_at"]) <= cutoff, "receipt not yet known")
    conflicts = []
    for p in _children(location(root, version, build, receipt).parent):
        if p.name == receipt:
            continue
        other, _, _, _ = _snapshot(root, version, build, p.name)
        if cutoff and timestamp(other["received_at"]) > cutoff:
            continue
        reasons = [k for k in ("inputs_sha256", "commit") if manifest[k] != other[k]]
        a, b = manifest["artifacts"], other["artifacts"]
        reasons += [k for k in sorted(a.keys() & b.keys()) if a[k]["sha256"] != b[k]["sha256"]]
        if reasons:
            conflicts.append({"receipt": p.name, "fields": reasons})
    events = []
    for p in _children(_event_dir(root, version, build, receipt)):
        try:
            files, _ = _unseal(p, ("proof.json",))
            event = decode(files["proof.json"])
            _validate_event(event, manifest, seal)
            require(event["event_id"] == p.name, "misfiled event")
        except (ValueError, OSError):
            missing.append("events.invalid." + p.name)
            continue
        if not cutoff or timestamp(event["recorded_at"]) <= cutoff:
            events.append(event)
    events.sort(key=lambda e: (timestamp(e["recorded_at"]), e["event_id"]))
    has_release = any(e["kind"] == "released" for e in events)
    if not has_release:
        missing.append("events.released")
    fixture = manifest.get("fixture", False)
    return raw, {"identity": {k: manifest[k] for k in IDENTITY}, "sealed": True, "fixture": fixture,
            "received_at": manifest["received_at"], "as_of": as_of, "rc": manifest.get("rc"),
            "commit": manifest["commit"], "inputs_sha256": manifest["inputs_sha256"],
            "checks": manifest.get("checks", {}), "artifacts": manifest["artifacts"],
            "references": manifest.get("references", {}),
            "seal_sha256": seal, "handbook_sha256": digest(raw), "conflicts": conflicts,
            "events": events, "missing": missing, "has_release_evidence": has_release,
            "released": has_release and not conflicts and not fixture
                        and not any(k.startswith("events.invalid.") for k in missing)}


def verify(root, version, build, receipt, *, as_of=None):
    """A release event documents a decision, not storefront availability."""
    return read_verified(root, version, build, receipt, as_of=as_of)[1]


def inventory(root):
    """Enumerate only versioned candidate metadata. Never guess a latest release."""
    folder = safe_path(root)
    records = []
    if not folder.exists():
        return records
    for version in sorted(folder.iterdir()):
        if not matches(version.name, VERSION):
            continue
        require(not version.is_symlink() and version.is_dir(), "invalid version directory")
        for build in _children(version):
            for receipt in _children(build):
                report = verify(root, version.name, build.name, receipt.name)
                records.append({k: report[k] for k in
                                ("identity", "fixture", "conflicts", "missing", "released", "seal_sha256")})
    return records


def restore(root, version, build, receipt, destination):
    """Export the frozen book to a new file without consulting current cards."""
    raw, _ = read_verified(root, version, build, receipt)
    target = safe_path(destination)
    require(safe_path(root) not in target.parents and ROOT not in target.parents,
            "restore outside receipt tree")
    with target.open("xb") as stream:
        stream.write(raw)
    require(digest(read(target)) == digest(raw), "restore mismatch")
    return target


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("list")
    for command in ("check", "receive"):
        cmd = sub.add_parser(command)
        cmd.add_argument("manifest")
        cmd.add_argument("handbook")
    sub.add_parser("event").add_argument("event")
    for command in ("verify", "restore"):
        cmd = sub.add_parser(command)
        cmd.add_argument("version")
        cmd.add_argument("build")
        cmd.add_argument("receipt")
        if command == "restore":
            cmd.add_argument("destination")
        else:
            cmd.add_argument("--as-of", help="inclusive recorded time, e.g. 2026-12-21T08:00:00Z")
    args = parser.parse_args(argv)
    try:
        if args.action == "list":
            result = {"records": inventory(args.root)}
        elif args.action == "check":
            result = {"missing": validate(decode(read(args.manifest)), read(args.handbook))}
        elif args.action == "receive":
            result = receive(args.root, args.manifest, args.handbook)
        elif args.action == "event":
            result = add_event(args.root, args.event)
        elif args.action == "verify":
            result = verify(args.root, args.version, args.build, args.receipt, as_of=args.as_of)
        else:
            restore(args.root, args.version, args.build, args.receipt, args.destination)
            result = {"restored": True}
        print(json.dumps(result, ensure_ascii=False, indent=2))
        for row in result.get("records", [result]):
            if row.get("conflicts") or any(m.startswith("events.invalid.") for m in row.get("missing", [])):
                return 2
        return 0
    except (OSError, ValueError, TypeError, RecursionError):
        print("Receipt rejected. Check identity, fields, paths and seal.", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

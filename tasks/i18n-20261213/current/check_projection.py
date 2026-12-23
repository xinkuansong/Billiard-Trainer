"""Read offline translations through the Swift DTOs and packet reader without installing them."""
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import json
import subprocess
from collections import Counter
import sys

from content import ROOT, SOURCES, validate
from check_pilot_bundle import compile_content_reader
from crossrefs import audit
from progress import rows, LANGUAGES
from landscape_review import HERE, LANGS, review, audit as orientations


def verify_output(output, requests, inventory, images):
    """Require one actual Swift result per expected document/language, including selected images."""
    documents = {row['ID']: row for row in inventory}
    expected = {(identifier, lang) for identifier in documents for lang in LANGUAGES}
    pairs = [(r['id'], r['lang']) for r in requests]
    if len(documents) != len(inventory) or len(pairs) != len(expected) or set(pairs) != expected:
        raise ValueError('request inventory is incomplete or duplicated')
    if not images.issubset({key for key in documents if key.startswith('drill_')}):
        raise ValueError('unknown image selection')
    wanted = Counter()
    for r in requests:
        row = documents[r['id']]
        count = int(row['计划课次' if r['id'].startswith('plan_') else '节'])
        wanted[(r['id'], r['lang'], str(r['count']), str(count), str(len(r['rotated'])), r['packetDigest'])] += 1
        wanted[('damaged', r['id'], r['lang'], r['probePath'], 'direction', 'blank', 'replacement')] += 1
        if r['id'] in images:
            wanted[('reader', r['id'], r['lang'], row['图'])] += 1
    actual = Counter()
    for line in output.splitlines():
        parts = tuple(line.split())
        if parts[:1] == ('reader',):
            modes = ('text-only',) if parts[3:4] == ('0',) else ('original+scene', 'missing+swapped')
            if (len(parts) != 7 + len(modes) or parts[4] not in ('current', 'candidate')
                    or parts[5:-2] != modes or parts[-2] != 'cache' or not parts[-1].isdigit()
                    or int(parts[-1]) <= 0):
                raise ValueError(f'incomplete reader evidence: {line}')
            parts = parts[:4]
        actual[parts] += 1
    if actual != wanted:
        raise ValueError(f'Swift projection mismatch: missing {list((wanted - actual).items())[:3]}, '
                         f'unexpected {list((actual - wanted).items())[:3]}')


def compile_reader(work, driver):
    compile_content_reader(ROOT, work, driver)


def prepare_requests():
    inventory = rows('content-queue.csv')
    report = audit(required={row['内容包'] for row in inventory})
    if report["blocked"]:
        raise ValueError(report["blocked"][:3])
    fields = orientations()["fields"]
    rules = json.loads((HERE / "landscape-fields.json").read_bytes())
    rotations = review(fields, rules)
    changed = {}
    for row in rotations:
        for language in LANGS:
            changed.setdefault((row["drill"], language), {})[row["path"]] = row["texts"][language]["landscape"]
    requests = []
    for identifier, (path, digest) in sorted(SOURCES.items()):
        for lang in LANGS:
            packet = HERE / "drafts" / lang / (identifier + ".json")
            raw = packet.read_bytes()
            packet_digest = hashlib.sha256(raw).hexdigest()
            if report['candidateSHA256'][lang + '/' + identifier] != packet_digest:
                raise ValueError(f'draft changed after cross-reference audit: {packet}')
            texts = validate(identifier, lang, raw)
            expected = {r["path"] for r in fields if r["drill"] == identifier}
            rotated = changed.get((identifier, lang), {})
            if rotated.keys() != expected:
                raise ValueError(f"unverified directions: {identifier} {expected ^ rotated.keys()}")
            # Exercise a nested lesson/section so a successful top-level lookup cannot hide partial fallback.
            if identifier.startswith('plan_'):
                paths = [p for p in texts if '.lesson' in p and p.endswith('/title')]
            else:
                paths = [p for p in texts if p.startswith('tutorial/') and p.endswith(('/content', '/text'))]
            if not paths:
                raise ValueError(f'No nested field to verify in {identifier}/{lang}')
            requests.append(dict(id=identifier, lang=lang, source=str(path), digest=digest, probePath=max(paths),
                                 packet=str(packet), packetDigest=packet_digest,
                                 count=len(texts), rotated=rotated))
    if not requests:
        raise ValueError("no translations")
    return inventory, requests


def check(folders=None, *, fault_report=None):
    inventory, requests = prepare_requests()
    with TemporaryDirectory() as temp:
        work = Path(temp)
        (work/"requests.json").write_text(json.dumps(requests, ensure_ascii=False))
        compile_reader(work, HERE/"ContentProjection.swift")
        command = [work/"read", work/"requests.json", HERE/"section-keys.json"]
        selected = set()
        if folders:
            from check_reader_images import prepare
            command.append(prepare(work, folders, requests))
            from export_figures import batches
            groups = batches()
            selected = {identifier for batch in folders for identifier in groups[batch]}
        process = subprocess.run(command, stdout=subprocess.PIPE, text=True)
        process.check_returncode()
        verify_output(process.stdout, requests, inventory, selected)
        # Preserve the existing six-column input consumed by the review catalogue.
        lines = process.stdout.splitlines(keepends=True)
        if fault_report is not None:
            fault_report.write_text(''.join(line for line in lines if line.startswith('damaged ')))
        sys.stdout.writelines(line for line in lines if not line.startswith('damaged '))


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--images", nargs=2, action="append", metavar=("BATCH", "ROOT"), default=[])
    parser.add_argument("--fault-report", type=Path, help="Separate per-language damaged-field results")
    args = parser.parse_args()
    folders = {batch: Path(path) for batch, path in args.images}
    if len(folders) != len(args.images):
        parser.error("duplicate image batch")
    check(folders, fault_report=args.fault_report)

"""Check the two post-compatibility queue bundles before comparing their UI results."""
import argparse
from hashlib import sha256
import json
from pathlib import Path

from stage_missing_guide import HERE, OMIT, SUITE, queue


def verify_pair(intact, missing):
    normal, negative = queue.verify(intact), queue.verify(missing)
    expected = normal['files'].copy()
    figures = [p for p in expected if p.startswith("CuePhys/Resources/TutorialFigures/") and p.endswith(".heic")]
    if len(figures) != 704 or OMIT not in figures or SUITE not in expected:
        raise ValueError("Expected an intact 704-image control bundle")
    original = (intact / "source" / SUITE).read_bytes()
    if b"func testMissingGuide" in original:
        raise ValueError("Negative cases cannot run in the control bundle")
    combined = original + b"\n" + (HERE / "MissingGuideTests.swift").read_bytes()
    expected[SUITE] = dict(sha256=sha256(combined).hexdigest(), executable=False)
    omitted = expected.pop(OMIT)
    actual = negative["files"]
    differences = sorted(k for k in set(expected) | set(actual) if expected.get(k) != actual.get(k))
    if differences:
        raise ValueError(f"Unexpected differences in missing-guide bundle: {differences[:8]}")
    return dict(control=normal['snapshot_id'], missing=negative['snapshot_id'],
                omitted=OMIT, sha256=omitted['sha256'], extended=SUITE,
                unchanged=len(expected) - 1)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("control", type=Path)
    parser.add_argument("missing", type=Path)
    args = parser.parse_args()
    print(json.dumps(verify_pair(args.control, args.missing), indent=2))

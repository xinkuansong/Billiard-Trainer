"""D0: generate and validate complete, display-only sidecars against the frozen source inventory."""
import csv
import hashlib
import json
from pathlib import Path

from check_pilot_bundle import readable_translation

ROOT = Path(__file__).resolve().parents[3]
INDEX = Path(__file__).resolve().parent.parent / "plan-v1/content-queue.csv"
FIGURES = ROOT / "CuePhys/Resources/TutorialFigures"
with INDEX.open(encoding="utf-8-sig") as stream:
    next(stream)
    SOURCES = {r[2]: (ROOT / r[-2], r[-1]) for r in csv.reader(stream)}

PILOT = ("drill_c001", "drill_c010", "drill_c076", "plan_beginner")


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate key {key}")
        result[key] = value
    return result


# Only for the revision in content-queue.csv. Never derive a role from array position.
PLAIN = json.loads(Path(__file__).with_name("section-keys.json").read_bytes(), object_pairs_hook=unique)


def tutorial_groups(identifier, obj):
    """Resolve display group IDs to training tokens by exact image namespace."""
    tutorial = obj["tutorial"]
    groups = tutorial.get("formations", [tutorial])
    tokens = [item["token"] for item in obj["sets"].get("perFormation", [])]
    if tutorial.get("tutorialKind") == "ruleset" and not tokens:
        if "formations" in tutorial or any(s.get("image") or s.get("params") for s in tutorial["sections"]):
            raise ValueError(f"{identifier}: unexpected media in rules")
        return [("rules", tutorial)]
    if not tokens or len(groups) != len(tokens) or len(set(tokens)) != len(tokens):
        raise ValueError(f"{identifier}: invalid formation count or duplicate token")
    resolved = []
    for group in groups:
        images = [s["image"] for s in group["sections"] if s.get("image")]
        candidates = []
        for token in tokens:
            prefixes = [identifier + "_" + token]
            if len(tokens) == 1:
                prefixes.append(identifier)  # Legacy single-board figures can omit the token.
            for prefix in prefixes:
                expected = [prefix + "_initial"] + [
                    f"{prefix}_s{i:02d}" for i in range(1, len(images))
                ]
                if images == expected:
                    candidates.append(token)
        if len(candidates) != 1:
            raise ValueError(f"{identifier}/{group.get('id')}: missing or ambiguous image series")
        resolved.append((candidates[0], group))
    if [token for token, _ in resolved] != tokens:
        raise ValueError(f"{identifier}: formation order disagrees with training tokens")
    return resolved


def fingerprint(text):
    return hashlib.sha256(text.encode()).hexdigest()[:16]


def fields(identifier, raw, figures=FIGURES):
    if identifier not in SOURCES:
        raise ValueError(f"unsupported ID {identifier}")
    obj = json.loads(raw, object_pairs_hook=unique)
    if obj["id"] != identifier:
        raise ValueError(f"{identifier}: wrong ID {obj['id']}")
    if hashlib.sha256(raw).hexdigest() != SOURCES[identifier][1]:
        raise ValueError(f"{identifier}: source revision changed, review mapping")
    if figures is None:
        raise ValueError(f"{identifier}: missing figure directory")
    return _display_paths(identifier, obj, figures)


def _display_paths(identifier, obj, figures):
    """Pure projection used by the review diff too. Admission must go through fields()."""
    result = {}

    def add(prefix, source, *keys):
        for key in keys:
            value = source.get(key)
            if value is None or value == "":
                continue
            path = prefix + key
            if path in result or not isinstance(value, str) or not value.strip():
                raise ValueError(f"{identifier}: invalid or duplicate {path}")
            result[path] = value

    add("", obj, "nameZh", "description", "standardCriteria")
    if identifier.startswith("plan_"):
        for stage in obj["stages"]:
            add(stage["id"] + "/", stage, "title", "goal")
            for lesson in stage["lessons"]:
                add(lesson["id"] + "/", lesson, "title", "summary")
    else:
        for point in obj["coachingPoints"]:
            add("coaching/" + fingerprint(point) + "/", {"text": point}, "text")
        for token, formation in tutorial_groups(identifier, obj):
            base = "tutorial/" + token + "/"
            add(base, formation, "title")
            for section in formation["sections"]:
                image = section.get("image")
                if image and figures is not None and not (figures / (image + ".heic")).is_file():
                    raise ValueError(f"{identifier}/{token}: missing image {image}")
                section_id = image or PLAIN.get(section["title"])
                if not section_id:
                    raise ValueError(f"{identifier}/{token}: unmapped section {section['title']}")
                prefix = base + section_id + "/"
                add(prefix, section, "title", "content", "caption")
                for item in section.get("items", []):
                    add(prefix + "items/" + fingerprint(item["label"]) + "/", item, "label", "text")
    return result


def validate(identifier, language, payload):
    if language not in ("zh-Hant", "en"):
        raise ValueError("unsupported target")
    sidecar = json.loads(payload, object_pairs_hook=unique)
    source, sha = SOURCES[identifier]
    expected = fields(identifier, source.read_bytes())
    header = dict(schema=1, id=identifier, language=language, sourceSHA256=sha)
    if not isinstance(sidecar, dict) or set(sidecar) != set(header) | {"strings"}:
        raise ValueError(f"{identifier}: invalid header keys")
    for key, value in header.items():
        if sidecar[key] != value or type(sidecar[key]) is not type(value):
            raise ValueError(f"{identifier}: wrong {key}")
    table = sidecar["strings"]
    if not isinstance(table, dict):
        raise ValueError(f"{identifier}: expected strings table")
    if table.keys() != expected.keys():
        raise ValueError(f"{identifier}: unexpected or missing {sorted(table.keys() ^ expected.keys())}")
    for path, value in table.items():
        if not readable_translation(value):
            raise ValueError(f"{identifier}/{language}: empty or invalid {path}")
    return table


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("identifier", choices=sorted(SOURCES))
    parser.add_argument("language", choices=("zh-Hant", "en"))
    parser.add_argument("--check", type=Path)
    args = parser.parse_args()
    if args.check:
        print(len(validate(args.identifier, args.language, args.check.read_bytes())), "display fields checked")
    else:
        path, sha = SOURCES[args.identifier]
        print(json.dumps(dict(schema=1, id=args.identifier, language=args.language, sourceSHA256=sha,
                              strings=fields(args.identifier, path.read_bytes())), indent=2, ensure_ascii=False))

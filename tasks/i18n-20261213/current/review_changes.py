"""Compare validated translation packets at the same source revision. Never promote a draft."""
import argparse
from collections import defaultdict
from hashlib import sha256
import json
from pathlib import Path
import re

from content import ROOT, SOURCES, unique, validate
from crossrefs import references
from review_catalog import HERE, LANGS, collect, receipt, write_catalog
from source_changes import git, index


def archived(previous, current, originals):
    """Reuse identical packets by digest. Only changed packets need a physical old copy."""
    if previous.keys() != current.keys():
        raise ValueError("Mismatched Swift inventories")
    required = {}
    for pair, evidence in previous.items():
        if evidence[:-1] != current[pair][:-1]:
            raise ValueError(f"Changed projection structure for {pair}")
        if evidence != current[pair]:
            required[pair] = evidence[-1]
    old = {}
    for path in originals:
        raw = path.read_bytes()
        obj = json.loads(raw, object_pairs_hook=unique)
        pair = obj["id"], obj["language"]
        if sha256(raw).hexdigest() != required.pop(pair, None):
            raise ValueError(f"Unexpected, repeated or altered archive for {pair}")
        old[pair] = validate(*pair, raw)
    if required:
        raise ValueError(f"Missing prior drafts: {sorted(required)}")
    return old


def from_git(commit, current):
    if not re.fullmatch("[0-9a-f]{40}", commit) or git("cat-file", "-t", commit).strip() != b"commit":
        raise ValueError("Supply the full commit ID")
    folder = (HERE / "drafts").relative_to(ROOT)
    tree = git("ls-tree", "-rz", "--name-only", commit, "--", str(folder))
    old, hashes = {}, {}
    for name in tree.decode().split("\0"):
        if not name.endswith(".json"):
            continue
        file = Path(name).relative_to(folder)
        pair = file.stem, file.parent.name
        if pair not in current or len(file.parts) != 2 or pair in hashes:
            raise ValueError(f"Unmatched baseline packet {file}")
        raw = git("show", commit + ":" + name)
        hashes[pair] = sha256(raw).hexdigest()
        if hashes[pair] != current[pair][-1]:
            old[pair] = validate(*pair, raw)
    if not hashes:
        raise ValueError("No prior drafts in commit")
    return hashes, old


def dependencies():
    sources = {}
    for identifier, (path, expected) in SOURCES.items():
        raw = path.read_bytes()
        if sha256(raw).hexdigest() != expected:
            raise ValueError(f"Source changed while comparing {identifier}")
        sources[identifier] = index(identifier, raw)
    lessons, referring = defaultdict(set), defaultdict(set)
    for item, record in sources.items():
        for lesson, drills in record["links"].items():
            lessons[item, lesson].add(lesson)
            for drill in drills:
                lessons[drill, ""].add(lesson)
        for stage in record["obj"].get("stages", []):
            for lesson in stage["lessons"]:
                lessons[item, stage["id"]].add(lesson["id"])
                for phase in lesson["phases"]:
                    for drill in phase["drills"]:
                        forms = drill.get("dose", {}).get("formations", [])
                        for token in {form["token"] for form in forms} or {"*"}:
                            lessons[drill["drillId"], token].add(lesson["id"])
    objects = {key: entry["obj"] for key, entry in sources.items()}
    texts = {key: entry["text"] for key, entry in sources.items()}
    for owner, field, target, _ in references(objects, texts):
        referring[target].add((owner, field))
    return lessons, referring


def affected(item, path, graph):
    lessons, referring = graph
    def pages(key, field):
        if field.startswith("tutorial/"):
            token = field.split("/")[1]
            return lessons.get((key, token), set()) | lessons.get((key, "*"), set())
        token = field.split("/", 1)[0] if "/" in field and key.startswith("plan_") else ""
        return lessons.get((key, token), set())

    refs = referring.get(item, set()) if path == "nameZh" else set()
    result = set(pages(item, path))
    for owner, field in refs:
        result.update(pages(owner, field))
    return sorted(result), sorted(owner + "/" + field for owner, field in refs)


def compare(catalog, current, hashes, old, graph):
    packets, edits = [], []
    for doc in catalog:
        item = doc["id"]
        images = {r["key"].rsplit("/", 1)[0]: r["image"] for r in doc["fields"] if r["image"]}
        for column, lang in enumerate(LANGS, start=1):
            pair = item, lang
            before, after = hashes.get(pair), current[pair][-1]
            state = "unavailable" if not before else "identical"
            paths = []
            if before and before != after:
                previous = old[pair]
                for row in doc["fields"]:
                    key, text = row["key"], row["values"][column]
                    if previous[key] == text:
                        continue
                    paths.append(key)
                    lessons, refs = affected(item, key, graph)
                    section = "/".join(key.split("/")[:3])
                    edits.append(dict(id=item, name=doc["name"], pack=doc["pack"], language=lang,
                                      path=key, source=row["values"][0], previous=previous[key], current=text,
                                      image=images.get(section), lessons=lessons, references=refs,
                                      landscape=row["wide"][column] if row["wide"] else None))
                state = "edited" if paths else "serialization"
            packets.append(dict(id=item, language=lang, pack=doc["pack"], state=state,
                                sourceSHA256=SOURCES[item][1], before=before, after=after, fields=paths))
    return dict(packets=packets, edits=edits)


def generate(args):
    current = receipt(args.swift_log)
    records, catalog, rotated = collect(current, args.out)
    graph = dependencies()
    reports = []
    if args.previous:
        previous = receipt(args.previous)
        old = archived(previous, current, args.original)
        hashes = {pair: evidence[-1] for pair, evidence in previous.items()}
        reports.append(dict(baseline=args.previous.as_posix(), **compare(catalog, current, hashes, old, graph)))
    if args.git_base:
        hashes, old = from_git(args.git_base, current)
        reports.append(dict(baseline=args.git_base, **compare(catalog, current, hashes, old, graph)))
    template = (HERE / "review_changes.html").read_text()
    data = json.dumps(reports, ensure_ascii=False, separators=(",", ":"))
    write_catalog(args.out, records, catalog, rotated)
    (args.out / "changes.json").write_text(data + "\n")
    (args.out / "changes.html").write_text(template.replace("__REPORTS__", data.replace("<", "\\u003c")))
    for report in reports:
        print(report["baseline"], len(report["edits"]), "revised fields,",
              sum(p["state"] == "unavailable" for p in report["packets"]), "packets without prior draft")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("swift_log", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--previous", type=Path)
    parser.add_argument("--original", type=Path, action="append", default=[])
    parser.add_argument("--git-base")
    args = parser.parse_args()
    if not (args.previous or args.git_base) or (args.original and not args.previous):
        parser.error("Choose --previous with its changed --original files, or --git-base, or both")
    generate(args)

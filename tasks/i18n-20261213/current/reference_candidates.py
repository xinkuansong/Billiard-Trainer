"""Generate only cross-lesson search terms needed by the chosen offline draft set."""
from collections import defaultdict
from hashlib import sha256
import json

from content import PILOT, SOURCES, unique, validate
from crossrefs import DRAFTS, TARGETS, audit, contains
from export_figures import NEXT_DRILLS


def applicable(row, enabled, digest, field, target_revision):
    """Fail closed when a source leaves the selection, a name changes or a target is enrolled."""
    return (row["origin"] in enabled and row["target"] not in enabled
            and digest == row["packetSHA256"] and target_revision == row["targetSHA256"]
            and contains(field, row["term"]))


def project(enabled):
    report = audit(required=tuple(f"C{i:02}" for i in range(49)))
    if report["blocked"] or report["deferred"]:
        raise ValueError("resolve candidate references first")
    names = defaultdict(set)
    packets = {}
    for identifier, (source, revision) in SOURCES.items():
        if identifier.startswith("drill_"):
            raw = json.loads(source.read_bytes(), object_pairs_hook=unique)
            names[identifier].update((raw["nameZh"], raw.get("nameEn", "")))
        if identifier in enabled:
            for lang in TARGETS:
                data = (DRAFTS / lang / (identifier + ".json")).read_bytes()
                fields = validate(identifier, lang, data)
                packets[identifier, lang] = (sha256(data).hexdigest(), fields)
                if identifier in names:
                    names[identifier].add(fields["nameZh"])
    def hits(term):
        return sorted(i for i, labels in names.items() if any(term.lower() in name.lower() for name in labels))
    rows = []
    links = [r for r in report["links"] if r["identifier"] in enabled]
    for link in links:
        origin, target, lang = link["identifier"], link["target"], link["locale"]
        term, field = link["expected"], link["field"]
        if target in hits(term):
            continue
        digest, fields = packets[origin, lang]
        row = dict(origin=origin, locale=lang, field=field, target=target, term=term,
                   packetSHA256=digest, targetSHA256=SOURCES[target][1])
        if not applicable(row, enabled, digest, fields[field], SOURCES[target][1]):
            raise ValueError(f"unverified reference {origin}/{field}/{term}")
        rows.append(row)
        names[target].add(term)
    if not all(r["target"] in hits(r["expected"]) for r in links):
        raise ValueError("a referenced target is still unreachable")
    return dict(activeLinks=len(links), searchOnly=rows)


if __name__ == "__main__":
    print(json.dumps(project(set(PILOT) | set(NEXT_DRILLS)), ensure_ascii=False, indent=2))

"""Freeze reviewed display equivalents, independent of the live drill catalog.

Run without arguments to check coverage. --append adds new source phrases only.
Old entries remain available after a rename. Changes to existing translations
must be reviewed explicitly. No user data is read.
"""
from pathlib import Path
import hashlib
import json
import sys

res = Path(__file__).resolve().parents[3] / "CuePhys/Resources"
pilot = res / "LanguagePilot"
out = pilot / "CueRecordText.json"
languages = ("zh-Hant", "en")


def checked(file, digest, packets=None):
    data = packets[file.name] if packets is not None else file.read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Unexpected source or translation revision {file}")
    return json.loads(data)


def layouts(ident):
    # Mirror DrillTryoutBoardStore. Neither the localized title nor a suffix
    # such as "A", "2" or "4" determines the order. Validate against the app in XCTest.
    boards = []
    for path in sorted((res / "DrillBoards").glob(ident + "*.json")):
        if not path.name.startswith((ident + "__", ident + "-")):
            continue
        sequence = json.loads(path.read_bytes())
        steps = sequence["steps"]
        if not steps or not (steps[0].get("before") or sequence["initial"])["onTable"]:
            continue
        token = path.name.split("__", 1)[1].split("-", 1)[0] if path.name.startswith(ident + "__") else ""
        boards.append((token, sequence["name"]))
    if len(boards) > 1:
        for n, (token, name) in enumerate(boards, 1):
            if not token or not name:
                raise ValueError(f"Missing layout identity for {ident}")
            yield ident + "/layout/" + token, {name: {"zh-Hant": f"球形 {n}", "en": f"Layout {n}"}}


def glossary(catalog=None):
    index = json.loads(catalog["CueContentIndex.json"] if catalog is not None
                       else (pilot / "CueContentIndex.json").read_bytes())
    entries = {}
    for ident, entry in index.items():
        plan = "drills" in entry
        folder = res / "Plans" if plan else res / "Drills" / entry["category"]
        source = checked(folder / f"{ident}.json", entry["source"])
        prefix = "CuePlan" if plan else "CueDrill"
        if ident != "plan_beginner":
            prefix += "-" + ident
        packets = {}
        for code in languages:
            packet = checked(pilot / f"{prefix}-{code}.json", entry["languages"][code]["sha256"], catalog)
            assert packet["id"] == source["id"] == ident and packet["language"] == code
            assert packet["sourceSHA256"] == entry["source"]
            packets[code] = packet["strings"]

        def add(key, path, original):
            if not original:
                return
            translated = {code: packets[code][path] for code in languages}
            assert all(translated.values()) and key not in entries, key
            entries[key] = {original: translated}

        add(ident, "nameZh", source["nameZh"])
        if not plan:
            add(ident + "/criteria", "standardCriteria", source["standardCriteria"])
            for key, pair in layouts(ident):
                if key in entries:
                    raise ValueError(f"Duplicate layout token {key}")
                entries[key] = pair
            continue
        for stage in source["stages"]:
            for item in [stage, *stage["lessons"]]:
                add(item["id"], item["id"] + "/title", item["title"])
    return entries


def merged(expected, append=False):
    saved = json.loads(out.read_bytes()) if out.exists() else {}
    for key, names in saved.items():
        if not names or any(not phrase or set(pair) != set(languages)
                            or not all(isinstance(s, str) and s.strip() for s in pair.values())
                            for phrase, pair in names.items()):
            raise ValueError(f"Invalid recorded translation {key}")
    for key, names in expected.items():
        for original, translations in names.items():
            existing = saved.get(key, {}).get(original)
            if existing is None and append:
                saved.setdefault(key, {})[original] = translations
            elif existing != translations:
                raise ValueError(f"Review required for {key}, {original}")
    return saved


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--append"]):
        raise SystemExit("usage: record_glossary.py [--append]")
    expected = glossary()
    saved = merged(expected, append="--append" in sys.argv)
    if "--append" in sys.argv:
        out.write_text(json.dumps(saved, ensure_ascii=False, sort_keys=True, indent=2) + "\n")
    print(len(expected), "current fields,", sum(map(len, saved.values())), "reviewed entries")

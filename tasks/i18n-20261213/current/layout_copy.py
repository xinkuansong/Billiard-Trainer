"""Offline review of layout captions, typed placeholders and ownership of legacy strings."""
import csv
from collections import Counter
import json
from pathlib import Path
import re
from string import Formatter

from content import ROOT, unique

DRAFT = Path(__file__).parent / "g3"
CODE = ROOT / "CuePhys"
PARAMS = dict(mode="3D", name="我的 {mode} · ⛳️ 2D", groups="Camera, Planning", index="3", digit="7")


def validate(row, expected):
    key = row["key"]
    if not re.fullmatch("layout[A-Z][a-zA-Z]+", key):
        raise ValueError(f"bad key {key}")
    for lang in ("zh-Hans", "zh-Hant", "en"):
        copy = row[lang]
        if not copy or not copy.strip() or copy != copy.strip():
            raise ValueError(f"blank {key} {lang}")
        if lang == "en" and re.search("[一-鿿]", copy):
            raise ValueError(f"unexpected Chinese text {key}")
        tokens = [token for _, token, _, _ in Formatter().parse(copy) if token is not None]
        if tokens != expected or copy.count("{") != len(expected) or copy.count("}") != len(expected):
            raise ValueError(f"wrong tokens {key} {lang}")
        for name in expected:
            if "{" + name + "}" not in copy or copy.format(**PARAMS).count(PARAMS[name]) != 1:
                raise ValueError(f"lost parameter {key} {lang}")


def compact(expression):
    return re.sub(r'"(?:\\.|[^"\\])*"|\s+', lambda m: m[0] if m[0][0] == '"' else "", expression)


def check_calls(keys):
    """Match callers, including repeated expressions, independently of line numbers."""
    with (DRAFT/"calls.tsv").open(newline="") as stream:
        calls = list(csv.DictReader(stream, delimiter="\t"))
    names = {key for row in calls for key in row["keys"].split()}
    if names - keys:
        raise ValueError(f"missing control names {names - keys}")
    counts = Counter((r["path"], r["call"]) for r in calls)
    actual = Counter()
    sources = {}
    for path in CODE.rglob("*.swift"):
        source = path.read_text()
        if "freeControlItem" not in source and "controlLayout.open" not in source:
            continue
        relative = path.relative_to(CODE).as_posix()
        sources[relative] = source = compact(source)
        for marker in (".freeControlItem(", 'id:"controlLayout.open"'):
            if marker in source:
                actual[relative, marker] = source.count(marker)
    for (path, call), count in counts.items():
        marker = ".freeControlItem(" if call.startswith(".freeControlItem(") else 'id:"controlLayout.open"'
        if sources.get(path, "").count(compact(call)) != count:
            raise ValueError(f"changed control in {path}: {call}")
        actual[path, marker] -= count
    if any(actual.values()):
        raise ValueError(f"unmatched layout calls {actual}")
    return names


def check():
    tables = json.loads((CODE/"Core/Localization/CueLanguagePilot.json").read_bytes(), object_pairs_hook=unique)
    keys = set()
    language = (CODE/"Core/Localization/CueLanguage.swift").read_text()
    sources = {
        "editor": ["Core/Components/ControlLayoutHost.swift"],
        "errors": ["Data/Models/ControlLayout.swift", "Data/Services/ControlLayoutStore.swift",
                   "Core/Components/ControlLayoutPlacement.swift"],
    }
    sources["entry"] = ["Features/PositionPlay/Views/FreePlayView.swift",
                        "Features/PositionPlay/Views/DailyHUDPanel.swift"]
    sources["entry"].extend(["Core/Components/BTTeachingTablePage.swift", "Core/Components/ControlLayoutHost.swift"])
    sources["errors"].append("Core/Components/ControlLayoutHost.swift")
    sources["control-names"] = []
    controls = set()
    for group, paths in sources.items():
        source = "\n".join((CODE/path).read_text() for path in paths)
        with (DRAFT/(group+".tsv")).open(newline="") as stream:
            for row in csv.DictReader(stream, delimiter="\t"):
                key = row["key"]
                if key in keys:
                    raise ValueError("overlapping key " + key)
                keys.add(key)
                raw = row["zh-Hans"]
                params = re.findall(r"{([^}]+)}", raw)
                validate(row, params)
                for locale in ("en", "zh-Hant"):
                    if tables[locale].get(key) != row[locale]:
                        raise ValueError(f"wrong translation {locale} {key}")
                if f'case .{key}: return "{raw}"' not in language:
                    raise ValueError(f"wrong Simplified Chinese source {key}")
                if group == "control-names":
                    controls.add(key)
                elif not re.search(r"\." + key + r"\b", source):
                    raise ValueError("missing consumer " + key)
    unused = controls - check_calls(keys)
    if unused:
        raise ValueError(f"unused control names {unused}")
    return sorted(keys)


if __name__ == "__main__":
    print(json.dumps(check(), indent=2))

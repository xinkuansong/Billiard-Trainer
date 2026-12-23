"""Exercise the real static Swift readers with cold, warm and damaged local bundles."""
from collections import Counter
import hashlib
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from check_projection import HERE, ROOT, compile_reader, prepare_requests
from content import PILOT, SOURCES

RESOURCES = ROOT / "CuePhys/Resources"
PACKETS = RESOURCES / "LanguagePilot"
PHASES = ("first", "revisit")
SCENARIOS = ("healthy", "no-english", "wrong-packets", "old-source", "missing-image", "bad-index", "restored")
OFFLINE = ["/usr/bin/sandbox-exec", "-p", "(version 1)(allow default)(deny network*)"]


def packet_name(identifier, language):
    if identifier == "plan_beginner":
        return f"CuePlan-{language}.json"
    prefix = "CuePlan" if identifier.startswith("plan_") else "CueDrill"
    return f"{prefix}-{identifier}-{language}.json"


def expected(scenario, identifier, lang):
    if scenario not in SCENARIOS:
        raise ValueError(scenario)
    if scenario == "bad-index" and identifier not in PILOT:
        # Official plan tiles use the empty translated title as the fallback signal.
        return "unregistered" if identifier.startswith("plan_") else "fallback"
    failed = ((scenario == "no-english" and lang == "en")
              or (scenario == "wrong-packets" and lang == "zh-Hant" and identifier in ("plan_accuracy", "drill_c069"))
              or (scenario == "old-source" and identifier in ("plan_fullskill", "drill_c022"))
              or (scenario == "missing-image" and identifier == "drill_c023"))
    return "fallback" if failed else "translated"


def verify(scenario, requests, lines):
    seen = set()
    wanted = {(phase, row['id'], row['lang']): row for phase in PHASES for row in requests}
    if len(wanted) != len(PHASES) * len(requests) or not wanted:
        raise ValueError("duplicate or empty request list")
    totals = Counter()
    for line in lines:
        phase, identifier, lang, status, count, digest = line.split()
        key = phase, identifier, lang
        row = wanted.get(key)
        if not row or key in seen or count != str(row['count']) or digest != row['packetDigest']:
            raise ValueError(f"{scenario} invalid result: {line}")
        if status != expected(scenario, identifier, lang):
            raise ValueError(f"{scenario} wrong result: {line}")
        totals[phase, status] += 1
        seen.add(key)
    if seen != wanted.keys():
        raise ValueError(f"{scenario} missing results: {sorted(wanted.keys() - seen)[:3]}")
    return totals


def verify_diagnostics(scenario, requests, lines):
    """Check stable error fields, independent of Foundation's localized prose and timestamps."""
    probes = Counter()
    failures = set()
    if scenario == "bad-index":
        failures.add(("CueContentIndex", 'field("content index revision")'))
    for row in requests:
        key, lang = row["id"], row["lang"]
        state = expected(scenario, key, lang)
        if key.startswith("drill_") and state == "translated":
            probes["CueDrillText " + key, 'field("input revision")'] += 1
        if state != "fallback" or scenario == "bad-index":
            continue
        if key.startswith("drill_"):
            subject = "CueDrillText " + packet_name(key, lang)
        elif key == "plan_beginner":
            subject = "CuePlanText Plans/plan_beginner.json + " + packet_name(key, lang)
        else:
            subject = f"CuePlanText {key} {lang}"
        reason = {
            "wrong-packets": 'field("language")' if key.startswith("drill_") else 'field("packet revision")',
            "old-source": 'field("source revision")',
            "missing-image": "TutorialFigures/drill_c023_manual01_s01.heic",
            "no-english": "NSCocoaErrorDomain Code=260 ",
        }[scenario]
        failures.add((subject, reason))
    observed = set()
    for line in lines:
        subject, _, reason = line.partition(" fallback: ")
        subject = subject.rsplit("] ", 1)[-1]
        if probes[subject, reason] > 0:
            probes[subject, reason] -= 1
        else:
            # A cache miss may log the same failed read more than once.
            match = next((item for item in failures if item[0] == subject and item[1] in reason), None)
            if not match or (scenario == "missing-image" and "NSCocoaErrorDomain Code=260 " not in reason):
                raise ValueError(f"{scenario} unexpected diagnostic: {line}")
            observed.add(match)
    if +probes or failures != observed:
        raise ValueError(f"{scenario} missing diagnostics: {+probes}, {failures - observed}")


def prepare_bundle(work, requests):
    pairs = {(row["id"], row["lang"]) for row in requests}
    if pairs != {(identifier, lang) for identifier in SOURCES for lang in ("en", "zh-Hant")} or len(pairs) != len(requests):
        raise ValueError("missing or duplicate lesson/language")
    for row in requests:
        name = packet_name(row['id'], row['lang'])
        packet = (PACKETS / name).read_bytes()
        if hashlib.sha256(packet).hexdigest() != row["packetDigest"]:
            raise ValueError("packet differs from review: " + name)
        (work / name).write_bytes(packet)
    for source, digest in SOURCES.values():
        dest = work / source.relative_to(RESOURCES)
        dest.parent.mkdir(exist_ok=True, parents=True)
        data = source.read_bytes()
        if hashlib.sha256(data).hexdigest() != digest:
            raise ValueError("source changed: " + str(source))
        dest.write_bytes(data)
    for name in ("CueContentIndex.json", "CueTutorialFigures.json"):
        (work / name).write_bytes((PACKETS / name).read_bytes())
    # Never duplicate the image library. Only a disposable link is removed below.
    figures = work / "TutorialFigures"
    figures.mkdir()
    for file in (RESOURCES / "TutorialFigures").glob("*.heic"):
        (figures / file.name).symlink_to(file)


def faults(scenario):
    if scenario == "no-english":
        return {packet_name(key, "en"): None for key in SOURCES}
    if scenario == "wrong-packets":
        return {packet_name(key, "zh-Hant"): (PACKETS / packet_name(key, "en")).read_bytes()
                for key in ("plan_accuracy", "drill_c069")}
    if scenario == "old-source":
        return {SOURCES[key][0].relative_to(RESOURCES): SOURCES[key][0].read_bytes() + b"\n"
                for key in ("plan_fullskill", "drill_c022")}
    if scenario == "bad-index":
        return {"CueContentIndex.json": b"{}"}
    if scenario == "missing-image":
        return {"TutorialFigures/drill_c023_manual01_s01.heic": None}
    return {}


def check(out):
    _, requests = prepare_requests()
    with TemporaryDirectory() as temp:
        work = Path(temp)
        compile_reader(work, HERE / "ContentProjection.swift")
        prepare_bundle(work, requests)
        for scenario in SCENARIOS:
            # Reverse the language that warms the cache on the clean restart.
            ordered = requests[::-1] if scenario == "restored" else requests
            (work / "requests.json").write_text(json.dumps(ordered))
            changes = faults(scenario)
            backups = {}
            for name, data in changes.items():
                file = work / name
                if not file.is_file() or not file.parent.resolve().is_relative_to(work.resolve()):
                    raise ValueError(str(name))
                backup = file.with_suffix(".saved")
                file.rename(backup)
                backups[file] = backup
                if data is not None:
                    file.write_bytes(data)
            try:
                with (out / (scenario + ".log")).open("w") as log:
                    run = subprocess.run([*OFFLINE, work / "read", work / "requests.json", HERE / "section-keys.json", "--bundle"],
                                         cwd=work, stdout=subprocess.PIPE, stderr=log, text=True, check=True)
                (out / (scenario + ".txt")).write_text(run.stdout)
                totals = verify(scenario, ordered, run.stdout.splitlines())
                verify_diagnostics(scenario, ordered, (out / (scenario + ".log")).read_text().splitlines())
                print(scenario, " ".join(f"{a}/{b}={n}" for (a, b), n in sorted(totals.items())), flush=True)
            finally:
                for file, backup in backups.items():
                    backup.replace(file)


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=False)
    check(args.out)

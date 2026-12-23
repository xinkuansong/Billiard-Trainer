"""Bind a single build-for-testing to its installed product, requested cases and XCTest results."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
import json
import shlex


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read(path):
    return json.loads(path.read_bytes())


def verify_cases(details, summary, requested):
    cases = []

    def visit(node, target=None):
        kind = node["nodeType"]
        if kind in ("Unit test bundle", "UI test bundle"):
            target = node["name"]
        if kind == "Test Case":
            require(target, "Test without a target")
            cases.append((target + "/" + node["nodeIdentifier"].removesuffix("()"), node["result"]))
        for child in node.get("children", []):
            visit(child, target)

    for node in details["testNodes"]:
        visit(node)
    require(requested and len(requested) == len(set(requested)), "Empty or duplicate test selection")
    require(Counter(key for key, _ in cases) == Counter(requested), "Wrong, missing or repeated test method")
    require(len(cases) == summary["totalTestCount"], "Incorrect test count")
    for result, key in (("Passed", "passedTests"), ("Failed", "failedTests"), ("Skipped", "skippedTests")):
        require(sum(status == result for _, status in cases) == summary[key], "Inconsistent " + key)
    return dict(cases)


def verify_commands(commands, device, requested, job_id):
    previous = 0
    for tag in ("build", "install", "launch", "tests"):
        step = commands[tag]
        require(previous <= step["started_at"] < step["finished_at"], "Wrong command order at " + tag)
        previous = step["finished_at"]
        require(step["exit_code"] == 0, "Command failed at " + tag)
    dirs = []
    for tag, action, destination in (
        ("build", "build-for-testing", "generic/platform=iOS Simulator"),
        ("tests", "test-without-building", "platform=iOS Simulator,id=" + device)
    ):
        command = commands[tag]["command"]
        require(command[:4] == ["make", "-f", "scripts/Makefile", "test"], "Unexpected test driver")

        def setting(key):
            found = [arg.split("=", 1)[1] for arg in command if arg.startswith(key + "=")]
            require(len(found) == 1, "Ambiguous " + key)
            return found[0]

        require(setting("TEST_ACTION") == action, "Invalid build or test action")
        require(setting("TEST_DESTINATION") == destination, "Different destination")
        require(shlex.split(setting("TEST_SELECTOR")) == ["-only-testing:" + s for s in requested],
                "Test command and selected cases disagree")
        dirs.append(Path(setting("BUILD_DIR")))
    require(dirs[0] == dirs[1] and dirs[0].parts[-2:] == (job_id, "build"), "Build roots differ")
    app = dirs[0] / "DerivedData/Build/Products/Debug-iphonesimulator/CuePhys.app"
    require(commands["install"]["command"] == ["xcrun", "simctl", "install", device, str(app)],
            "Different installed product")
    require(commands["launch"]["command"][:5] == ["xcrun", "simctl", "launch", device, "com.youbilliards.cuephys"],
            "Different launch target")


def verify_fingerprints(samples, commands, snapshot):
    require(len(samples) == 4 and samples[0]["snapshot"] == snapshot and samples[3]["state"] == "succeeded",
            "No complete product observation")
    first, last = samples[1:3]
    require(commands["build"]["finished_at"] <= first["start"] <= first["finish"] <= commands["install"]["started_at"],
            "First fingerprint does not precede install")
    require(last["finish"] >= last["start"] >= commands["tests"]["finished_at"], "Premature final fingerprint")
    for field in ("sha256", "count", "executables"):
        require(first[field] == last[field], "Product changed during test: " + field)
    require(first["count"] > 0 and len(first["executables"]) == 2 and
            {e["name"] for e in first["executables"]} == {"CuePhys.app", "CuePhysLiveActivityExtension.appex"},
            "Missing app or extension")
    return {k: first[k] for k in ("sha256", "count", "executables")}


def verify(remote, expected, requested, observations, package):
    evidence = remote / "evidence"
    manifest = read(evidence / "snapshot-manifest.json")
    receipt = read(remote / "fetch-verification.json")
    job = read(remote / "job.json")
    device_result = read(evidence / "device-result.json")
    summary = read(evidence / "test-summary.json")
    details = read(evidence / "test-details.json")
    snapshot = expected["snapshot_id"]
    require(manifest == expected and receipt["verified"] and receipt["evidence_available"], "Snapshot not verified")
    require(job["spec"]["tests"] == requested, "Wrong selection in job")
    for report in [receipt, device_result, read(evidence / "result.json")]:
        require(report["snapshot_id"] == snapshot == job["spec"]["snapshot_id"] and
                report["job_id"] == job["job_id"], "Unrelated job or snapshot")
    hashes = read(evidence / "evidence-sha256.json")
    commands = {tag: read(evidence / (tag + ".command.json")) for tag in ("build", "install", "launch", "tests")}
    for name in [key + ".command.json" for key in commands] + [
        "test-summary.json", "test-details.json", "device-result.json", "snapshot-manifest.json", "tests.log"
    ]:
        require(sha256((evidence / name).read_bytes()).hexdigest() == hashes[name], "Evidence mismatch: " + name)
    devices = summary["devicesAndConfigurations"]
    require(len(devices) == 1 and details["devices"] == [devices[0]["device"]], "Multiple test environments")
    device = devices[0]["device"]
    require(device["deviceId"] == device_result["udid"], "Wrong simulator")
    cases = verify_cases(details, summary, requested)
    require(summary["result"] == "Passed" and all(r == "Passed" for r in cases.values()), "Not all tests passed")
    verify_commands(commands, device["deviceId"], requested, job["job_id"])
    product = verify_fingerprints(observations, commands, snapshot)
    verify_resources(package, manifest["files"])
    return dict(snapshot=snapshot, job=job["job_id"], device=device, product=product, cases=cases)


# Frozen pre-restriction catalogs remain reproducible. Never accept a previous
# key count for a new packet just because its bundle and extension match.
PRE_RESTRICTION_CATALOGS = frozenset({
    "ffdf9f2476ce695f89dd4968ed8ad6a9830e45dc4cdaab1769a151e8d06704a0",
    "444f56704e329a665a00b758967327236c5de89f5413dd1ac32b158dd4d5d796",
})


PRE_FILM_CATALOGS = frozenset({
    "a08120a74a8a89bd86e4265e56d98bb2e66929e44649af1fdae85fa94e32577d",
    "ea6e1c1ddb06d7b2ab85c3d2a57cd5d40598a062629e1e745d4ff736e6561c1f",
    "e4797476ec3a793dfb436dfcd04f0de7c425f2882583e1f8bbdedb5c7f8c554a",
})


def verify_resources(package, files):
    pilot = "CuePhys/Resources/LanguagePilot/"
    content = {path[len(pilot):]: entry["sha256"] for path, entry in files.items()
               if path.startswith(pilot) and path.endswith(".json")}
    # Old bundles are verifiable only against their original source inventory.
    records = "CuePhys/Data/Services/CueRecordText.swift" in files
    require(("CueRecordText.json" in content) == records, "Record table and reader must ship together")
    require(len(content) == 174 + int(records) and package["files"] == content, "Unexpected catalog files or hashes")
    plans = {}
    for path, entry in files.items():
        if path.startswith("CuePhys/Resources/Plans/plan_") and path.endswith(".json"):
            plan = Path(path).stem
            prefix = "CuePlan-" if plan == "plan_beginner" else f"CuePlan-{plan}-"
            for lang in ("en", "zh-Hant"):
                plans[prefix + lang + ".json"] = entry["sha256"]
    require(plans.keys() <= content.keys(), "Missing plan translations")
    require(len(plans) == 24 and package["planSourceSHA256"] == plans, "Wrong plan source")
    ui = files["CuePhys/Core/Localization/CueLanguagePilot.json"]["sha256"]
    key_count = 4237
    if ui in PRE_RESTRICTION_CATALOGS:
        key_count = 4171
    elif ui in PRE_FILM_CATALOGS:
        key_count = 4175
    require(package["figures"] == 704 and package["pilot"] == {"initial": 92, "scene": 0, "withFooter": 612} and
            package["ui"] == {"keysPerLanguage": key_count, "appAndExtensionSHA256": ui} and
            set(package["photoPurposes"]) == {"zh-Hans", "zh-Hant", "en"}, "Wrong language product")

"""Offline source inventory and archived result checks. Run from the repo root."""
from pathlib import Path
import re


def require(value, label):
    if not value:
        raise SystemExit("Mismatch or missing evidence: " + label)
    print("OK", label)


data = Path("CuePhys/Data")
models = Path("backend/src/models")
store = (data / "Services/CustomFormationStore.swift").read_text()
remote = store.split("struct FormationRemoteRecord: Codable {")[1].split("func validate")[0]
fields = set(re.findall(r"^    let (\w+):", remote, re.M))
js = (models / "CustomFormation.js").read_text().split("schema.index")[0]
schema = set(re.findall(r"^  (\w+):", js, re.M))
service = Path("backend/src/services/customFormation.js").read_text()
response = service.split("function recordOf(")[1].split("}")[0]
require(fields == schema - {"userId"} == set(re.findall(r"(\w+): row\.", response))
        and len(fields) == 6, "formation top-level names " + str(sorted(fields)))
for model in ("AngleTest", "TrainingSession", "CustomFormation"):
    require("index({ userId: 1, clientId: 1 }, { unique: true })" in
            (models / (model + ".js")).read_text(), model + " compound unique declaration")
plan = (data / "Models/QiuJiSchemaV3.swift").read_text()
steps = re.findall(r"\.lightweight\(fromVersion: QiuJiSchemaV(\d+)\.self, toVersion: QiuJiSchemaV(\d+)\.self\)", plan)
require(steps == [(str(i), str(i + 1)) for i in range(1, 7)], "V1..V7 lightweight declarations")
http = Path("output/account-data-reliability-20261204/b3-http-pagination.log").read_text()
for route in ("training-sessions", "angle-tests"):
    require("PASS /" + route + ": 1201 tied timestamps / 7 pages / ownership / scope / stable upper bound / incremental / invalid cursor" in http, route + " archived HTTP")
for run, count in [("fc3e0a50c7c242838f0d1011a7ed98ec", 142),
                   ("2ba66914904c4407bc5ccb7c293ee17c", 146),
                   ("fa9228abdb7d410d87e7c9b21f88af28", 146)]:
    log = (Path("output/local-test-runs") / run / "evidence/test-results.log").read_text()
    methods = (["testTimeoutKeepsDurableLocalRecordAndRetryIntent",
                "test_rejectedUploadRemainsRetryable_andDisabledQueueDoesNotUpload"]
               if count == 142 else
               ["testReopenedStoreKeepsRelationshipsMarkersAndIndependentTotals",
                "V78DiskPagedRestoreTests test601AngleRowsPreserveValuesMetadataLocalWinsAndZeroWriteReplay",
                "V78DiskPagedRestoreTests test601SameTimestampRowsBackpressureExactFieldsDraftIsolationAndZeroWriteReplay",
                "V78DiskPagedRestoreTests testLaterPageFailureRetainsCommittedRowsDoesNotAnchorAndReplaysWithoutDuplicates"])
    require(f"Executed {count} tests, with 0 failures" in log and
            all(name + "]' passed" in log for name in methods), run + " archived tests")

"""Read only test reports and compare archived file hashes against this checkout."""
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[4]
artifacts = root / "output/custom-formation-sync-20261019"
assert "PASS real REST: ownership, concurrent revision, immutable receipt, deletion, stable pagination, account cleanup" in (artifacts / "backend-integration-final.log").read_text()
print("PASS historical formation integration")
summary = (artifacts / "two-device.log").read_text()
for phase in ("A-create", "B-restore-edit", "A-offline-conflict", "B-delete", "A-observe-delete"):
    assert "PASS " + phase in summary
    log = (artifacts / (phase + ".log")).read_text()
    assert "CustomFormationSyncIntegrationTests testTwoDeviceSyncPhase]' passed (" in log
    print("PASS historical", phase)
for old, digest in json.loads((artifacts / "source-hashes.json").read_text()).items():
    path = old.replace("QiuJi/", "CuePhys/")
    same = hashlib.sha256((root / path).read_bytes()).hexdigest() == digest
    print("MATCH" if same else "CHANGED", path)

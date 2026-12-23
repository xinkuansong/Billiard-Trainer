"""Keep purchase dates strict on a StoreKitTest host that honors .purchaseDate."""
from pathlib import Path
import re
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parents[2]
work, evidence = [Path(p).resolve() for p in sys.argv[1:]]
app = work / "App"
app.mkdir(parents=True)
for name in ("project.yml", "LifetimeAgeTests.swift", "Host.swift"):
    shutil.copyfile(Path(__file__).with_name(name), (app if name == "Host.swift" else work) / name)
for name in ("Data/Services/SubscriptionManager.swift", "Data/Services/StoreKitService.swift",
             "Core/Localization/CueLanguage.swift", "Core/Localization/CueLanguagePilot.json",
             "Resources/Products.storekit"):
    shutil.copy(root / "CuePhys" / name, app)
subprocess.run(["xcodegen", "generate"], cwd=work, check=True)
log = evidence / "age.log"
with log.open("w") as f:
    subprocess.run(["xcodebuild", "test", "-scheme", "AgeHost", "-destination", "platform=macOS,arch=arm64",
                    "-parallel-testing-enabled", "NO", "-derivedDataPath", str(work / "dd"),
                    "-resultBundlePath", str(evidence / "age.xcresult")],
                   cwd=work, stdout=f, stderr=subprocess.STDOUT, check=True)
passed = re.findall(r"Test Case '-\[AgeTests.LifetimeAgeTests (\w+)\]' passed", log.read_text())
expected = ["testPurchaseErrorReconciliation", "testPurchaseErrorPrivacy",
            "testFirstPurchaseAutoDeliveryThenRefund", "testStaleHintThenNormalPurchaseAndReopen",
            "testRestoreProtectsTransactionEvidenceAndPendingDelivery",
            "testAccountChangeDuringRestorePreservesHint", "testManualSyncDistinguishesEmptyResultAndLateDelivery", "testRestoreReportsSyncFailuresSeparately",
            "testNextDay", "testNextMonth", "testNextYear", "testReconnectDuringOfflineReadRechecksSameOwner",
            "testUnresolvedRetriesAreBoundedAndCancelOnSwitch",
            "testDelayedLifetimeCanRecoverButVerifiedRevocationStopsRetry"]
if sorted(passed) != sorted(expected):
    raise RuntimeError(f"Missing or duplicate StoreKit recovery tests: {passed}")
print("Verified lifetime purchases aged 1, 31 and 365 days, reconnection, retry limits, account changes and revocation")

"""Reconcile just the historical transaction probes. Never invoke the tests or an account."""
from pathlib import Path
from hashlib import sha256
import json,re
notes=Path(__file__).parent
book=Path("output/product-handbook/tech12/plus")
def digest(p):return sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_bytes())
current=read(book/"current-files.json")
comparisons={}
files=[]
for name in ["pro-apple-1220/b2","pro-age-1220/a1","local-test-runs/73e4082f685543f985be0ee99e7bf309"]:
    p=Path("output")/name/"evidence"
    log=p/("age.log" if "local-test" in name else "tests.log")
    if log.name=="tests.log":
        expected=read(p/"evidence-sha256.json")
        assert all(expected[t]==digest(p/t) for t in ["tests.log","snapshot-manifest.json","tests.command.json"])
        s=read(p/"snapshot-manifest.json")
        j=read(p.parent/"job.json")
        assert s["snapshot_id"]==j["spec"]["snapshot_id"]
        comparisons[name]={n:dict(prior=s["files"][n]["sha256"],frozen=current[n]["sha256"],equal=s["files"][n]==current[n]) for n in current if n.endswith(("StoreKitService.swift","SubscriptionManager.swift","V53ProfilePreferencesTests.swift","SubscriptionView.swift","AuthState.swift","Products.storekit"))}
    else:
        j=dict(state="separate-host")
    cases=[]
    for i,line in enumerate(log.read_text().splitlines(),1):
        m=re.search(r"Test Case '-\[(\w+)\.(\w+) (test\w+)\]' (passed|failed|skipped) \(",line)
        if m and (m[4]!="passed" or m[1]=="AgeTests" or re.match("test(ProPurchase|ProStoreKit.*Approval|ProductTimeout|PurchaseErrors|RestoreRetry|RestoreAfterSwitch|Lifetime(RecoveryRejects|TemporaryEmpty|Unfinished|PurchaseFinishes|ReloginDuringOutage))",m[3])):
            cases.append([i,*m.groups()[1:]])
    assert cases
    if log.name=="age.log":assert len(cases)==14 and all(t[-1]=="passed" for t in cases)
    files.append(dict(path=str(log),sha256=digest(log),job_state=j["state"],selected=cases))
    print(log,j["state"],len(cases),set(t[2] for t in cases if t[3]=="failed"))
(notes/"transaction-evidence.json").write_text(json.dumps(dict(comparisons=comparisons,logs=files),indent=2)+"\n")

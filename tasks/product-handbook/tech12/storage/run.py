"""Exercise selected app code with isolated stores, no HTTP or application container."""
from pathlib import Path
import hashlib, os, subprocess, tempfile
here = Path(__file__).resolve().parent
app = here.parents[3] / "CuePhys"
work = Path(tempfile.mkdtemp(prefix="tech12-store-"))
print("Scratch", work, flush=True)
m = app / "Data/Models"
s = app / "Data/Services"
t = app / "Core/Training"
def lines(folder, name, a=1, b=None):
    src = (folder / (name + ".swift")).read_text()
    return "\n".join(src.splitlines()[a-1:b])
d = "TrainingCompletionDraft"
vm = app / "Features/Training/ViewModels"
grid = app / "Core/Components"
pieces = [
    "import Observation",
    lines(m,"OwnerIdentity",1,37),lines(m,"TrainingSessionKind",7,9),"}",
    *(lines(m,f) for f in ("TrainingSession","DrillEntry","DrillSet","SyncPendingItem")),
    lines(m,"AngleTestResult",1,22), lines(m,"AngleTestResult",41),
    lines(m,"TodayTrainingSchedule",10,15),
    lines(s,"BackendSyncService",6,221),
    "struct Restore {",lines(s,"SyncRestoreWorker",205,285),
    "func apply(_ sessions:[TrainingSessionDTO],_ answers:[AngleTestDTO],_ owner:String,_ c:ModelContext) {",
    "for x in sessions { insertSession(from:x,id:UUID(uuidString:x.clientId)!,ownerKey:owner,context:c) }",
    "for x in answers { c.insert(makeAngleTest(from:x,id:UUID(uuidString:x.clientId)!,ownerKey:owner)) } } }",
    lines(s,d,1,18),lines(s,d,27,54),
    "func stage(_ context:ModelContext, end:Date) { var lastSessionDate:Date?",
    lines(s,d,120,144), "session.date = end", lines(s,d,159,161), "precondition(lastSessionDate != nil) } }",
    lines(s,"TrainingReadContract",1,196),
    lines(s,"TrainingSimulationReadInput",120,130), "}",
    lines(s,"TrainingSummaryBuilder",1,36),lines(s,"TrainingReadSnapshot",1,32),
    lines(s,"TrainingUtilityStore",25,41),
    "enum DrillContent {",lines(s,"DrillContentService",199,205),
    lines(grid,"BTSetInputGrid",6,26), lines(grid,"BTSetInputGrid",46,86),
    lines(vm,"ActiveTrainingViewModel",322,347),
    lines(t,"TrainingQuotaLedger").split("extension TrainingQuotaLedger.Failure")[0],
    lines(t,"TrainingProject",93,97),
    lines(s,"DrillContentService",354,357),
    lines(app/"Core/PositionPlay","PositionPlayModels",52,58),"}",
    lines(app/"Features/CustomFormationPractice","CustomFormationSession",342,345),"}",
    lines(app/"Features/CustomFormationPractice","CustomFormationSession",348,356),"}",
    lines(app/"Features/CustomFormationPractice","CustomFormationLibrary",4,11),"}",
    lines(s,"APIClient",62,88),
    lines(m,"QiuJiSchemaV2"),lines(m,"QiuJiSchemaV3",1,192).replace("import OSLog\n","\n"),
    "typealias CustomPlanDrill = QiuJiSchemaV3.CustomPlanDrill",
    "extension ModelContext { func saveTrainingChanges() throws { try save() } }",
    lines(here,"legacy"),lines(here,"migration"),
    lines(here,"probe")
]
src = "\n".join(pieces)
(work/"main.swift").write_text(src)
print("Swift SHA256", hashlib.sha256(src.encode()).hexdigest(), flush=True)
def run(*args,zone="Asia/Shanghai"):
    subprocess.run(args,cwd=work,env=dict(os.environ,TZ=zone),check=True)
run("/usr/bin/swiftc","-module-cache-path",str(work / "cache"),"main.swift","-o","probe")
run("./probe","write")
run("node",str(here/"relay.cjs"),"drop")
run("./probe","retry")
run("node",str(here/"relay.cjs"),"retry")
run("./probe","restore")
run("./probe","west",zone="America/Los_Angeles")
run("./probe","east")
for phase in ("seed","upgrade","reopen"):
    run("./probe",phase)

"""CLI schema migration exercise. Supply legacy or current. Uses only synthetic stores."""
import argparse,hashlib,sqlite3,subprocess,tempfile
from pathlib import Path
here=Path(__file__).absolute().parent
models=here.parents[3]/"CuePhys/Data/Models"
parser=argparse.ArgumentParser()
parser.add_argument("mode",choices=["legacy","current"])
parser.add_argument("--cache",type=Path)
args=parser.parse_args()
legacy=args.mode=="legacy"
root=Path(tempfile.mkdtemp(prefix="dose-v7-"))
print(root,flush=True)
def load(name):
    return (models/(name+".swift")).read_text()
def clip(name,first,last):
    return "\n".join(load(name).splitlines()[first-1:last])
schema3=load("QiuJiSchemaV3")
if legacy:
    schema3=schema3.replace("import OSLog\n","\n")
    schema3=schema3.split("enum QiuJiMigrationPlan:")[0]+"enum QiuJiMigrationPlan:"+schema3.split("enum QiuJiMigrationPlan:")[1].split("\n}")[0]+"\n}\n"+(here/"legacy.swift").read_text()
factory=(here/"legacy-factory.swift").read_text() if legacy else load("ModelContainerFactory")[load("ModelContainerFactory").index("    static func makeContainer(at url:"):]
hook="            configurations: config\n        )"
assert factory.count(hook)==1
factory=factory.replace(hook,hook+'\n        if CommandLine.arguments[1] == "crash" { _exit(75) }')
pieces=[
    clip("OwnerIdentity",1,18),
    'enum DeviceGuestIdentity { static func ownerKey() -> String { "guest:fixture" } }',
    'enum V54DataMigration { static func normalize(in db:ModelContainer) throws {} }',
    'enum TrainingReadCommit { static func willChangeIdentity<T>(_ item:T,in context:ModelContext) {} }',
    'extension ModelContext { func saveTrainingChanges() throws { try save() } }',
    'enum TrainingRecordSummary { static let formatVersion=1 }',
    'enum TrainingSummaryState:String { case pending }',
    clip("AngleTestResult",1,22),clip("AngleTestResult",41,None),
    *(load(n) for n in ("CustomPlan","DrillEntry","DrillFavorite","DrillSet","SyncPendingItem","TodayTrainingSchedule","TrainingReadRecord","TrainingSession","UserActivePlan")),
    *(load("QiuJiSchemaV"+str(i)) for i in [1,2,4,5,6,7]),schema3,
    'enum ModelContainerFactory { static let currentSchema = Schema(versionedSchema:QiuJiSchemaV7.self)',
    factory,(here/"v7.swift").read_text()
]
src="\n".join(pieces)
(root/"main.swift").write_text(src)
print("SHA256",hashlib.sha256(src.encode()).hexdigest(),flush=True)
subprocess.run(["/usr/bin/swiftc","-module-cache-path",str(args.cache or root/"cache"),"main.swift","-o","check"],cwd=root,check=True)
for v in ("1","2"):
    for state in ("normal","abrupt"):
        folder=root/(v+state)
        folder.mkdir()
        store=folder/"fixture.store"
        marker=folder/"fixture.store.dose-v3-pending"
        def run(phase):
            code=subprocess.run([str(root/"check"),phase,v,state,args.mode],cwd=folder).returncode
            assert code==(75 if phase=="crash" else 0), (v,state,phase,code)
            with sqlite3.connect(store.as_uri()+"?mode=ro",uri=True) as db:
                assert db.execute("PRAGMA quick_check").fetchone()==("ok",)
                key=db.execute("SELECT Z_UUID FROM Z_METADATA").fetchone()[0]
                rows=db.execute("SELECT ZID,ZDRILLID FROM ZCUSTOMPLANDRILL ORDER BY ZORDER").fetchall()
                assert len(rows)==4 and all(len(i)==16 for i,_ in rows)
                if phase=="crash":
                    assert db.execute("SELECT ZROUNDSPERFORMATION FROM ZCUSTOMPLANDRILL ORDER BY ZORDER").fetchall()==[(6,),(6,),(2,),(12,)]
                return key,rows
        first=run("seed")
        if state=="abrupt":
            assert run("crash")==first
            if not legacy: saved=marker.read_bytes()
        assert run("upgrade")==first
        if state=="abrupt" and not legacy:
            marker.write_bytes(saved)
            assert run("replay")==first
        assert run("edit")==first
        assert run("edited")==first
        print("PASS stable Z_UUID/row IDs",v,state,flush=True)

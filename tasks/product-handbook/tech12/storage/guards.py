"""Additional V7 upgrade guard checks, using the two binaries produced by v7.py."""
from pathlib import Path
import subprocess,tempfile,sys,sqlite3,hashlib,json
here=Path(__file__).absolute().parent
original,current=(Path(i).absolute() for i in sys.argv[1:3])
root=Path(tempfile.mkdtemp(prefix="dose-guards-"))
print(root,flush=True)
src=(current/"main.swift").read_text().split("let phase = CommandLine.arguments[1]")[0]
src+="""
let store=URL(fileURLWithPath:"fixture.store")
let db=try ModelContainerFactory.makeContainer(at:store)
let rows=try ModelContext(db).fetch(FetchDescriptor<CustomPlanDrill>())
precondition(rows.count==4)
"""
(root/"main.swift").write_text(src)
print(hashlib.sha256(src.encode()).hexdigest(),flush=True)
subprocess.run(["/usr/bin/swiftc","-module-cache-path",sys.argv[3] if len(sys.argv)>3 else str(root/"cache"),"main.swift","-o","guard"],cwd=root,check=True)
for version in ("1","2"):
    untouched=[6,6,2,12]
    edited=[6,5,1,4]
    def setup(case,binary):
        folder=root/(version+case)
        folder.mkdir()
        for phase,code in [("seed",0),("crash",75)]:
            assert subprocess.run([binary/"check",phase,version,"abrupt","legacy" if binary==original else "current"],cwd=folder).returncode==code
        return folder,folder/"fixture.store.dose-v3-pending"
    def verify(folder,action,expected):
        pending=folder/"fixture.store.dose-v3-pending"
        previous=set(folder.glob("*.dose-v3-pending.unresolved-*"))
        if action!="open": content=pending.read_bytes()
        subprocess.run([root/"guard",action],cwd=folder,check=True)
        added=set(folder.glob("*.dose-v3-pending.unresolved-*"))-previous
        if action=="open": assert not added
        else:
            assert len(added)==1 and not pending.exists()
            assert next(iter(added)).read_bytes()==content
        with sqlite3.connect((folder/"fixture.store").as_uri()+"?mode=ro",uri=True) as db:
            assert [r[0] for r in db.execute("SELECT ZROUNDSPERFORMATION FROM ZCUSTOMPLANDRILL ORDER BY ZORDER")]==expected
    old,marker=setup("legacy",original)
    assert not marker.exists()
    verify(old,"open",untouched)
    live,journal=setup("current",current)
    saved=journal.read_bytes()
    marker.write_bytes(saved)
    verify(old,"open",untouched)
    assert marker.read_bytes()==saved
    for action,content in [("bad",b"{"),("conflict",json.dumps(dict(json.loads(saved),rows={})).encode())]:
        journal.write_bytes(content)
        verify(live,action,untouched)
        verify(live,"open",untouched)
    journal.write_bytes(saved)
    for phase in ("upgrade","edit","edited"):
        subprocess.run([current/"check",phase,version,"abrupt","current"],cwd=live,check=True)
    assert not journal.exists()
    journal.write_bytes(saved)
    verify(live,"conflict",edited)
    verify(live,"open",edited)
    print("PASS V"+version,"absent / foreign / malformed / missing rows / stale after edit",flush=True)

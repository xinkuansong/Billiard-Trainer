"""Use a completed baseline run's generated source. Only fresh stores are opened."""
from pathlib import Path
import hashlib, sqlite3, subprocess, tempfile, sys
baseline = Path(sys.argv[1]).absolute()
source = (baseline / "main.swift").read_bytes()
if hashlib.sha256(source).hexdigest() != "310cc8b6304ac5db0d55051e13611c7ab2e80f278f521e17165bf0dd97cc7733":
    raise ValueError("Need the reviewed baseline, not the current candidate")
key = "    if need && !interrupted {"
assert source.decode().count(key) == 1
work = Path(tempfile.mkdtemp(prefix="dose-interrupt-"))
print("Scratch", work, flush=True)
(work/"main.swift").write_text(source.decode().replace(key, "    if need && interrupted { _exit(75) }\n"+key))
subprocess.run(["/usr/bin/swiftc","-module-cache-path",str(baseline/"cache"),"main.swift","-o","abrupt"],cwd=work,check=True)
def snapshot(name,old):
    with sqlite3.connect((work/(name+".store")).as_uri()+"?mode=ro",uri=True) as db:
        store, = db.execute("SELECT Z_UUID FROM Z_METADATA").fetchone()
        col = "ZSETS" if old else "ZROUNDSPERFORMATION"
        rows = db.execute("SELECT ZID,ZDRILLID,"+col+" FROM ZCUSTOMPLANDRILL ORDER BY ZORDER").fetchall()
        assert db.execute("PRAGMA quick_check").fetchone() == ("ok",)
        assert len(rows) == 4 and all(type(i) is bytes and len(i)==16 for i,_,_ in rows)
        return (store,[(i,d) for i,d,_ in rows]), [v for _,_,v in rows]
for phase,expected in [("seed",0),("upgrade",75),("reopen",0)]:
    code = subprocess.run(["./abrupt",phase],cwd=work).returncode
    assert code == expected, (phase,code)
    a,x = snapshot("normal",phase=="seed")
    b,y = snapshot("interrupted",phase=="seed")
    if phase=="seed":
        first = (a,b)
        assert a[0] != b[0] and not set(a[1]).intersection(b[1])
    assert first == (a,b)
    assert y == [6,6,2,12] and x == (y if phase=="seed" else [6,3,1,4])
    print(phase,"exit",code,"stable Z_UUID and 4x(ZID, ZDRILLID) per database",x,y,flush=True)

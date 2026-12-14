"""W44. Build one private binary, two wake paths distinguished only by -w44Marks."""
from pathlib import Path
import sys,json,difflib,hashlib,shutil,textwrap
h=Path(__file__).resolve().parent
ev,dst=map(Path,sys.argv[1:])
assert ev.parent.name=='e31b14c725de4528b5cbc0610c88a097'
frozen=json.loads((ev.parent/'run.json').read_bytes())['evidence_sha256']
def take(name):
    raw=(ev/name).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==frozen[name]
    return raw.decode()
def once(s,k,v):
    assert s.count(k)==1,(k,s.count(k))
    return s.replace(k,v)
def diff(path,old,new):
    return ''.join(difflib.unified_diff(old.splitlines(True),new.splitlines(True),'a/'+path,'b/'+path))
source=json.loads(take('before.json'))
def read(path):
    raw=Path(path).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==source[path]['sha256']
    return raw.decode()
for name in ('Surface.swift','args.json','projection.swift','probe.py','gesture.swift','records.swift','gesture.py','identity0.json'):
    (dst/name).write_text(take(name))
power='CuePhys/Core/Components/BTShotInstrumentColumn.swift'
wheel='CuePhys/Core/Components/BTAimWheel.swift'
header='CuePhys/Features/PositionPlay/Views/DailyTemplateHeader.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
p=read(power)
a=p.index('                Canvas { ctx, size in')
b=p.index('                .padding(.vertical, 4)',a)
old=p[a:b]
body=textwrap.indent(textwrap.dedent(old),'        ')
label='BTPowerScaleMarks(range: range, step: step, compact: compact).equatable()'
newtype='''
// Tick positions depend on the current Canvas size. Keep the moving fill and gesture in the column.
private struct BTPowerScaleMarks: View, Equatable {
    let range: ClosedRange<Double>
    let step: Double
    let compact: Bool

    var body: some View {
'''+body+'''    }
}
'''
candidate=once(p,old,'                '+label+'\n')+newtype
(h/'candidate.patch').write_text(diff(power,p,candidate))
def canvas(s,key,name,params):
    return once(s,key,key+'\n            let stamp44=Mark36()\n            defer {Draw44.drawn(stamp44,"'+name+'",size,'+params+')}\n')
params='[range.lowerBound,range.upperBound,step,compact ? 1 : 0]'
control=canvas(old,'Canvas { ctx, size in','marks',params)
isolated=canvas(newtype,'Canvas { ctx, size in','marks',params)
instrumented=once(p,old,'''                Group {
                    if TickProbe44.isolated {
                        '''+label+'''
                    } else {
'''+textwrap.indent(control,'        ')+'''                    }
                }
''')+isolated
instrumented=once(instrumented,'        // 顺序（G5）','        let _ = Draw44.note("powerBody")\n        // 顺序（G5）')
instrumented=once(instrumented,'            let levelY = h * (1 - fraction)','            let _ = Draw44.note("powerGeometry")\n            let levelY = h * (1 - fraction)')
glyph=instrumented.index('private struct BTPlayerViewGlyph')
instrumented=instrumented[:glyph]+canvas(instrumented[glyph:],'Canvas { context, size in','camera','[]')
instrumented+=once((h/'marks.swift').read_text(),'ORIGINAL',body)
w=read(wheel)
w=canvas(w,'Canvas { context, size in','aimScale','[value,pointsPerDegree,magnification]')
w=once(w,'            let h = max(1, geo.size.height','            let _ = Draw44.note("aimGeometry")\n            let h = max(1, geo.size.height')
s=canvas(read(header),'Canvas { context, size in','carpet','[]')
s=once(s,'        let scrollingFallback =','        let _ = Draw44.note("header")\n        let scrollingFallback =')
q=read(page)
q=once(q,'    var body: some View {\n        Group {\n            if isMultiBall','    var body: some View {\n        let _ = Draw44.note("page")\n        Group {\n            if isMultiBall')
q=once(q,'    private var tablePageBody: some View {\n        GeometryReader { geo in','    private var tablePageBody: some View {\n        GeometryReader { geo in\n            let _ = Draw44.note("geometry")')
motion=take('LampMotion.swift')
motion=once(motion,'        model41=vm','        Draw44.listen(vm)\n        model41=vm')
motion=once(motion,'            self.finish("complete")','            self.finish("complete")\n            Draw44.done()')
(dst/'LampMotion.swift').write_text(motion)
files={power:instrumented,wheel:w,header:s,page:q}
for path,new in files.items():(dst/Path(path).name).write_text(new)
(h/'probe.patch').write_text(''.join(diff(path,read(path),new)for path,new in files.items())+diff('LampMotion.swift',take('LampMotion.swift'),motion))
for f in ('setup.py','marks.swift','candidate.patch','probe.patch'):shutil.copy2(h/f,dst/f)
run=take('run.py')
run=once(run,"key='            applyPagePreferences()",f"extra={list(files)!r}\nfor path in extra:(src/path).write_bytes((base/Path(path).name).read_bytes())\nkey='            applyPagePreferences()")
run=once(run,'close,ui} and after','close,ui,*extra} and after')
run=once(run,'    assert (ev/\'identity0.json\').read_bytes()==(base/\'identity0.json\').read_bytes()\n    print("Same original tree and same ten changed files as W41",flush=True)', '''    control=json.loads((base/'identity0.json').read_bytes())
    assert control['base']==q.digest(ev/'before.json') and control['inputs']==len(before)
    assert {f for f in changed if control['changes'].get(f)!=changed[f]}=={view,*extra}
    for f in ('marks.swift','candidate.patch','probe.patch'):shutil.copy2(base/f,ev/f)
    print("W42 original input identical. Added drawing probes and isolated ruler branch.",flush=True)''')
run=run[:run.index('        for _ in range(300):')]+'''        for _ in range(400):
            if (base/'drive.py').exists():break
            time.sleep(1)
        for f in ['drive.py','device.py']:shutil.copyfile(base/f,ev/f)
        raise SystemExit(subprocess.call([sys.executable,'-B',str(ev/'drive.py'),uid,bid]))
    raise SystemExit(code)
'''
(dst/'run.py').write_text(run)

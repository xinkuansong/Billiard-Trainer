"""Reuse W42 inputs and same test path. Change only the label, count it, then compare pixels outside the measured interval."""
import json,hashlib,sys,shutil
from pathlib import Path
from label import diff,once,label
h=Path(__file__).resolve().parent
ev,dst=map(Path,sys.argv[1:])
assert ev.parent.name=='e31b14c725de4528b5cbc0610c88a097'
hashes=json.loads((ev.parent/'run.json').read_text())['evidence_sha256']
def take(name):
    v=(ev/name).read_bytes()
    assert hashlib.sha256(v).hexdigest()==hashes[name]
    return v.decode()
for name in ('Surface.swift','args.json','projection.swift','probe.py','records.swift','gesture.py','identity0.json'):
    (dst/name).write_text(take(name))
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
src=Path(page).read_text()
assert hashlib.sha256(src.encode()).hexdigest()==json.loads(take('before.json'))[page]['sha256']
new,view,body,tint,expr=label(src)
assert diff(src,new,page)==(h/'candidate.patch').read_text()
probe=(h/'probe.swift').read_text()
probe=once(once(once(probe,'ROLE_EXPRESSION',tint.split('{',1)[1].rsplit('}',1)[0].strip()),'FROZEN_LABEL',body),'OPACITY_EXPRESSION',expr)
marked=once(new,'            PaletteBallLabel(key: key,','            let _ = PaletteProbe43.request()\n            PaletteBallLabel(key: key,')
marked=once(marked,view,once(view,'    var body: some View {','    var body: some View {\n        let _ = PaletteProbe43.build()'))+probe
(dst/'FreePlayView.swift').write_text(marked)
motion=take('LampMotion.swift')
motion=once(motion,'        panIndex41+=1','        if g.state == .began { PaletteProbe43.active=true }\n        panIndex41+=1')
motion=once(motion,'        log(["k":"release","t":now','        PaletteProbe43.active=false\n        log(["k":"release","t":now')
motion=once(motion,'            self.finish("complete")','            self.finish("complete")\n            self.write("palette43",PaletteProbe43.compare())')
(dst/'LampMotion.swift').write_text(motion)
gesture=take('gesture.swift')
gesture=once(gesture,'        sleep(2)\n        XCTAssertEqual(first.value','        sleep(2)\n        XCTAssertEqual(first.value')
assert gesture.rstrip().endswith('    }\n}')
gesture=gesture.rstrip()[:-len('    }\n}')]+'''        let ball = app.buttons["paletteBall__1"]
        XCTAssertTrue(ball.exists)
        XCTAssertTrue(ball.isEnabled && ball.isHittable)
        print("palette43",ball.label,ball.value as? String ?? "",ball.frame)
        let evidence = XCTAttachment(screenshot: app.screenshot())
        evidence.name = "palette43"
        evidence.lifetime = .keepAlways
        add(evidence)
    }
}
'''
(dst/'gesture.swift').write_text(gesture)
device=once(take('device.py'),'timeout=170','timeout=240')
(dst/'device.py').write_text(device)
for f in ['label.py','candidate.patch','probe.swift','prepare.py']:shutil.copyfile(h/f,dst/f)
shutil.copyfile(h/'prepare.py',dst/'setup.py')
run=take('run.py')
run=once(run,"key='            applyPagePreferences()",'''(src/page).write_bytes((base/'FreePlayView.swift').read_bytes())
key='            applyPagePreferences()''')
run=once(run,"    assert (ev/'identity0.json').read_bytes()==(base/'identity0.json').read_bytes()\n    print(\"Same original tree and same ten changed files as W41\",flush=True)",'''    control=json.loads((base/'identity0.json').read_bytes())
    trial=json.loads((ev/'identity0.json').read_bytes())
    assert control['base']==trial['base'] and control['inputs']==trial['inputs']
    assert {k for k in changed if changed[k]!=control['changes'][k]}=={view,page,ui}
    for f in ['label.py','candidate.patch','probe.swift','prepare.py','diagnostic.patch']:
        shutil.copyfile(base/f,ev/f)
    print("W42 base identical, differences limited to the palette, counters and post-drag checks",flush=True)''')
(dst/'run.py').write_text(run)
patch=diff(new,marked,page)+''.join(diff(take(f),(dst/f).read_text(),f) for f in ['LampMotion.swift','gesture.swift','run.py','device.py'])
(dst/'diagnostic.patch').write_text(patch)
(h/'diagnostic.patch').write_text(patch)

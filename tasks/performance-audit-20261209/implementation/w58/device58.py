"""W57 gate in both arms, isolated native transparent highlight only in the candidate."""
from pathlib import Path
import difflib,shutil,sys,subprocess
here=Path(__file__).resolve().parent
prev=here.parent/'w57'
sys.path.insert(0,str(prev))
import gate57 as gate
import device57 as p
from device57 import src,ev,root,t,q,edit,read
p.bid=p.d.bid='com.youbilliards.w58glint'
ball='CuePhys/Core/Components/PoolBallFace.swift'
def changes():
    files=gate.changes()
    assert q.digest(ev/'gate.patch')==q.digest(prev/'gate/gate.patch')
    assert q.digest(src/ball)==read(p.old/'before.json')[ball]['sha256']
    v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
    a='CuePhys/Core/Scene/AngleSceneView.swift'
    page,view,scene=[(src/k).read_text()for k in (v,ball,a)]
    page=edit(page,'            PoolBallFace(key: key, diameter: diameter)','            PoolBallFace(key: key, diameter: diameter, trial58: isDailyClearance && is3D)')
    view=edit(view,'    let diameter: CGFloat','    let diameter: CGFloat\n    var trial58 = false')
    i=view.index('            Ellipse()')
    j=view.index('\n\n            Circle().strokeBorder',i)
    original=view[i:j]
    view=view[:i]+'''            if trial58 {
                SwitchGlint58(diameter: diameter)
            } else {
'''+''.join('    '+s+'\n'for s in original.splitlines())+'            }'+view[j:]
    view+='\n'+(here/'Highlight.swift.in').read_text()
    scene=edit(scene,'            route57 = mode == 1','''            route57 = true
            HighlightTrial58.shared.mode = mode''')
    scene=edit(scene,'            sample["baseline57"]=counters57()','''            sample["glintBefore"]=HighlightTrial58.shared.snapshot()
            sample["baseline57"]=counters57()''')
    scene=edit(scene,'            sample["held57"]=counters57()','''            sample["glintHeld"]=HighlightTrial58.shared.snapshot()
            sample["held57"]=counters57()''')
    scene=edit(scene,'            for mode in [0,1] {\n                select(mode)','''            for mode in [0,1] {
                select(mode)
                await pause(525)''')
    scene=edit(scene,'                let idle="idle-"+String(mode)','''                check["mounted"]=HighlightTrial58.shared.snapshot()
                let idle="idle-"+String(mode)''')
    scene=edit(scene,'            meta["checks57"]=checks','''            // Same mounted hosts, disable only native caching for a visual attribution control.
            select(2)
            await pause(525)
            meta["bare"]=HighlightTrial58.shared.snapshot()
            shots["bare"]=record55(model)
            try capture55(model,"bare")
            meta["checks57"]=checks''')
    patch=''
    for k,new in ((v,page),(ball,view),(a,scene)):
        path=src/k
        patch+=''.join(difflib.unified_diff(path.read_text().splitlines(True),new.splitlines(True),'a/'+k,'b/'+k))
        path.write_text(new)
    (ev/'glint.patch').write_text(patch)
    subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',*[str(src/k)for k in (v,ball,a)]],check=True)
    return files|{ball}
if __name__=='__main__':
    assert t.name=='performance-daily-wave58-20261214' and not (t/'run.txt').exists()
    (t/'run.txt').write_text(str(ev.parent)+'\n')
    for f in (Path(__file__),here/'Highlight.swift.in',Path(p.__file__),Path(gate.__file__),prev/'Onset.swift.in',prev/'Press.swift.in',Path(p.d.__file__),t/'changes.json'):
        shutil.copy2(f,ev/f.name)
    p.changes=changes
    p.build()
    p.run()

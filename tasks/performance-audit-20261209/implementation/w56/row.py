"""Use only the owned held work tree. New run and immutable evidence for the changed hosting boundary."""
from pathlib import Path
import os,sys,shutil,subprocess,difflib
import device56 as f
from device56 import t,q,here,read,save,ev,edit,root
prev=Path((t/'run.txt').read_text().strip())
w=prev/'work'
e=prev/'evidence'
src=w/'source'
out=t/'row'
def adjust():
    assert read(prev/'run.json')['hold'] and read(prev/'run.json')['state']=='complete'
    manifest=read(e/'before.json')|read(e/'delta.json')
    assert q.working_files(src,q.ROOTS)==manifest
    assert all(q.digest(e/n)==q.digest(here/n)for n in ('Onset.swift.in','device56.py'))
    v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
    p='CuePhys/Core/Components/PoolBallFace.swift'
    r='CuePhys/Features/PositionPlay/Views/DailyTemplateHeader.swift'
    s='CuePhys/Core/Scene/AngleSceneView.swift'
    assert q.digest(root/p)==read(e/'before.json')[p]['sha256']
    page,row,scene=[(src/k).read_text() for k in (v,r,s)]
    page=edit(page,', mode56: isDailyClearance ? palette56.mode : 0','')
    page=edit(page,'    var seen = [Set<String>(),Set<String>(),Set<String>()]','    weak var host:UIView?\n    var counts = [0,0]')
    page=edit(page,'            keepsPaletteVisible: preservesPersonalControlLayout,','            keepsPaletteVisible: preservesPersonalControlLayout,\n            rowMode56: isDailyClearance ? palette56.mode : 0,')
    row=edit(row,'    var keepsPaletteVisible = false','    var keepsPaletteVisible = false\n    var rowMode56 = 0')
    row=edit(row,'                    targetRow(targets, plan: plan)\n                        .background','''                    Group {
                        if rowMode56 == 3 || rowMode56 == 4 {
                            Row56(row:targetRow(targets,plan:plan),cached:rowMode56 == 4)
                        } else {
                            targetRow(targets, plan: plan)
                        }
                    }
                        .background''')
    row+='\n'+(here/'Row.swift.in').read_text()
    scene=edit(scene,'        for mode in 0...2 {\n            select(mode)','        for mode in [3,4] {\n            select(mode)')
    scene=edit(scene,'            changes.removeAll()\n            accepted55.removeAll()','''            guard let view=panel.host,view.window != nil,view.bounds.width>0,
                  view.layer.shouldRasterize==(mode==4) else {save("missing row");return}
            sample["row"]=[view.bounds.width,view.bounds.height,view.layer.rasterizationScale]
            sample["cached"]=view.layer.shouldRasterize
            sample["rowUpdatesBefore"]=panel.counts
            changes.removeAll()
            accepted55.removeAll()''')
    scene=edit(scene,'            sample["pressed"]=record55(model)','            sample["rowUpdatesPressed"]=panel.counts\n            sample["pressed"]=record55(model)')
    scene=edit(scene,'                for mode in 0...2 {','                for mode in [0,3,4] {')
    scene=edit(scene,'            meta["renders"]=panel.seen.map { Array($0).sorted() }','            meta["rowUpdates"]=panel.counts')
    scene=edit(scene,'            for phase in ["idle","down"] {','''            try capture55(model,"first")
            for phase in ["idle","down"] {''')
    patch=''
    for k,new in [(v,page),(p,(root/p).read_text()),(r,row),(s,scene)]:
        path=src/k
        patch+=''.join(difflib.unified_diff(path.read_text().splitlines(True),new.splitlines(True),'a/'+k,'b/'+k))
        path.write_text(new)
        manifest[k]['sha256']=q.digest(path)
    assert q.working_files(src,q.ROOTS)==manifest
    assert manifest[p]['sha256']==read(e/'before.json')[p]['sha256']
    (ev/'onset.patch').write_text(patch)
    save(ev/'before.json',manifest)
    cmd=read(e/'command.json')
    assert cmd[0]=='make' and cmd[-1].endswith(f.uid) and str(w/'DerivedData')in cmd[-2]
    save(ev/'command.json',cmd)
    with (ev/'build.log').open('w')as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
    f.work=w
if __name__=='__main__':
    out.mkdir(exist_ok=False)
    (out/'run.txt').write_text(str(ev.parent)+'\n')
    for path in [here/'Row.swift.in',Path(__file__),here/'device56.py']:shutil.copy2(path,ev/path.name)
    adjust()
    f.run()

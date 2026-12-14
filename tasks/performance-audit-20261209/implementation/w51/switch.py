"""Prepare only the changed scale forwarding and the outstanding-command handoff checks."""
from pathlib import Path
import json,sys,subprocess,plistlib,shutil
sys.path.insert(0,'scripts')
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'w50'))
import mac_mini_queue as q
from patch import view,diff,sub
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
read=lambda p:json.loads(p.read_bytes())
run=Path((home/'run.txt').read_text().strip())
assert read(run/'run.json')['task']=='daily-w51-follow' and read(run/'run.json')['hold']
ev=run/'evidence'
before=read(ev/'before.json')
work=run/'work'
src=work/'source'
dd=work/'DerivedData'
assert q.working_files(src,q.ROOTS)=={**before,**read(home/'delta.json')}
out=home/'switch'
out.mkdir()
(out/'run.txt').write_text(str(run)+'\n')
v=(src/view).read_text()
old='''    override func didMoveToWindow() {
        super.didMoveToWindow()
        onWindowChange?()
    }

    func select(perspective: Bool, color: UIColor)'''
new=old.replace('        onWindowChange?()', '''        // UIView defaults to 1x without custom draw(_:). Keep overlays on the
        // same pixel grid as the mounted renderer, including on reattachment.
        if let window { contentScaleFactor = window.screen.scale }
        onWindowChange?()''')
fixed=sub(v,old,new)
(base/'scale.patch').write_text(diff(v,fixed,view))
baseline=(base.parent/'w50/integration.patch').read_text()
# Recompute hunk lengths against the source rather than edit unified headers.
tree=out/'candidate'
tree.mkdir()
import re
paths=re.findall(r'^--- a/(.*)$',baseline,flags=re.M)
for k in paths:
    assert q.digest(Path(k))==before[k]['sha256']
    (tree/k).parent.mkdir(exist_ok=True,parents=True)
    shutil.copyfile(k,tree/k)
subprocess.run(['/usr/bin/patch','-p1','-f','-i',str(base.parent/'w50/integration.patch')],cwd=tree,check=True)
(tree/view).write_text(sub((tree/view).read_text(),old,new))
(base/'integration.patch').write_text(''.join(diff(Path(k).read_text(),(tree/k).read_text(),k) for k in paths))
(base/'scale.patch').write_text(diff(sub((tree/view).read_text(),new,old),(tree/view).read_text(),view))
key='        let race=Handoff51.shared'
trial=sub(fixed,key,'''        guard let host=v as? DailyTableSurface else {save("no host");return}
        func layerInfo(_ layer:CAMetalLayer)->[String:Any] {
            ["max":layer.maximumDrawableCount,"scale":layer.contentsScale,"opaque":layer.isOpaque,
             "transaction":layer.presentsWithTransaction,"only":layer.framebufferOnly,
             "size":[layer.drawableSize.width,layer.drawableSize.height]]
        }
        meta["metal"]=layerInfo(direct.metal)
        meta["screenScale"]=v.window?.screen.scale ?? 0
        model.beginTemporaryTopDown()
        await pause(620)
        meta["temporary"]=model.temporaryTopDownActive
        meta["overlay"]=c.overlayDetails51(host)
        model.endTemporaryTopDown()
        await settle(model)
        meta["backFromTemporary"]=(!model.temporaryTopDownActive && host.activeDirectTable === direct)
        let race=Handoff51.shared''')
trial=sub(trial,'            entry["2D"]=capture(v,phase+"2D")','''            if let layer=host.native.layer as? CAMetalLayer {entry["nativeMetal"]=layerInfo(layer)}
            entry["2D"]=capture(v,phase+"2D")''')
trial+="""
#if DEBUG
private extension AngleSceneView.Coordinator {
    func overlayDetails51(_ host:DailyTableSurface)->[String:Any] {
        let child:UIView? = (mergedOverlay as UIView?) ?? temporaryTopDownImageView
        let mounted=host.subviews.firstIndex(of:host.mounted) ?? -1
        let level=child.flatMap {host.subviews.firstIndex(of:$0)} ?? -1
        return ["merged":mergedOverlay != nil,"image":temporaryTopDownImageView != nil,
                "scale":child?.contentScaleFactor ?? 0,"above":level>mounted && mounted>=0,
                "attached":child?.window != nil,"size":[temporaryTopDownLastImageSize.width,temporaryTopDownLastImageSize.height]]
    }
}
#endif
"""
(src/view).write_text(trial)
(base/'switch-probe.patch').write_text(diff(fixed,trial,view))
exec((ev/'build.inc').read_text(),globals())

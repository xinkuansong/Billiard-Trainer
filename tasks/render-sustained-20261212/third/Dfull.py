"""Check category separation again with the other eight materials present, before timing."""
from pathlib import Path
here=Path(__file__).resolve().parent
exec((here/'D.py').read_text().split("s=load('main.swift')")[0])
for name in ['Dfull.py','Dfull.swift']:shutil.copyfile(here/name,ev/name)
prior=Path('output/local-test-runs/245706cf640e49adb31cd0e3018c0934')
s=load('main.swift').decode().replace('["W","M","T","P"].map','["W"].map')
s=s[:s.index('func experiment() throws')]+(ev/'Dfull.swift').read_text()+'\n'+s[s.index('do {try experiment()}'):]
s=s.replace('let package = URL','var arm="W"\nlet package = URL',1)
s=s.replace('for p in panels {','''
if arm != "W" {
 var owners=[SCNNode]()
 table.enumerateHierarchy {n,_ in if n.geometry?.materials.contains(where:{$0.name=="TaiNi"})==true {owners.append(n)} }
 try need(owners.count==1,"owner")
 let owner=owners[0],g=owner.geometry!
 let ids=g.elements.indices.filter{g.materials[$0].name=="TaiNi"}
 let rest=g.elements.indices.filter{!ids.contains($0)}
 try need(ids.count==1 && rest.count==8 && owner.categoryBitMask==1,"owner mask")
 func subset(_ indices:[Int])->SCNGeometry {
   let sub=SCNGeometry(sources:g.sources,elements:indices.map{g.elements[$0]},sourceChannels:g.geometrySourceChannels)
   sub.materials=indices.map{g.materials[$0]}
   return sub
 }
 let cloth=SCNNode(geometry:subset(ids))
 owner.geometry=subset(rest);cloth.renderingOrder = -1;cloth.categoryBitMask=4096;owner.addChildNode(cloth)
}
for p in panels {''')
s=s.replace('let node=SCNNode();node.light=light;', 'if arm=="X"{light.categoryBitMask=1};let node=SCNNode();node.light=light;')
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],stderr=log,check=True)
def run(mode,arm='W'):
    with (ev/(mode+'.log')).open('a') as log:
        subprocess.run([work/'native',pkg,ev,'2360','240',mode,work],env=dict(os.environ,CONTROL=arm,MTL_DEBUG_LAYER='0' if mode=='time' else '1'),stderr=log,check=True)
for a in 'SX':run('control',a)
out={}
for k in ['yaw','edge']:
    x,y=(np.fromfile(work/(a+k),'u1').reshape(1640,2360,4).astype(int) for a in 'SX')
    d=abs(x-y).max(2)
    out[k]=dict(count=int((d>0).sum()),peak=int(d.max()),mean=float(d.mean()))
print('control',out,flush=True)
(ev/'control.json').write_text(json.dumps(out,indent=2))
run('validate')
if all(m['count']>10000 for m in out.values()):run('time')
for mode in ('validate','control'):
    log=(ev/(mode+'.log')).read_text().lower()
    assert 'validation enabled' in log and 'error:' not in log

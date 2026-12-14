"""Research-only shader variants derived from a hash-checked offscreen scene."""
from pathlib import Path
import os,subprocess,json,hashlib,shutil,sys
import early
mode=sys.argv[1]
if mode not in ("early","late"): raise ValueError(mode)
if not __debug__: raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
src=Path('output/local-test-runs/3ded7df1e9c44620932de3b3ec576eb6/evidence')
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
hashes=json.loads((src.parent/'run.json').read_bytes())['evidence_sha256']
def load(k):
    data=(src/k).read_bytes()
    assert hashlib.sha256(data).hexdigest()==hashes[k],k
    return data
def one(s,x,y):
    assert s.count(x)==1,(x,s.count(x))
    return s.replace(x,y)
assert hashlib.sha256((pkg/'assets/table.usdz').read_bytes()).hexdigest()==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for k in ['run.py','PLAN.md','early.py','Index.swift','index.metal','panel.metal']:
    shutil.copyfile(here/k,ev/k)
for key in ['yaw','roll','spread','edge','fade','high','empty']:
    k='W30-'+key+'.json'
    (ev/k).write_bytes(load(k))
for k in ['response.bin','fold.bin','plane.bin','balls.bin','camera.bin']:
    (ev/k).write_bytes(load(k))
original=load('W30-joint.surface').decode()
if mode=='early': shutil.copyfile(here/'EARLY.md', ev/'EARLY.md')
for k in ('JE' if mode=='early' else 'JABX'):
    s=original
    head='texture2d<float> clothPlane;'
    if k in 'AXE':
        s=one(s,head,head+'\ntexture2d<float> axisTable;')
        anchor='for(int panel=0;panel<2;++panel) {\n // 64 samples'
        s=one(s,anchor,(ev/'index.metal').read_text()+anchor)
        anchor='for(int ix=0;ix<samplesX;++ix) {'
        s=one(s,anchor,anchor+'''
  uint xBits=(ix<4 ? ax0:ax1)[ix&3] & shadowMask;
  uint4 paired=uint4(xBits) & (panel==0 ? az0:az1);''')
        s=one(s,'uint remainingShadowBalls=shadowMask;', 'uint remainingShadowBalls=paired[iz];')
    if k=='E': s=early.transform(s)
    if k in 'BX':
        s=one(s,head,head+'\ntexture3d<float> temporalField0;\ntexture3d<float> temporalField1;')
        s=one(s,'    planeIrradiance=v62PanelDiffuse(p,n);',(ev/'panel.metal').read_text())
    (ev/('W30-'+k+'.surface')).write_text(s)
s=load('main.swift').decode()
s=one(s,'let mode = CommandLine.arguments[5]',(ev/'Index.swift').read_text()+'\nlet mode = CommandLine.arguments[5]')
s=one(s,'["joint","fold"]','["J","A","B","X"]')
s=one(s,'for (key,texture) in maps where sources[1].contains(key) || sources[0].contains(key) {','''m.setValue(SCNMaterialProperty(contents:axisIndex.texture),forKey:"axisTable")
            for (key,texture) in maps where sources.contains(where:{$0.contains(key)}) {''')
s=one(s,'install(f.scene,f.sources[["X","F"].contains(k) ? 1:0])','''axisIndex.enabled = k=="A" || k=="X"
        install(f.scene,f.sources[["J","A","B","X"].firstIndex(of:k)!])''')
s=one(s,'return ["M","X"].contains(k) ? transient:f.target','return transient')
s=one(s,'upload(f.scene,x.values,false)','axisIndex.update(x.values)\n    upload(f.scene,x.values,false)')
s=one(s,'case "spread":v[5].x+=Float(i+1)*0.014','''case "spread":v[5].x+=Float(i+1)*0.014
        case "moving":
            v=ballsAt(8)
            for j in v.indices {
                v[j].x += Float(i+1)*(j%2==0 ? 0.008 : -0.008)
                v[j].y += Float(i+1)*(j%3==0 ? 0.004 : -0.004)
            }
        case "cluster":
            v=ballsAt(8)
            for j in v.indices {
                v[j].x=Float(j%4)*0.05716-0.08574
                v[j].y=Float(j/4)*0.05716-0.08574
            }
        case "lift":
            v[0].z += 0.06
            v[7].w=0.36
            v[13] = .zero''')
s=one(s,'["yaw","roll","spread","fade","edge","high","empty"]','["yaw","roll","spread","moving","fade","edge","high","cluster","lift","empty"]')
s=one(s,'seqs.prefix(4)','seqs.prefix(5)')
s=one(s,'seqs.prefix(3)','seqs.prefix(4)')
s=one(s,'let ref=try Data(contentsOf:output.appendingPathComponent("W30-"+key+".json"))','''let archive = !["moving","cluster","lift"].contains(key)
        let ref=try Data(contentsOf:output.appendingPathComponent("W30-"+(archive ? key:"yaw")+".json"))''')
s=one(s,'["J","F","X","M","J"]','["J","A","B","X","J"]')
s=one(s,'["J","F","M","X"]','["J","A","B","X"]')
s=one(s,'x.digest==checks[i]["input"] as? String &&','(!archive || x.digest==checks[i]["input"] as? String) &&')
start=s.index('                        if k=="J" ||')
end=s.index('                    }\n                }\n                refs[k]',start)
s=s[:start]+'''                        if k=="J" {
                            if archive {try need(h==checks[i]["b"] as? String,"archived J mismatch "+key)}
                            if orig.count<=i {orig.append(raw)}
                            else {try need(orig[i]==raw,"restore")}
                        } else {
                            let base=k=="X" ? folded[i]:orig[i]
                            if k=="B" {folded.append(raw)}
                            let diff=difference(base,raw)
                            audit.append(["arm":k,"frame":i,"input":x.digest,"diff":diff])
                            if k=="B" {
                                try need(diff["maximumChannelDifference"]!<=3 && diff["changedPixels"]!<width*height/20,"B review")
                            } else {try need(raw==base,"index mismatch "+key+" "+String(i)+" "+String(describing:diff))}
                            if k=="A" && key=="yaw" && i==0 {
                                let saved=axisIndex.words
                                axisIndex.words=Array(repeating:0,count:saved.count)
                                axisIndex.send()
                                _=try t.frame()
                                let bad=try t.read()
                                let delta=difference(raw,bad)
                                try write(delta,"poison-"+mode+".json")
                                try need(delta["changedPixels"]!>0,"index not consumed")
                                axisIndex.words=saved
                                axisIndex.send()
                                _=try t.frame()
                                let restored=try t.read()
                                try need(restored==raw,"index not restored")
                            }
                        }
'''+s[end:]
orders='["JJ","JFXM","FMJX","MXFJ","XJMF","JJ","XJMF","MXFJ","FMJX","JFXM","JJ"]'
s=one(s,orders,orders.translate(str.maketrans('FM','AB')))
s=one(s,'var gpu=[Double](),wall=[Double](),enc=[Double]()','''let writes=axisIndex.uploads, changes=axisIndex.updates
                var gpu=[Double](),wall=[Double](),enc=[Double](),prepare=[Double]()''')
s=one(s,'gpu.append(r.gpu);','prepare.append(prep);gpu.append(r.gpu);')
s=one(s,'"encode":enc,"first":first','''"encode":enc,"prep":prepare,"uploads":axisIndex.uploads-writes,
                             "slots":axisIndex.updates-changes,"first":first''')
if mode=='early': s=early.host(s)
(ev/'main.swift').write_text(s)
if sys.argv[2:]==['--emit-only']: sys.exit(0)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
for stage in ['validate','time']:
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'scene',pkg,ev,'2360','360',stage,work],env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        text=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in text and 'error:' not in text,text[-600:]

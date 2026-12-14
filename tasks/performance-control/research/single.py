"""Run once via scripts/local_test_lifecycle.py run --task control-single -- <python> -B <script>."""
from pathlib import Path
import sys,os,shutil,subprocess,json,hashlib,statistics as st,math
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here/'stroke'))
from probe import read,digest,archive,build,wait,once,np
if not __debug__: raise RuntimeError('Assertions required')
root=here.parents[2]
job=root/'output/local-test-runs/4f9c3a1898244c7ca9af1f27c8c92991'
manifest=read(job/'run.json')
def sealed(rel):
    p=job/'evidence'/rel
    assert digest(p)==manifest['evidence_sha256'][rel]
    return p
def shader():
    defs=read(root/'tasks/performance-audit-20261209/implementation/w69/frozen.json')
    path='output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/ResponseProbe.bin'
    assert digest(root/path)==defs['inputs'][path]
    src=read(root/path)['shaders']['B']
    assert hashlib.sha256(src.encode()).hexdigest()==defs['B']
    loop='for(int panel=0;panel<2;++panel) {\n // 64 samples'
    a=src.index(loop)
    v=src.index('uint remainingShadowBalls=shadowMask;',a)
    f=src.index('if(shadowBall.w>0.0)',v)
    end=src.index('\n}\n}\n}\n   float nl=',f)+2
    assert src[end:end+2]=='\n}'
    tail=src.index('   float nl=',end)
    assert src[end:tail]=='\n}\n}\n'
    prefix="""bool onlyOneC=diagnosticGlobalQuality && shadowMask!=0u && (shadowMask&(shadowMask-1u))==0u;
float4 fixedBallC=float4(0.f);
if(onlyOneC) fixedBallC=contactUniforms.contactBalls[ctz(shadowMask)];
float3 toCenterC=float3(fixedBallC.x,0.8+fixedBallC.z,fixedBallC.y)-p;
"""
    choose="""if(onlyOneC) {
float4 shadowBall=fixedBallC;
"""+once(src[f:end], "float3 toCenter=center-p;", "float3 toCenter=toCenterC;")+"""
} else {
"""+src[v:end]+"\n}\n}\n}\n"
    candidate=src[:a]+prefix+src[a:v]+choose+src[tail:]
    # Mark only on the original branch, after the integral.
    point='E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));'
    marker=once(candidate,point,point+'\nif(onlyOneC){E=float3(0.f);S=float3(1.f,0.f,1.f);}')
    return dict(W=src,N=src,C=candidate,M=marker)
def harness():
    code=sealed('main.swift').read_text()
    a=code.index('    let producer = try Fixture("W30",crop:true)')
    b=code.index('    let names = ["W","N","C","M"]',a)
    code=code[:a]+code[b:]
    code=once(code,'    material.setValue(SCNMaterialProperty(contents:sheet),forKey:"heldLight")','')
    a=code.index('        modifiers[.fragment] = (name==')
    b=code.index('        material.shaderModifiers = modifiers',a)
    code=code[:a]+'        modifiers[.fragment] = fragment\n'+code[b:]
    a=code.index('        let t = try producer.target.batch(1)[0]')
    b=code.index('    for tag in ["W","N","C"]',a)
    code=code[:a]+'    }\n'+code[b:]
    return code
def audit(out):
    rows=read(out/'timing.json')
    assert len(rows)==64
    ans={}
    for pair in ['C','N']:
        change=[]
        allTimes={'W':[],pair:[]}
        for n in range(8):
            sample=[v for v in rows if v['round']==n and v['pair']==pair]
            assert [v['tag'] for v in sample]==([pair,'W','W',pair] if n in (1,3,4,6) else ['W',pair,pair,'W'])
            means={}
            for tag in allTimes:
                ms=[t['gpuMS'] for v in sample if v['tag']==tag for t in v['times']]
                assert len(ms)==12 and min(ms)>0
                allTimes[tag]+=ms
                means[tag]=st.mean(ms)
            change.append(100*(1-means[pair]/means['W']))
        ans[pair]=dict(paired=change,median=st.median(change),absMedian=st.median(map(abs,change)),
            forward=st.median(change[j] for j in [0,2,5,7]),reverse=st.median(change[j] for j in [1,3,4,6]),
            p95={tag:sorted(ms)[math.ceil(.95*len(ms))-1] for tag,ms in allTimes.items()})
    q=ans['C']
    ans['qualified']=bool(q['median']>max(5,2*ans['N']['absMedian']) and min(q['forward'],q['reverse'])>0 and q['p95']['C']<=q['p95']['W'])
    return ans
def main():
    ev,work=(Path(os.environ['QIUJI_TEST_'+k]) for k in ['EVIDENCE','WORK'])
    pkg=root/'output/render-lowdim-20261113/native-scene-guardcombo-package-r2'
    assert digest(pkg/'assets/table.usdz')==read(archive.parent/'lamps/materials.json')['model']
    for f in ('single.py','SINGLE.md','panels.py','panels.json'):
        shutil.copyfile(here/f,ev/f)
    programs=shader()
    (ev/'main.swift').write_text(harness())
    build(ev,work)
    for key in ['base-check','holdout-check','third-check','base-time']:
        stage=key.split('-')[1]
        if stage=='time':wait(ev,'control-single')
        out=ev/key
        out.mkdir()
        for f in sealed(key+'/hashes.json').parent.glob('*.bin'):
            shutil.copyfile(sealed(key+'/'+f.name),out/f.name)
        for tag,src in programs.items():
            (out/('W30-'+tag+'.surface')).write_text(src)
        with (out/'run.log').open('w') as log:
            subprocess.run([work/'main',pkg,out,'1640','180',stage,work,'W30'],check=True,timeout=225,
                       env=dict(os.environ,MTL_DEBUG_LAYER=str(int(stage=='check'))),stdout=log,stderr=log)
        sha=read(out/'hashes.json')
        assert all(digest(work/(tag+'.raw'))==h for tag,h in sha.items())
        images={k:np.memmap(work/(k+'.raw'),'<f2','r').reshape(2360,1640,4) for k in sha}
        d={k:int((x!=images['W']).any(2).sum()) for k,x in images.items()}
        assert all(np.isfinite(x).all() for x in images.values())
        del images
        (out/'changes.json').write_text(json.dumps(d))
        print(key,d,flush=True)
        if not (sha['W']==sha['C']==sha['N'] and d['M']>0):
            print('Rejected',flush=True)
            return
        if stage=='time':
            result=audit(out)
            print(result,flush=True)
            (ev/'paired.json').write_text(json.dumps(result,indent=2))
if __name__=='__main__':main()

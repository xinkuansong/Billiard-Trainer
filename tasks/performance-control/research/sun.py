"""Mac only. Reuse the sealed fixture and controls from single.py."""
import single as driver
from single import here,once,read,digest,root,archive,build,wait,sealed,audit,harness,np,os,shutil,subprocess,json,Path
def shader():
    src=driver.shader()['W']
    c=src.index('bool clear21=!diagnosticGlobalQuality && ')
    start=src.index('abs(p.x)',c)
    end=src.index(';',start)
    gates=src[start:end]
    assert 'a2>=.0625f' in gates and 'vn21>=0.f' in gates
    first=src.index('float t=dot(toCenter,l);',end)
    last=src.index('\n}',first)
    visibility=src[first:last]
    assert 'visibility *=' in visibility and visibility.count('{')==visibility.count('}')
    code=once((here/'sun.metal').read_text(),'// VISIBILITY',visibility)
    condition='else if(diagnosticGlobalQuality && shadowPossible && shadowMask!=0u && (shadowMask&(shadowMask-1u))==0u && '+gates+') {\n'
    insert=src.index('else {',end)
    trial=src[:insert]+condition+code+'\n}\n'+src[insert:]
    marked=once(trial,code,code+'\nE=float3(0.f);S=float3(1.f,0.f,1.f);')
    return dict(W=src,N=src,C=trial,M=marked)
def main():
    ev,work=(Path(os.environ['QIUJI_TEST_'+k]) for k in ['EVIDENCE','WORK'])
    pkg=root/'output/render-lowdim-20261113/native-scene-guardcombo-package-r2'
    assert digest(pkg/'assets/table.usdz')==read(archive.parent/'lamps/materials.json')['model']
    for f in ('single.py','sun.py','sun.metal','SUN.md'):
        shutil.copyfile(here/f,ev/f)
    programs=shader()
    (ev/'main.swift').write_text(harness())
    build(ev,work)
    for key in ['base-check','holdout-check','third-check','base-time']:
        stage=key.split('-')[1]
        if stage=='time':wait(ev,'control-sun')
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
        delta=np.max(abs(images['C'].astype('f')-images['W']),2)
        d['maxAbsolute']=float(delta.max())
        d['fraction']=float((delta>0).mean())
        d['overGate']=int((delta>1/1024).sum())
        d['argmaxYX']=list(map(int,np.unravel_index(delta.argmax(),delta.shape)))
        del images
        (out/'changes.json').write_text(json.dumps(d))
        print(key,d,flush=True)
        if not (sha['W']==sha['N'] and d['M']>0 and d['maxAbsolute']<=1/1024 and d['fraction']<=.001):
            print('Rejected',flush=True)
            return
        if stage=='time':
            result=audit(out)
            print(result,flush=True)
            (ev/'paired.json').write_text(json.dumps(result,indent=2))
if __name__=='__main__':main()

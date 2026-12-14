"""Build only the integer-row R22-02 version. Import the untouched R22-01 generator, never its CLI."""
import sys,subprocess,os,re,json,tempfile,shutil
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent))
import prepare22 as old
from replay22 import read,sha,once,host
job='4f9c3a1898244c7ca9af1f27c8c92991'
def shader(original):
    mac=host.sealed('base-time/W30-C.surface',job).decode()
    assert host.sealed('base-time/W30-W.surface',job).decode()==original
    swift=host.sealed('main.swift',job).decode()
    assert 'sourceOrigin:MTLOrigin(x:0,y:768,z:0)' in swift and 'MTLSize(width:1640,height:1216,depth:1)' in swift
    c=once(mac,'if(insideHold){cachedHold=heldLight.read(uint2(uvHold));}',
        '''if(insideHold && cHold.w>0.f && all(isfinite(cHold)) && heldLight.get_width()==1640u && heldLight.get_height()==1216u){
    cachedHold=heldLight.read(uint2(uvHold));
}''')
    assert 'float2(1640.f,2360.f) - float2(0.f,768.f);' in c
    assert 'all(uvHold>=float2(2.f,64.f)) && all(uvHold<float2(1638.f,1152.f))' in c
    scope='abs(contactWorld.y-.8f)<.00002f && abs(contactWorld.x)<1.18f && abs(contactWorld.z)<.55f'
    assert scope+' && cachedHold.w==.625f' in c and c.count('heldLight.read(')==1
    marker='float3(8.f,0.f,8.f)'
    m=once(c,'_surface.emission.rgb=cachedHold.rgb;','_surface.emission.rgb='+marker+';')
    # Denominator is a fresh geometric marker, not a full table; it cannot read a prior result.
    u=original+'\nif('+scope+'){_surface.emission.a=.625f;_surface.emission.rgb='+marker+';}\n'
    assert 'heldLight' not in u
    return dict(P=original,N=original,C=c,M=m,U=u)
def generate():
    files=old.generate()
    assert {k:sha(v) for k,v in files.items()}==read(here.parent/'prepared22.json')
    payload=json.loads(files['ResponseProbe.bin'])
    payload['shaders']=shader(payload['shaders']['N'])
    payload['strip']=[0,768,1640,1216,2,64]
    blob=json.dumps(payload,sort_keys=True,separators=(',',':'),allow_nan=False).encode()
    stamp=sha(files['ResponseProbe.bin'])
    src=once(files['LampBench.swift'].decode(),stamp,sha(blob))
    src=once(src,'if code=="C" || code=="M" {','if code=="C" || code=="M" || code=="U" {')
    src=src[:src.index('        let setupStart=')]+(here/'seed.swift.in').read_text()+src[src.index('            guard cb.status == .completed,cb.gpuStartTime'): ]
    src=once(src,'        sampleState("beforeCold")','''        func seed22() throws ->[Double] {
            let row=try autoreleasepool{try buildSheet()}
            resources[resources.count-1]["drained"]=device.currentAllocatedSize
            save("resources",["rows":resources])
            return row
        }
        sampleState("beforeCold")''')
    for a,b in [('cold=try buildSheet()','cold=try seed22()'),('hot.append(try buildSheet())','hot.append(try seed22())'),
        ('n=((w*8+255)/256)*256*h','n=((w*8+255)/256)*256*height22'),
        ('sourceSize:MTLSize(width:w,height:h,depth:1),to:data','sourceSize:MTLSize(width:w,height:height22,depth:1),to:data'),
        ('validCount(data.contents(),w,h,stride)','validCount(data.contents(),w,height22,stride)'),
        ('var marks=[Int]()','var marks=[Int](), central=[Int]()'),
        ('                marks.append(n)','''                let u=try trialImage(f,"U")
                let count=Self.marked(a,u)
                try store(id+"-U",u)
                central.append(count)
                marks.append(n)'''),
        ('"counts":marks,"indices":special','"counts":marks,"central":central,"indices":special'),
        ('guard n>100000 else {throw problem("no marker")}', '''guard n>100000,count>100000,5*n>=4*count else {
                    info("qualification")
                    throw problem("insufficient retained marker")
                }''')]:
        src=once(src,a,b)
    assert 'resolveTexture=sheet' not in src and 'resolveTexture=resolved' in src
    assert src.index('producer.render(')<src.index('copy.copy(from:resolved')<src.index('cb.commit()',src.index('producer.render('))
    dev=once(files['device.py'].decode(),stamp,sha(blob))
    dev=dev.replace("ev/'reduce22.py'","ev/'stripReview.py'")
    assert dev.count("ev/'stripReview.py'")==2
    compile(dev,'driver','exec')
    files.update({'LampBench.swift':src.encode(),'device.py':dev.encode(),'ResponseProbe.bin':blob})
    return files
def launch():
    import stripReview
    stripReview.selftest()
    files=generate()
    hashes=host.validate(files)
    import verifyStrip
    stats=verifyStrip.verify(files)
    if len(sys.argv)==1:
        (here/'prepared.json').write_text(json.dumps(dict(hashes=hashes,checks=stats),indent=2)+'\n')
        print('offline only',hashes)
        return
    assert len(sys.argv)==3 and sys.argv[1]=='--window' and re.fullmatch('[0-9A-Fa-f-]{20,48}',sys.argv[2])
    assert read(here/'prepared.json')==dict(hashes=hashes,checks=stats)
    work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
    assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
    bench=work/'probe'
    bench.mkdir()
    for name,data in files.items():(bench/name).write_bytes(data)
    for src in [here/f for f in ['strip22.py','seed.swift.in','stripReview.py','verifyStrip.py','prepared.json','README.md']]+[
            here.parent/f for f in ['replay22.py','prepare22.py','probe22.swift.in','reduce22.py','prepared22.json']]:
        shutil.copyfile(src,ev/src.name)
    (ev/'inputs22.json').write_text(json.dumps(hashes,indent=2))
    (ev/'ResponseProbe.bin').write_bytes(files['ResponseProbe.bin'])
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[2]],check=True)
if __name__=='__main__': launch()

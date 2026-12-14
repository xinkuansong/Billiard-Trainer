"""By default check both isolated payloads locally. Dispatch exactly one only in the managed window."""
import json,sys,os,re,subprocess,tempfile,shutil
from pathlib import Path
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent))
from source23 import sha,read,once,sealed,host,roll,native
w75='2590fb1c33ee47baa5bed3896ecdce7d'
motion=here.parent/'integration/motion.json'

def marked(source,mode):
    # Instrument the actual selected arms, without repeating the predicate or altering it.
    patches=[('texture2d<float> bakedRailAO;', 'float3 pathFlag23;\ntexture2d<float> bakedRailAO;'),
             ('bool clear21=', 'float3 tag23=float3(0.f,1.f,1.f);\nbool clear21='),
             ('if(clear21){E=front21','if(clear21){tag23=shadowPossible?float3(0.f,0.f,1.f):float3(1.f,1.f,0.f);E=front21')]
    if mode=='r23':
        patches.append(('float Hc=3.f-p.y;', 'tag23=float3(1.f,0.f,1.f);\nfloat Hc=3.f-p.y;'))
    tail='\nif(pathFlag23.x>.5f){_surface.emission.rgb=8.f*tag23;}\n'
    out=source
    for a,b in patches:out=once(out,a,b)
    restored=out
    for a,b in reversed(patches):restored=once(restored,b,a)
    assert restored==source
    return out+tail

def input_for(mode,x):
    assert mode in ('r21','r23')
    assert sha(motion.read_bytes())=='ddb0c4f40e25dda2f587d444b7aa22b26851702dc0eaf8f381802ac583106dc5'
    m=read(motion)
    assert m['source']==x['inputSHA']=={k:sha((native/k).read_bytes()) for k in ('block.json','state.json')}
    assert m['keys']==x['keys'] and len(x['keys'])==16 and m['fov']==x['fov'] and m['size']==[1640,2360]
    events=read(native/'block.json')['events']
    will,did,get=[sorted((e for e in events if e['event']==k),key=lambda e:e['start']) for k in ('will','did','get')]
    shown={e['id']:e['time'] for e in events if e['event']=='shown'}
    for i,f in zip(range(57,65),m['frames'],strict=True):
        a,b,c=will[i],did[i],get[i]
        assert a['end']<=b['start']<=b['end']<=c['start']<=c['end']<will[i+1]['start']
        assert a['thread']==b['thread']==c['thread'] and f['id']==i and f['phase']=='roll'
        assert c['id']==f['getID']==i+1 and shown[i+1]==f['shown']>c['end']
        assert not a['hidden'] and x['camera']==f['camera']==a['p']==b['p']
        assert a['poses']==[f['bits'][k] for k in x['keys']+['cueStick.rootNode','cueStickModel']]
        assert len(f['values'])==16 and len(f['pixels'])==14 and [c['width'],c['height']]==m['size']
    ref=json.loads(sealed('Lamps/scene21.json',w75))
    n=json.loads(sealed('ResponseProbe.bin',roll))['shaders']['N']
    b=x['shaders']['A' if mode=='r21' else 'B']
    assert sha(n.encode())==ref['initial'] and sha(x['shaders']['A'].encode())==ref['sha']
    assert sha(x['shaders']['B'].encode())=='896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'
    f=m['frames'][0]
    x.pop('peak')
    x.update(mode=mode,frames=m['frames'],probes=m['probes'],bits=f['bits'],pixels=f['pixels'],
             slots={'full':f['values']},shaders=dict(N=n,B=b,M=marked(b,mode)),
             reference={k:ref[k] for k in ('exposure','projection','fragment','geometry','format','samples')})
    return json.dumps(x,sort_keys=True,separators=(',',':'),allow_nan=False).encode()

def generate(mode):
    ledger=json.loads(sealed('inputs23.json',w75))
    files={k:sealed(k,w75) for k in ['LampBench.swift','run.py','device.py','ResponseProbe.bin','args.json']}
    assert all(sha(v)==ledger[k] for k,v in files.items())
    old=ledger['ResponseProbe.bin']
    blob=input_for(mode,json.loads(files['ResponseProbe.bin']))
    prefix=files['LampBench.swift'].decode().split('        func packet(')[0]
    prefix=once(prefix,'x.shaders["N"]==x.shaders["A"],x.shaders["A"] != shader',
                'x.shaders["N"]==shader,x.shaders["B"] != shader,x.shaders["M"] != x.shaders["B"],x.keys.count==16')
    prefix=once(prefix,'        var cold23=[String:[Double]]()\n','')
    prefix=once(prefix,'        var samples=[[String:Any]]()\n','')
    prefix=once(prefix,'camera.wantsHDR,!camera.wantsExposureAdaptation,',
                'camera.wantsHDR,abs(Double(camera.exposureOffset)+0.1)<0.00001,!camera.wantsExposureAdaptation,')
    swift=once(prefix,old,sha(blob))+(here/'sequence.swift.in').read_text()
    dev=once(files['device.py'].decode(),old,sha(blob))
    dev=once(dev,"ev/'reduce23.py'","ev/'reduce.py'")
    dev=once(dev,"device('remove.txt','uninstall app',[bid],40)",'''from reduce import verify_archive
if json.loads((dest/'done.json').read_text())['status']=='complete':
    verify_archive(dest)
device('remove.txt','uninstall app',[bid],40)''')
    compile(dev,'device.py','exec')
    files.update({'LampBench.swift':swift.encode(),'ResponseProbe.bin':blob,'device.py':dev.encode()})
    return files

def check(sources):
    from verifyStrip import syntax
    from typecheck20 import stubs
    with tempfile.TemporaryDirectory(dir=here) as cache:
        normalized=set()
        for mode,files in sources.items():
            assert host.validate(files)=={k:sha(v) for k,v in files.items()}
            m=json.loads(files['ResponseProbe.bin'])['shaders']['M']
            syntax(once(m,'#pragma body','#pragma body\nfloat3 pathFlag23=float3(0.f);'),cache,mode)
            normalized.add(once(files['LampBench.swift'].decode(),sha(files['ResponseProbe.bin']),'payload'))
        assert len(normalized)==1
        sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
        subprocess.run(['xcrun','swiftc','-frontend','-typecheck','-D','DEBUG','-swift-version','5',
            '-target','arm64-apple-ios17.0','-sdk',sdk,'-module-cache-path',cache,'-suppress-warnings','-'],
            input=stubs.encode()+sources['r23']['LampBench.swift'],check=True)

def extra():
    return {**{k:(here/k).read_bytes() for k in ['prepare.py','sequence.swift.in','reduce.py','test.py']},
            'motion.json':motion.read_bytes()}

def manifest(files):
    return {k:sha(v) for k,v in {**files,**extra()}.items()}

def main():
    if len(sys.argv)==1:
        sources={mode:generate(mode) for mode in ('r21','r23')}
        check(sources)
        subprocess.run([sys.executable,'-B',here/'test.py'],check=True)
        result={k:manifest(v) for k,v in sources.items()}
        (here/'prepared.json').write_text(json.dumps(result,indent=2)+'\n')
        print('Offline only', {k:v['ResponseProbe.bin'] for k,v in result.items()})
        return
    assert len(sys.argv)==4 and sys.argv[1]=='--window' and re.fullmatch('[0-9a-fA-F-]{20,48}',sys.argv[3])
    mode=sys.argv[2]
    files=generate(mode)
    frozen=read(here/'prepared.json')[mode]
    assert manifest(files)==frozen
    work,ev=[Path(os.environ['QIUJI_TEST_'+k]).resolve() for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
    bench=work/'probe'
    bench.mkdir()
    for k,v in files.items():(bench/k).write_bytes(v)
    for k,v in extra().items():(ev/k).write_bytes(v)
    (ev/'inputs.json').write_text(json.dumps(frozen,indent=2)+'\n')
    shutil.copyfile(here/'README.md',ev/'README.md')
    (ev/'ResponseProbe.bin').write_bytes(files['ResponseProbe.bin'])
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[3]],check=True)
if __name__=='__main__':main()

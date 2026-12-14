"""Offline generation by default. Device launch only via explicit --window under local_test_lifecycle."""
from pathlib import Path
import json, os, shutil, subprocess, sys, re, math
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'radiance'))
from sources import digest,sealed,once
host='c2fa90c50898437b8ab7dd2ee7f2d102'
if not __debug__:raise RuntimeError('requires assertions')
def sample():
    data=(here/'w65.json').read_bytes()
    assert digest(data)=='99dde81c3ba906237bee7ad3c201a0075678ea1fa94f21147b8562452094ab17'
    rec=json.loads(data)
    a=rec['selected']
    assert (a['frameIndex0'],a['getID'],a['drawable'],a['size'],a['format'])==(51,204,110,[1640,2360],81)
    device=Path('output/performance-daily-wave65-20261214/rack/device')
    for name,h in rec['inputSHA256'].items():assert digest((device/name).read_bytes())==h
    keys=a['keys65']
    assert set(keys)==set(['cueBall']+['_'+str(i) for i in range(1,16)])
    assert set(rec['sparseKeys'])=={'cueBall','_1','_5','_9','_13'}
    raw=json.loads((device/'A/block.json').read_bytes())['events']
    will=next(x for x in raw if x['event']=='will' and x['id']==205)
    assert a['willPresentationBits']==will['p']
    assert [a['poses65BitsByName'][k] for k in keys+['cueStick.rootNode']]==will['poses65']
    c=a['cameraToWorldRows']
    f=1180/math.tan(math.radians(a['solvedFOVdeg']/2))
    def xy(key):
        v=[u-row[3] for u,row in zip(a['worldXYZ'][key],c)]
        x,y,z=[sum(u*row[j] for u,row in zip(v,c)) for j in range(3)]
        assert z<0
        return [820-f*x/z,1180+f*y/z]
    probes={k:xy(k) for k in ['_1','_9','cueBall','_13']}
    assert all(0<x<1640 and 0<y<2360 for x,y in probes.values())
    return rec,dict(keys=keys,bits=a['poses65BitsByName'],camera=a['willPresentationBits'],
        fov=a['solvedFOVdeg'],slots=rec['reconstructedSlots'],pixels=probes,source=digest(data))

def programs(rec):
    a=sealed('W30-W.surface','2d8c258a1b5f4254a69884a1d8257059').decode()
    assert digest(a.encode())==rec['referenceSHA256']
    i=a.index('for(int panel=0;panel<2;++panel) {\n // 64 samples')
    j=a.index('// v64ClothNap',i)
    gate='if(shadowPossible && !diagnosticGlobalQuality && abs(p.y-.8f)<.00002f && abs(p.x)<1.26f && abs(p.z)<.625f)'
    # K is a slow oracle retaining the original E/max(unoccludedE,epsilon) before zeroing S.
    b=a[:i]+gate+'{ E=v62PanelDiffuse(p,n); S=float3(0.f); } else {\n'+a[i:j]+'}\n'+a[j:]
    oracle=a[:j]+gate+'{ S=float3(0.f); }\n'+a[j:]
    marker=a+'\n'+gate+'{ _surface.emission.rgb=float3(8.f,0.f,8.f); }\n'
    assert a[:i].endswith('}\n') and 'E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));' in a[i:j]
    for s in (b,oracle,marker):
        assert s.count(gate)==1 and s.startswith(a[:i]) and s.count('{')==s.count('}')
        assert s.count(a[i:j])==s.count(a[j:])==1
    return dict(N=a,B=b,K=oracle,M=marker)

def generate():
    rec,fixture=sample()
    shaders=programs(rec)
    fixture['shaders']=shaders
    blob=json.dumps(fixture,separators=(',',':'),sort_keys=True).encode()
    base=sealed('LampBench.swift',host).decode()
    prefix=base[:base.index('        guard let material=mats.first')]
    prefix=prefix[:prefix.index('                _=vm.requestPlayerView(.firstPerson)')]+'''                save("done",["status":"complete"])
            }
        }
    }
'''+prefix[prefix.index('    func trial('):]
    prefix=once(prefix,'do {try benchmark','vm.freezeR20()\n        do {try benchmark')
    prefix=prefix[:prefix.index('        let w=Int(')]+'''        let w=1640,h=2360
'''+prefix[prefix.index('        let r=SCNRenderer'):]
    prefix=once(prefix,'pixelFormat:view.colorPixelFormat','pixelFormat:.bgra8Unorm_srgb')
    prefix=once(prefix,'dest.pixelFormat == .bgra8Unorm,','dest.pixelFormat == .bgra8Unorm_srgb,')
    prefix=once(prefix,'        let before=cam.simdTransform','')
    body=base[base.index('        func draw()'):base.index('        var samples=')]
    assert 'cmd.commit();cmd.waitUntilCompleted()' in body and 'return [cmd.gpuStartTime,cmd.gpuEndTime' in body
    swift=prefix+body+(here/'probe20.swift.in').read_text()
    swift=once(once(swift,'BLOB20',digest(blob)),'SHA20',rec['referenceSHA256'])
    run=sealed('run.py',host).decode()
    # The private build additionally exposes the existing stroke overlay-clear call.
    run=once(run,"original=(src/view).read_text()",'''vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
patch(vm,'    private func clearTrajectory() {','    func freezeR20() { clearTrajectory(); scene.hideCueStick() }\\n    private func clearTrajectory() {')
original=(src/view).read_text()''')
    run=once(run,'{proj,plist,page,view}','{proj,plist,page,view,vm}')
    dev=sealed('device.py',host).decode()
    assert len(re.findall('[0-9a-f]{64}',dev))==1
    dev=re.sub('[0-9a-f]{64}',digest(blob),dev)
    dev=once(dev,'range(42)','range(30)')
    dev=once(dev,"assert report['pid']==pid and report['status']=='complete'", """assert report['pid']==pid
if report['status']=='complete':
    subprocess.run([sys.executable,'-B',str(ev/'reduce20.py'),str(dest)],check=True)
else:
    raise SystemExit('R20 stopped before qualification: '+str(report))""")
    args=sealed('args.json',host).decode()
    args=once(args,'fixture=selection','fixture=recommendationFullTable')
    assert json.loads(args)==[x for x in json.loads(Path('output/performance-daily-wave65-20261214/rack/device/A/args.json').read_text()) if x not in ('-daily.directRenderingTrial','-manual63')]
    for script in [run,dev]:compile(script,'generated','exec')
    assert 'lampcheck1212' in run and 'lampcheck1212' in dev
    return {'LampBench.swift':swift.encode(),'run.py':run.encode(),'device.py':dev.encode(),
            'ResponseProbe.bin':blob,'args.json':args.encode()}

def validate(files):
    # Exercise only the actual text patches, in memory, without entering the build or device driver.
    src=files['run.py'].decode()
    proj='CuePhys.xcodeproj/project.pbxproj'
    patched={}
    def patch(rel,needle,new,n=1):
        orig=patched.get(rel,Path(rel).read_text())
        assert orig.count(needle)==n,(rel,needle)
        patched[rel]=orig.replace(needle,new)
    text=src[src.index("proj='CuePhys"):src.index('original=(src/view)')]
    text=once(text,'(src/proj).read_text()','patched[proj]')
    exec(text,dict(__builtins__={'len':len,'chr':chr},patch=patch,patched=patched,bid='com.youbilliards.lampcheck1212'))
    assert len(patched)==4 and patched[proj].count('ResponseProbe.bin')>=4
    view='CuePhys/Core/Scene/AngleSceneView.swift'
    patched[view]=Path(view).read_text()+files['LampBench.swift'].decode()
    for path,data in patched.items():
        if path.endswith('.swift'):
            subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=data.encode(),check=True)
    assert 'make' not in text and 'devicectl' not in text
    return {k:digest(v) for k,v in files.items()}

def main():
    files=generate()
    hashes=validate(files)
    subprocess.run([sys.executable,'-B',here/'reduce20.py','--selftest'],check=True)
    print(json.dumps(hashes,indent=2),flush=True)
    if len(sys.argv)==1:return
    assert len(sys.argv)==3 and sys.argv[1]=='--window' and re.fullmatch('[A-Fa-f0-9-]{20,48}',sys.argv[2])
    work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
    assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
    bench=work/'probe'
    bench.mkdir()
    for name,data in files.items():(bench/name).write_bytes(data)
    for name in ['prepare20.py','probe20.swift.in','reduce20.py','w65.json','README.md']:
        shutil.copyfile(here/name,ev/name)
    (ev/'inputs20.json').write_text(json.dumps(hashes,indent=2))
    (ev/'ResponseProbe.bin').write_bytes(files['ResponseProbe.bin'])
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[2]],check=True)
if __name__=='__main__':main()

"""No hardware, build or render by default. W68 isolated archive + W66 stroke/roll."""
from source23 import *
import os,subprocess,tempfile,shutil
w70='34e5d576c81344f6bca19c33c77286c2'

def generate():
    base=json.loads(sealed('inputs21.json',roll))
    files={k:sealed(k,roll) for k in base}
    assert base=={k:sha(v) for k,v in files.items()}
    old=sha(files['ResponseProbe.bin'])
    x=fixture()
    ref=json.loads(sealed('Lamps/setup.json',w70))
    assert ref['sha']==sha(json.loads(files['ResponseProbe.bin'])['shaders']['N'].encode())
    x['rig']=ref['lights']
    blob=json.dumps(x,sort_keys=True,separators=(',',':'),allow_nan=False).encode()
    src=once(files['LampBench.swift'].decode(),old,sha(blob))
    def patch(a,b):
        nonlocal src
        src=once(src,a,b)
    patch('x.shaders["N"]==shader','x.shaders["N"]==x.shaders["A"],x.shaders["A"] != shader')
    patch('let frozen=ballNodes+[stick,cam]','''guard stick.childNodes.count==1,let shaft=stick.childNodes.first,shaft.name=="cueStickModel",
              let fragment=mat.shaderModifiers?[.fragment],digest(fragment)=="'''+sha(ref['fragment'].encode())+'''",
              digest(geometry)=="'''+ref['geometry']+'''",camera.wantsHDR,!camera.wantsExposureAdaptation,
              camera.screenSpaceAmbientOcclusionIntensity==0,mat.program==nil,mat.lightingModel == .physicallyBased,
              mat.writesToDepthBuffer,mat.readsFromDepthBuffer,mat.transparency==1,
              mat.value(forKey:"bakedRailAO") != nil else {throw problem("R23 fixture drift")}
        let frozen=ballNodes+[stick,shaft,cam]''')
    for obj in ['x','frame']:
        patch(obj+'.bits["cueStick.rootNode"]!,'+obj+'.camera',obj+'.bits["cueStick.rootNode"]!,'+obj+'.bits["cueStickModel"]!,'+obj+'.camera')
    # Keep the bound W30 material for the app delegate. All measured arms are separate clones.
    patch('var variants=["A":mat]','var variants=["O":mat]')
    patch('defer {\n            select("A")','defer {\n            select("O")')
    patch('tag=="A" ? shader','tag=="O" ? shader')
    patch('chosen.shaderModifiers?[.geometry]==geometry,','''chosen.shaderModifiers?[.geometry]==geometry,
                  chosen.shaderModifiers?[.fragment]==fragment,
                  mat.shaderModifiers?[.surface]==shader,chosen.value(forKey:"bakedRailAO") != nil,''')
    patch('select("A")\n            let expected','select("O")\n            let expected')
    patch('where k != "A"','where k != "O"')
    patch('if tag != "A"','if tag != "O"')
    patch('try inspect("A")','try inspect("O")')
    assert src.count('stick.isHidden=true')==2
    src=src.replace('stick.isHidden=true','stick.isHidden=false;stick.opacity=1;shaft.isHidden=false;shaft.opacity=1')
    prev=sealed('LampBench.swift',w70).decode()
    lighting=prev[prev.index('        func lighting()'):prev.index('        let lampKey=try lighting()')]
    patch('        try place("full")','''        try place("full")
'''+lighting+'''        let lampKey=try lighting()
        let recorded=try JSONSerialization.jsonObject(with:bytes) as! [String:Any]
        guard let actual=try JSONSerialization.jsonObject(with:lampKey) as? NSArray,
              let expected=recorded["rig"] as? NSArray,actual.isEqual(expected) else {throw problem("lamp rig")}
        func original23() throws ->String {
            _=try render("O",1)
            return SHA256.hash(data:try pixels()).map{String(format:"%02x",$0)}.joined()
        }
        let before23=try original23()
        var cold23=[String:[Double]]()''')
    patch('guard stick.presentation.isHidden else','''if stage=="warm" && cold23[tag]==nil {cold23[tag]=ts+[before]}
                    guard !stick.presentation.isHidden,!shaft.presentation.isHidden,
                          stick.presentation.opacity==1,shaft.presentation.opacity==1 else''')
    patch('let data=try pixels()','''let data=try pixels()
                    guard try lighting()==lampKey else {throw problem("lamp drift")}''')
    patch('"projection":projection(),"slots":floats(binding)','''"nodes":frozen.map{bits($0.presentation)},
                                    "surface":digest(variants[tag]!.shaderModifiers![.surface]!),
                                    "projection":projection(),"slots":floats(binding)''')
    patch('"sha":digest(shader)','''"sha":digest(x.shaders["A"]!),"initial":digest(shader),"fragment":digest(fragment),
             "geometry":digest(geometry),"lights":try JSONSerialization.jsonObject(with:lampKey)''')
    patch('try packet("A","restored")','''try packet("A","restored")
        save("first23",["first":cold23,"initial":before23])''')
    patch('save("result",["samples":samples,"hashes":hashes])','''try apply(x.frames[0],"O")
        let after23=try original23()
        guard before23==after23,try lighting()==lampKey else {throw problem("W30 restore")}
        save("result",["samples":samples,"hashes":hashes,"restored":after23])''')
    dev=once(files['device.py'].decode(),old,sha(blob))
    dev=once(dev,"ev/'reduce21.py'","ev/'reduce23.py'").replace('R20 stopped','R23 stopped')
    compile(dev,'device.py','exec')
    files.update({'LampBench.swift':src.encode(),'ResponseProbe.bin':blob,'device.py':dev.encode()})
    return files

def verify(files):
    from verifyStrip import syntax
    from typecheck20 import stubs
    import reduce23
    reduce23.selftest()
    hashes=host.validate(files)
    x=json.loads(files['ResponseProbe.bin'])
    with tempfile.TemporaryDirectory(dir=here) as cache:
        for tag in 'ABM': syntax(x['shaders'][tag],cache,tag)
        sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
        subprocess.run(['xcrun','swiftc','-frontend','-typecheck','-D','DEBUG','-swift-version','5',
            '-target','arm64-apple-ios17.0','-sdk',sdk,'-module-cache-path',cache,'-suppress-warnings','-'],
            input=stubs.encode()+files['LampBench.swift'],check=True)
    return hashes

def main():
    files=generate()
    extras={'reduce21.py':sealed('reduce21.py',roll)}
    assert extras['reduce21.py']==(here.parent/'clear21/reduce21.py').read_bytes()
    for name in ('prepare23.py','source23.py','reduce23.py'): extras[name]=(here/name).read_bytes()
    hashes={k:sha(v) for k,v in {**files,**extras}.items()}
    if len(sys.argv)==1:
        assert verify(files)=={k:hashes[k] for k in files}
        (here/'prepared23.json').write_text(json.dumps(hashes,indent=2)+'\n')
        print('Verified isolated sources and scaffolding',hashes)
        return
    assert len(sys.argv)==3 and sys.argv[1]=='--window' and re.fullmatch('[0-9a-fA-F-]{20,48}',sys.argv[2])
    assert hashes==read(here/'prepared23.json')
    work,ev=[Path(os.environ['QIUJI_TEST_'+k]).resolve() for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
    bench=work/'probe'
    bench.mkdir()
    for k,v in files.items():(bench/k).write_bytes(v)
    for k,v in extras.items():(ev/k).write_bytes(v)
    shutil.copyfile(here/'prepared23.json',ev/'inputs23.json')
    shutil.copyfile(here/'README.md',ev/'README.md')
    (ev/'ResponseProbe.bin').write_bytes(files['ResponseProbe.bin'])
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[2]],check=True)
if __name__=='__main__':main()

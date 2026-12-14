"""R22 independent, no app/device action unless --window was explicitly requested."""
from replay22 import *
import os,shutil,re
def generate():
    files=host.generate()
    for k,b in files.items():assert host.sealed(k,phone)==b
    x=replay()
    x['shaders']=programs()
    blob=json.dumps(x,sort_keys=True,separators=(',',':'),allow_nan=False).encode()
    source=files['LampBench.swift'].decode().split('        var stored=Set<String>()')[0]
    source=source[:source.index('        var images=[String:String]()')]
    source=source[:source.index('        save("setup",')]
    source=once(source,'struct Input20: Decodable {','''struct Frame22: Decodable {
            let index:Int,dt:Double,cam:[UInt32],nodes:[[UInt32]],hidden:Bool,slots:[[Float]]
        }
        struct Input20: Decodable {
            let frames:[Frame22],peak:Int''')
    old=sha(files['ResponseProbe.bin'])
    source=once(source,old,sha(blob))
    source=once(source,'let frozen=ballNodes+[stick,cam]','''guard stick.childNodes.count==1,let shaft=stick.childNodes.first,shaft.name=="cueStickModel",
              let fragment=mat.shaderModifiers?[.fragment],fragment.contains("v62HighlightHeadroom"),
              !camera.wantsExposureAdaptation,camera.wantsHDR,camera.screenSpaceAmbientOcclusionIntensity==0,
              mat.lightingModel == .physicallyBased,mat.program==nil,
              mat.writesToDepthBuffer,mat.readsFromDepthBuffer,mat.transparency==1,
              mat.value(forKey:"bakedRailAO") != nil else {throw problem("unsupported material/camera/shaft")}
        let frozen=ballNodes+[stick,shaft,cam]''')
    source=once(source,'let poses=x.keys.map{x.bits[$0]!}+[x.bits["cueStick.rootNode"]!,x.camera]','var poses=x.frames[0].nodes+[x.camera]')
    source=once(source,'            mods[.surface]=source',r'''            mods[.surface]=source
            if code=="P" {mods[.fragment]=fragment+"\n_output.color.a=0.625f;"}
            if code=="C" || code=="M" {
                mods[.fragment]=fragment+"\nif(_surface.emission.a==0.625f){_output.color.rgb=_surface.emission.rgb;}"
            }''')
    source=once(source,'                stick.isHidden=true','                stick.isHidden=false;stick.opacity=1;shaft.isHidden=false;shaft.opacity=1')
    source+= (here/'probe22.swift.in').read_text()
    dev=once(files['device.py'].decode(),old,sha(blob))
    dev=once(dev,"ev/'reduce20.py'","ev/'reduce22.py'")
    dev=once(dev,"assert report['pid']==pid\nif report['status']=='complete':", """assert report['pid']==pid
if (dest/'qualification.json').exists() and report['status']!='complete':
    subprocess.run([sys.executable,'-B',str(ev/'reduce22.py'),str(dest),'--rejected'],check=True)
if report['status']=='complete':""")
    compile(dev,'device.py','exec')
    files.update({'LampBench.swift':source.encode(),'device.py':dev.encode(),'ResponseProbe.bin':blob})
    return files
def main():
    import reduce22
    reduce22.selftest()
    syntax()
    files=generate()
    outputs=host.validate(files)
    print(outputs)
    if len(sys.argv)==1:
        (here/'prepared22.json').write_text(json.dumps(outputs,indent=2)+'\n')
        return
    assert len(sys.argv)==3 and sys.argv[1]=='--window' and re.fullmatch('[0-9A-Fa-f-]{20,48}',sys.argv[2])
    assert read(here/'prepared22.json')==outputs
    work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
    assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
    bench=work/'probe'
    bench.mkdir()
    for name,data in files.items():(bench/name).write_bytes(data)
    for f in ['replay22.py','prepare22.py','probe22.swift.in','reduce22.py','prepared22.json','README.md']:
        shutil.copyfile(here/f,ev/f)
    (ev/'inputs22.json').write_text(json.dumps(outputs,indent=2))
    (ev/'ResponseProbe.bin').write_bytes(files['ResponseProbe.bin'])
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[2]],check=True)
if __name__=='__main__':main()

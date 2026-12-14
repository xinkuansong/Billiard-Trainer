"""Only missing groups plus necessary controls. No repeated P/S/I timing."""
from probe import *
import probe
labels='NTBWOFXULV'
initial='c2fa90c50898437b8ab7dd2ee7f2d102'
def revised():
    src,blob,dev=make()
    assert src.encode()==sealed('LampBench.swift',initial)
    src=once(src,'NPSITBWOFXU',labels)
    src=once(src,'let opaque=m.transparency','let oldGate=m.transparency')
    src=once(src,'                    let source=m.shaderModifiers','''                    let opaque = ball || cue || ["Gold","White","BlackWood","WeiBian","Wood","MG_Gold","Black","Leather"].contains(name)
                    let source=m.shaderModifiers''')
    src=once(src,'                    if ball && source.contains','''                    row["oldGate"]=oldGate
                    row["alpha"]=Double(m.transparency)
                    row["depth"]=[m.readsFromDepthBuffer,m.writesToDepthBuffer]
                    row["blend"]=m.blendMode.rawValue
                    row["customProgram"]=m.program != nil
                    row["transparent"]=String(describing:type(of:m.transparent.contents as Any))
                    row["alphaDefault"]=m.transparent.contents==nil || m.transparent.contents is UIColor
                    if ball && source.contains''')
    src=once(src,'            b.fillMode=m.fillMode','''            b.transparency=m.transparency
            b.transparencyMode=m.transparencyMode
            b.transparent.contents=m.transparent.contents
            b.transparent.intensity=m.transparent.intensity
            b.transparent.contentsTransform=m.transparent.contentsTransform
            b.transparent.mappingChannel=m.transparent.mappingChannel
            b.fillMode=m.fillMode''')
    src=once(src,'        func select(_ arm:String) {','''        guard inventory.contains(where:{$0["X"] != nil}),
              inventory.contains(where:{$0["ball"] as? Bool == true}),
              inventory.contains(where:{$0["cue"] as? Bool == true}) else {throw problem("no assigned material")}
        func select(_ arm:String) {''')
    import re
    src=once(src,'for arm in ["N","P","S","I"]','for arm in ["N","L","V"]')
    programs=json.loads(blob)
    a=programs['N']
    start=a.index('for(int panel=0;panel<2;++panel) {\n // 64 samples')
    end=a.index('// v64ClothNap')
    bed='abs(p.y-.8f)<.00002f && abs(p.x)<1.26f && abs(p.z)<.625f'
    for label,cond in [('L','!diagnosticGlobalQuality'),('V','diagnosticGlobalQuality')]:
        programs[label]=a[:start]+'if('+bed+' && '+cond+'){E=float3(1.f);S=float3(0.f);}else{\n'+a[start:end]+'}\n'+a[end:]
    blob2=json.dumps(programs,sort_keys=True).encode()
    src=once(src,digest(blob),digest(blob2))
    dev=once(dev,digest(blob),digest(blob2))
    allKeys=set(labels+'Z')
    assert len(allKeys)==len(labels)+1
    for line in src.splitlines():
        if any(t in line for t in ('variants[','for arm in [','let tags=', 'try image(', 'codes+[')):
            assert set(re.findall(r'"([A-Z])"',line))<=allKeys|{'A'},line
    assert 'NPSIT' not in src and '["N","L","V"]' in src
    src=once(src,'variants[arm]![i]=try clone(m,code)','guard variants[arm] != nil else {throw problem("missing key "+arm)}\n                            variants[arm]?[i]=try clone(m,code)')
    return src,blob2,dev
if __name__=='__main__':
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
    shutil.copyfile(folder/'remainder.py',ev/'remainder.py')
    probeText=(folder/'probe.py').read_text()
    exec("if True:\n"+probeText.split("if __name__=='__main__':\n")[1].replace('src,blob,dev=make()','src,blob,dev=revised()'))

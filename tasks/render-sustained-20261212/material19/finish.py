"""Reuse the digest-checked mobile harness. Replace only two diffuse panels by their exact union."""
from remainder import *
verified='57674fc4b0364531a0e3b23a80861dac'
finishLabels='NCWJY'
def materials():
    src,blob,dev=revised()
    assert src.encode()==sealed('LampBench.swift',verified)
    raw=json.loads(sealed('Lamps/first-inventory.json',verified))
    hashes={r['source']for r in raw['materials'] if r['wood'] or (r['cue'] and r['name']!='copp')}
    assert len(hashes)==3 and digest(b'') not in hashes
    src=once(src,'Array("'+labels+'")','Array("'+finishLabels+'")')
    start=src.index('                    if cloth {')
    end=src.index('                    inventory.append(row)',start)
    src=src[:start]+'''                    if wood || (cue && name != "copp") {
                        let accepted=HASHSET
                        guard accepted.contains(digest(source)) else {throw problem("finish changed")}
                        let anchor="float3 c=v62EmitterCenter(panel)-p,u=v62EmitterU(panel),w=v62EmitterV(panel);"
                        let loop="for(int i=0;i<2;++i) total+=v62RectIrradiance(p,n,i)*v62EmitterGain(i);"
                        let needle="float3 clipped[8];int count=0;"
                        guard [anchor,loop,needle].allSatisfy({source.components(separatedBy:$0).count==2}) else {throw problem("source mismatch")}
                        let joined=source.replacingOccurrences(of:anchor,with:"float3 c=(v62EmitterCenter(0)+v62EmitterCenter(1))*0.5-p,u=v62EmitterU(0),w=v62EmitterV(0)*2.0;").replacingOccurrences(of:loop,with:"total=v62RectIrradiance(p,n,0)*v62EmitterGain(0);")
                        let shade=try clone(m,joined)
                        variants["J"]![i]=shade
                        variants[cue ? "C":"W"]![i]=shade
                        variants["N"]![i]=try clone(m,source)
                        let speedy=joined.replacingOccurrences(of:needle,with:fast+"\\n"+needle)
                        variants["Y"]![i]=try clone(m,speedy)
                        let stamp=joined+"\\n_surface.diffuse.rgb=float3(.95,.03,.75);\\n"
                        variants["Z"]![i]=try clone(m,stamp)
                        row["J"]=digest(joined)
                        row["Y"]=digest(speedy)
                        row["originalText"]=source
                        row["newText"]=joined
                    }
'''.replace('HASHSET',json.dumps(sorted(hashes)))+src[end:]
    start=src.index('        guard inventory.contains')
    end=src.index('        func select(',start)
    src=src[:start]+'''        guard inventory.filter({$0["J"] != nil}).count==7 else {throw problem("wrong count")}
'''+src[end:]
    src=src[:src.index('        func flat(')]+src[src.index('        func collect('):]
    import re
    for line in src.splitlines():
        if 'variants[' in line or 'try image(' in line:assert set(re.findall('"([A-Z])"',line))<=set(finishLabels+'ZA')
    return src,blob,dev
if __name__=='__main__':
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
    for f in ['finish.py','remainder.py']:shutil.copyfile(folder/f,ev/f)
    probeText=(folder/'probe.py').read_text()
    exec("if True:\n"+probeText.split("if __name__=='__main__':\n")[1].replace('src,blob,dev=make()','src,blob,dev=materials()'))

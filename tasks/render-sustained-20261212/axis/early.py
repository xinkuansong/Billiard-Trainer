"""Move the table lookup ahead of cone selection in the J research shader."""
def rewrite(s, before, after):
    assert s.count(before)==1,before
    return s.replace(before,after)
def transform(s):
    s=rewrite(s,'float4 contactBalls[16];','float4 contactBalls[16];\nfloat4 qualified;')
    a=s.index('bool diagnosticConeEligible=')
    b=s.index('if(!diagnosticGlobalQuality &&',a)
    c=s.index('bool axisEligible=')
    end=s.index('for(int panel=0;panel<2;++panel) {\n // 64 samples',c)
    init=s[c:end].replace('diagnosticGlobalQuality && shadowPossible &&','''contactUniforms.qualified.x==1.0 && shadowPossible &&
    v.y>0.04 && v.y<0.99999 && _surface.roughness>=0.72 && _surface.roughness<=0.88 &&''')
    init=rewrite(init,'uint4 ax0=uint4(shadowMask),ax1=ax0,az0=ax0,az1=ax0;', '''uint shadowMask=0u;
bool diagnosticGlobalQuality=false;
uint4 ax0,ax1,az0,az1;''')
    prior=rewrite(s[a:b],'uint shadowMask=0u;','')
    prior=rewrite(prior,'bool diagnosticGlobalQuality=shadowPossible','diagnosticGlobalQuality=shadowPossible')
    prefix=init.rstrip()
    assert prefix.endswith('}')
    prefix=prefix[:-1]+'''
    uint4 xs=ax0|ax1, zs=az0|az1;
    shadowMask=(xs.x|xs.y|xs.z|xs.w)&(zs.x|zs.y|zs.z|zs.w);
    diagnosticGlobalQuality=shadowMask!=0u;
} else {
'''+prior+'''
    ax0=ax1=az0=az1=uint4(shadowMask);
}
'''
    return s[:a]+prefix+s[b:c]+s[end:]
def host(s):
    s=rewrite(s,'let data=payload(b,padded)','''var data=payload(b,padded)
    if axisIndex.enabled {
        let stable = b.allSatisfy { $0.w==0 || ($0.w==0.85 && abs($0.z-0.028575)<=0.0000001 && abs($0.x)<=1.27 && abs($0.y)<=0.635) }
        var valid=V(stable ? 1:0,0,0,0)
        withUnsafeBytes(of:&valid) {data.append(contentsOf:$0)}
    }''')
    s=rewrite(s,'["J","A","B","X"].map','["J","E"].map')
    s=rewrite(s,'["J","A","B","X"].firstIndex','["J","E"].firstIndex')
    s=rewrite(s,'k=="A" || k=="X"','k=="E"')
    s=rewrite(s,'["J","A","B","X","J"]','["J","E","J"]')
    s=rewrite(s,'["J","A","B","X"]','["J","E"]')
    s=rewrite(s,'["JJ","JAXB","ABJX","BXAJ","XJBA","JJ","XJBA","BXAJ","ABJX","JAXB","JJ"]',
                '["JJ","JE","EJ","EJ","JE","JJ","EJ","JE","JE","EJ","JJ"]')
    s=rewrite(s,'case "cluster":','''case "rail":
            let eye=SCNNode()
            eye.simdPosition=SIMD3(-1.72,0.96,-0.43)
            eye.simdLook(at:SIMD3(0,0.8,-0.5))
            c=eye.simdTransform
            v[0]=V(-0.30+Float(i)*0.028,-0.605,0.028575,0.85)
        case "cluster":''')
    s=rewrite(s,'"moving","fade"','"moving","rail","fade"')
    s=rewrite(s,'["moving","cluster","lift"]','["moving","rail","cluster","lift"]')
    s=rewrite(s,'seqs.prefix(5)','seqs.prefix(6)')
    s=rewrite(s,'seqs.prefix(4)','seqs.prefix(5)')
    a=s.index('                            let base=k=="X"')
    b=s.index('                                let saved=axisIndex.words',a)
    s=s[:a]+'''                            let diff=difference(orig[i],raw)
                            let changes=residual(orig[i],raw)
                            let bytes=changes.withUnsafeBytes{Data($0)}
                            try bytes.write(to:output.appendingPathComponent(key+"-"+String(i)+"-"+mode+".delta"))
                            audit.append(["arm":k,"frame":i,"input":x.digest,"diff":diff])
                            if key=="yaw" && i==0 {
'''+s[b:]
    return rewrite(s,'var orig=[Data](),folded=[Data]()','var orig=[Data]()')

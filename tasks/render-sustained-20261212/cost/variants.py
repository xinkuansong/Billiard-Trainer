"""Build independently compiled diagnostic functions. Every route uses the archived vertex entry."""
import re
def once(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def span(s,a,b,value):
    l=s.index(a)
    return s[:l]+value+s[s.index(b,l):]
def routes(src):
    # Bit order M,D,S,V. All-off still includes contact AO, rail AO, view response and output.
    def change(code,mask):
        s=code
        if not mask&1:
            s=span(s,' float3 nt=',' if(mode==0)', ' float3 n=ng;float rough=.8f;\n')
        if not mask&2:s=once(s,'E=v62PanelDiffuse(p,n)*','E=float3(5.f,4.925f,4.8f)*')
        if not mask&4:s=once(s,'+0.35*S+', '+')
        if not mask&8:
            s=span(s,'bool diagnosticConeEligible=','for(int panel=0;panel<2;++panel) {\n // 64','')
            s=span(s,'   if(diagnosticGlobalQuality) {','   float nl=max(0.001,dot(n,l));','')
            s=once(s,'*(E/max(unoccludedE,float3(0.000001)))','')
            if not mask&4:s=span(s,'bool shadowPossible=false;','E=v62PanelDiffuse(p,n);' if mask&2 else 'E=float3(5.f,4.925f,4.8f);','')
        return s
    arms={'f'+str(i):change(src,i) for i in range(16)}
    assert arms['f15']==src
    arms['noNormal']=once(src,'normalize(mix(ng,t*nt.x+b*nt.y+ng*nt.z,.65f))','ng')
    arms['noRough']=once(src,'rough=materialWidth(n,rough);','rough=materialWidth(n,.8f);')
    arms['noWidth']=once(src,'rough=materialWidth(n,rough);','')
    arms['noContact']=re.sub(r'if \(contactBall\d+\.w > 0\.0\) \{[^}]*\}', '',src)
    assert 'contactVisibility *=' not in arms['noContact']
    arms['noRail']=span(src,'if (abs(contactWorld.y - 0.8)','float clothFiber =','')
    arms['noRim']=span(src,'float3 rgb =',' return float4(rgb,1);','float3 rgb=(pigment*tint)*(E/3.14159265+0.26*ao)+0.35*S;\n')
    arms['isotropic']=once(src,'max_anisotropy(16)','max_anisotropy(1)')
    # Remove near or far loop, retain analytical diffuse everywhere.
    skip='for(int panel=0;panel<2;++panel) {\n // 64'
    for key,predicate in [('noFar','shadowPossible'),('noNear','!shadowPossible')]:
        s=once(src,skip,'if('+predicate+'){\n'+skip)
        arms[key]=once(s,'E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));',
                       'E=E/max(unoccludedE,float3(.000001));}else{E=float3(1.f);}E=v62PanelDiffuse(p,n)*E;')
    arms['plain']=span(src,' constexpr sampler s(coord::normalized',' return float4(rgb,1);','float3 rgb=float3(.02,.3,.01);\n')
    arms['zones']=span(src,skip,' return float4(rgb,1);','float3 rgb=float3(1.f,shadowPossible?1.f:0.f,diagnosticGlobalQuality?1.f:0.f);\n')
    orig='float3 h=normalize(l+v);float nh=max(0.0,dot(n,h));float vh=max(0.0,dot(v,h));'
    arms['scalar']=once(src,orig,'''float q=1.f+dot(v,l);float nh,vh;
    if(q>.01f && rough>=.72f){float inv=rsqrt(2.f*q);nh=max(0.f,(dot(n,v)+dot(n,l))*inv);vh=min(1.f,q*inv);}
    else{float3 h=normalize(l+v);nh=max(0.f,dot(n,h));vh=max(0.f,dot(v,h));}''')
    return arms

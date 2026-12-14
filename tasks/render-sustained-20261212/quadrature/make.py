from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
def once(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
start='for(int panel=0;panel<2;++panel) {\n // 64'
tail='// v64ClothNap:'
init='float3 E=float3(0.0);float3 unoccludedE=float3(0.0);float3 S=float3(0.0);'
def rows(width):
    # Two panels, outer and inner short-axis offsets as evaluated in FP32.
    f=np.float32
    def levels(n):
        return [f(f(sign*.635)+f(f(.635)*((2*j+1)/n-1))) for sign in (-1,1) for j in range(n)]
    def vector(z):return 'float%d('%width+','.join('%.12ff'%v for v in z)+')'
    def choose(z):
        groups=[vector(z[i:i+width]) for i in range(0,len(z),width)]
        return '('+''.join('band==%d?'%i+s+':' for i,s in enumerate(groups[:-1]))+groups[-1]+')'
    return 'shadowPossible?'+choose(levels(4))+':'+choose(levels(2))
def packet(s,width):
    kernel=(here/'packet.metal').read_text().replace('LANES',str(width)).replace('Vec','float'+str(width)).replace('COORDS',rows(width))
    return once(s[:s.index(start)]+kernel+s[s.index(tail):],init,'')
def factor(s):
    t=once(s,init,'float clearFlux=0.f,liveFlux=0.f,specFlux=0.f;')
    t=once(t,'float a2=alpha*alpha;', 'float a2=alpha*alpha;float viewDiv=nv+sqrt(a2+(1.0-a2)*nv*nv);')
    t=once(t,'float G=2.0*nv/(nv+sqrt(a2+(1.0-a2)*nv*nv))*2.0*nl/(nl+sqrt(a2+(1.0-a2)*nl*nl));','float lightDiv=nl+sqrt(a2+(1.0-a2)*nl*nl);')
    t=once(t,'float3 weighted=float3(1,0.985,0.96)*','float weighted=')
    t=once(t,'unoccludedE+=weighted; E+=weighted*visibility; S+=weighted*visibility*D*G*F/(4.0*nv*nl);','clearFlux+=weighted;liveFlux+=weighted*visibility;specFlux+=weighted*visibility*D*F/lightDiv;')
    return once(t,'E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));','''float3 spectrum=float3(1,0.985,0.96);
float3 E=v62PanelDiffuse(p,n)*((liveFlux*spectrum)/max(clearFlux*spectrum,float3(0.000001)));
float3 S=spectrum*(specFlux/viewDiv);''')
gate='''bool halfZ=shadowPossible && !diagnosticGlobalQuality && abs(p.y-.8f)<.00002f
 && abs(p.x)<=1.27f && abs(p.z)<=.635f && n.y>=.99f && rough>=.775f && rough<=.88f
 && v.y>=.30f && nv>.05f;
'''
def halfz(s):
    t=once(s,start,gate+start)
    t=once(t,'for(int iz=0;iz<samplesZ;++iz) {','''for(int j=0;j<(halfZ?2:samplesZ);++j) {
   int iz=halfZ?2*j+panel:j;
   float mass=halfZ?((iz==0||iz==3)?1.2f:2.8f):1.f;''')
    return once(t,'*cellArea*v62EmitterGain(panel);','*cellArea*v62EmitterGain(panel)*mass;')
def base_variants(s):
    return dict(W=s,F=factor(s),P2=packet(s,2),P4=packet(s,4),B=halfz(s))
def variants(s):
    arms=base_variants(s)
    contour=(here.parent/'contour/contour.metal').read_text()
    t=s[:s.index('float v62RectIrradiance')]+contour+s[s.index('// Research-only mask'):]
    arms['T']=t
    a=once(t,'fragment float4 cloth(', (here/'edges.metal').read_text()+'\nfragment float4 cloth(uint lane [[thread_index_in_quadgroup]],')
    arms['A']=once(a,'E=v62PanelDiffuse(p,n)*','E=localDiffuse(p,n,lane)*')
    arms['G']=gauss(s)
    return arms
def gauss(s):
    t=once(s,start,gate+start)
    t=once(t,'int samplesZ=shadowPossible?4:2;', 'int samplesZ=(shadowPossible && !halfZ)?4:2;')
    return once(t,'v62EmitterV(panel)*(2.0*(float(iz)+0.5)/float(samplesZ)-1.0);',
                'v62EmitterV(panel)*(halfZ?((float(iz)*2.f-1.f)*.5590169943749475f):(2.0*(float(iz)+0.5)/float(samplesZ)-1.0));')

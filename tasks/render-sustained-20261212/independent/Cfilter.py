"""Change only the independent draw. Original W30 USDZ sampler stays intact."""
from pathlib import Path
here=Path(__file__).resolve().parent
code=(here/'Cref.py').read_text()
exec(code[:code.index('sw=(here/')])
shutil.copyfile(here/'Cfilter.py',ev/'Cfilter.py')
sw=(here/'C.swift').read_text().replace('["base","flat","rough","off","roll","yaw","restore"]','["coverage","one","two","four","eight","sixteen","twoSided","rough","norm","flipN","back"]')
(ev/'draw.swift').write_text(sw)
src=(ev/'forward.metal').read_text().replace('V vert [[stage_in]],','V vert [[stage_in]],bool front [[front_facing]],')
expr=''
for i,level in enumerate([2,4,8,16],2):
    expr+=f"""
 constexpr sampler aniso{i}(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy({level}));
 if(mode=={i}{' || mode>=6' if i==5 else ''}){{
    nt=normal.sample(aniso{i},vert.uv).xyz*2-1;
    rough=roughness.sample(aniso{i},vert.uv).r;
 }}
"""
src=src[:src.index(' float3 n=mode')]+"""
 float rough=roughness.sample(s,vert.uv).r;
"""+expr+"""
 nt.y=-nt.y;
 float3 n=normalize(mix(ng,t*nt.x+b*nt.y+ng*nt.z,.65f));
 if(mode==0)return float4(1);
 if(mode==7)return float4(float3(rough),1);
 if(mode==8)return float4(.5f+.5f*n,1);
 if(mode==10)return float4(float3(front?0.f:1.f),1);
 if(!front)n=-n;
 if(mode==9)return float4(.5f+.5f*n,1);
 if(mode!=6 && !front)n=-n;
"""+src[src.index(' float3 pigment='):]
(ev/'forward.metal').write_text(src)
tail=code[code.rindex("with (ev/'build.log')"):]
tail=tail[:tail.index('for k,ref in')] + """
back=get('back')[:,:,0][common]
out['backFraction']=float((back>.5).mean())
for k,ref in [(m,'linear-ref') for m in ['one','two','four','eight','sixteen','twoSided']]+[('rough','rough-ref'),('norm','normal-ref'),('flipN','normal-ref')]:
""" + tail[tail.index('    a=get(k)'):]
tail=tail.replace("    print(k,", """    i=int(delta.argmax())
    out[k].update(peakXY=np.argwhere(common)[i,::-1].tolist(),backAtPeak=float(back[i]),over01=int((delta>.01).sum()),over05=int((delta>.05).sum()),backOver05=int(((delta>.05)&(back>0)).sum()))
    print(k,""")
exec(tail.replace('Cref.json','Cfilter.json'))

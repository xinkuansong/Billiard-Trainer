"""Control the spatial transform and eligibility to isolate the order of the material expansion."""
from final_field import *
def sameDomain():
    a=makeArms()
    test={'H':a['H'],'A3':smooth(adjusted(warp(a['F'])),'eye'),'A4':smooth(adjusted(warp(a['J'])),'eye')}
    for name in ['A3','A4']:
        test[name]=once(test[name],'&& v.y>=.05f','&& (1.f-n.y)+4.f*(rough-.8f)*(rough-.8f)<=.015f && v.y>=.05f')
    return test
def hostMatched(test,merged):
    s=makeProgram(test,merged)
    s=once(s,'name=="J" ? 18:10','name=="A4" ? 18:10')
    s=once(s,'["H"].contains(current) ? scaledPipe','current != "A4" ? scaledPipe')
    path=ev/'fourth.metal'
    src=build(frozen('fourth.metal'))
    i=src.index('table.write(')
    src=src[:i]+'''if(camera.y<1.15f) {
        float3 dp=camera.xyz-p;
        float gain=dot(dp,dp);
        '''+''.join(f'v{n}*=gain;' for n in range(9))+'''
    }
    '''+src[i:]
    path.write_text(smooth(src,'camera'))
    return s
src=(here/'verify_field.py').read_text().split('from final_field import *')[1]
src=once(src,'makeProgram(test,[])','hostMatched(test,[])')
src=src[:src.index('test={k:v for k')]+ 'test=sameDomain()\n'+src[src.index("poses=['base'"):]
exec(src)

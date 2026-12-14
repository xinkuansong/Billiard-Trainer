"""Second planned contrast. Change the diagnostic arms only, keep the frozen first driver."""
from pathlib import Path
from variants import routes,once
def regions(src):
    result={'f15':src,'zones':routes(src)['zones']}
    # Keep all classification alive even when no integral is selected.
    labeled=once(src,'return float4(rgb,1);','return float4(rgb,diagnosticGlobalQuality?1.f:(shadowPossible?.5f:.25f));')
    assert 'diagnosticGlobalQuality=shadowPossible &&' in src
    start='for(int panel=0;panel<2;++panel) {\n // 64'
    for mask in range(8):
        if mask==7:
            result['z7']=labeled
            continue
        flags=['!shadowPossible','(shadowPossible && !diagnosticGlobalQuality)','diagnosticGlobalQuality']
        predicate=' || '.join(k for j,k in enumerate(flags) if (mask>>j)&1) or 'false'
        s=once(labeled,start,'if('+predicate+'){\n'+start)
        result['z'+str(mask)]=once(s,'E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));',
                    'E=E/max(unoccludedE,float3(.000001));}else{E=float3(1.f);}E=v62PanelDiffuse(p,n)*E;')
    result['noRatio']=once(src,'*(E/max(unoccludedE,float3(0.000001)))','')
    result['unblockedSpec']=once(src,'S+=weighted*visibility*','S+=weighted*')
    for f in ['D','G','F']:
        result['no'+f]=once(src,'*D*G*F/','*D*G*F/'.replace('*'+f,''))
    result['noClip']=once(once(src,'if(da>=0.0) {','{'),'if((da>=0.0)!=(db>=0.0)) {','if(false) {')
    return result
if __name__=='__main__':
    template=Path(__file__).with_name('run.py').read_text()
    for a,b in [
        ("'probe.swift','PLAN.md'","'probe.swift','PLAN.md','regions.py','REGIONS.md'"),
        ("variants=routes(","variants=regions("),
        ("+['empty','discard']",""),
        ("351213","351214"),
        ("(ev/'main.swift').write_text(s)",'''s=s.replace('"scalar"','"z7"').replace('for (round,sequence) in order.enumerated() {',
            'current="f15";_=try t.batch(30);for (round,sequence) in order.enumerated() {')
(ev/'main.swift').write_text(s)'''),
        ("pixels('scalar')","pixels('z7')")]:
        template=once(template,a,b)
    exec(template)

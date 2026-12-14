"""No change to SceneKit material or sampler. Correct the independently computed material width."""
from pathlib import Path
root=Path(__file__).resolve().parent
driver=(root/'Cmaterial.py').read_text()
exec(driver[:driver.rindex("for name in ['main','draw']")])
for name in ['Cwidth.py','variance.metal']:shutil.copyfile(root/name,ev/name)
src=once(src,'struct Cam {',(root/'variance.metal').read_text()+'\nstruct Cam {')
src=once(src,' if(mode==0)return float4(1);',' rough=materialWidth(n,rough);\n if(mode==0)return float4(1);')
s=s[:s.index('    if pose=="flat"')]+s[s.index('    for (name,expr)'):]
s=once(s,'pose=="turn" ? State("yaw",9).camera:cameraWorld','pose=="turn" ? State("yaw",9).camera:(pose=="high" ? State("high",0).camera:cameraWorld)')
(ev/'main.swift').write_text(s)
tail=driver[driver.rindex("for name in ['main','draw']"):]
tail=tail.replace("['common','flat','turn','low']","['base','turn','low','high']")
tail=tail.replace('    out[case]=result','''    result['large']=np.argwhere((diff>.05)&full)[:,::-1][:24].tolist()
    for name in ['rough2','rough-ref','linear-ref','normal-ref','coverage-ref']:
        result[name]=sha((work/(name+'.rgba')).read_bytes())
    out[case]=result''')
exec(tail)

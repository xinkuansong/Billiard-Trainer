"""SceneKit material-only probe, capturing both direct light and native PBR result."""
from pathlib import Path
folder=Path(__file__).resolve().parent
root=folder.parent/'third'
width=(root/'Cwidth.py').read_text()
__file__=str(root/'Cwidth.py')
exec(width[width.index('driver='):width.index('exec(tail)')])
for name in ('PLAN.md','binding14.py','binding14.swift','binding14.metal'):
    shutil.copyfile(folder/name,ev/('s14-'+name))
for i in range(12):
    n,r=[np.fromfile(work/f'{t}-{i}',dtype='u1').reshape(-1,4) for t in (142,139)]
    tex=n.copy()
    tex[:,2]=r[:,0]
    tex[:,3]=255
    tex.tofile(work/f'144-{i}')
s=once(s,'    let m=s.mats[0]\n    for (name,expr)', '    let m=s.mats[0]\n'+(folder/'binding14.swift').read_text()+'    for (name,expr)')
s=once(s,'("linear","_surface.emission.rgb")]','("linear","_surface.emission.rgb"),("pbr","_output.color.rgb")]')
s=once(s,'        m.shaderModifiers=mods\n        SCNTransaction.flush()', '''        if name=="pbr" {mods[.fragment]=nil}
        m.shaderModifiers=mods
        SCNTransaction.flush()''')
s=once(s,'try gather(t.msaa,path,name+"-ref")','')
(ev/'main.swift').write_text(s)
run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'main'],'build.log')
out={}
old=json.loads((root/'Cwidth.json').read_bytes())
for case in ('low','base','turn','high'):
    os.environ['POSE']=case
    rec={}
    for variant in ('control','packed'):
        os.environ['BIND14']=variant
        run([work/'main',pkg,ev,'2360','120','validate',work],'validate.log')
        for key in ('coverage','normal','rough','linear','pbr'):
            path=work/(key+'-ref.rgba')
            data=path.read_bytes()
            image=np.frombuffer(data,'<f2').reshape(-1,4)
            assert len(image)==2360*1640 and np.isfinite(image).all()
            original=work/(key+'-control.rgba')
            if variant=='control':
                original.write_bytes(data)
                continue
            base=original.read_bytes()
            diff=np.abs(np.frombuffer(base,'<f2').reshape(-1,4).astype('f')-image).max(axis=1)
            rec[key]=dict(before=sha(base),after=sha(data),sameHistory=sha(base)==old[case].get(key+'-ref') if key!='pbr' else None,
                          changed=int(np.count_nonzero(diff)),over01=int((diff>.01).sum()),peak=float(diff.max()),p99=float(np.percentile(diff,99)))
    out[case]=rec
    print(case,{k:(v['changed'],v['peak']) for k,v in rec.items()},flush=True)
    (ev/'bind.json').write_text(json.dumps(out,indent=2,allow_nan=False))
log=(ev/'validate.log').read_text().lower()
assert log.count('validation enabled')==8 and 'error:' not in log

"""Dynamic follow-up after control drift. Compare independent Y slots, retain *all* failures."""
from pathlib import Path
code=Path(__file__).with_name('moves.py').read_text()
code=code.replace("['W','H','R']","['W','H','R','Q']").replace("order=['W','W','H','W','R','W']","order=['W','W','H','Q','W','R','W']")
a=code.index('exec(driverSource[')
code=code[:a]+'''s=once(s,'var tick=0','var tick=0;var drift=[String]()')
i=s.index('try t.read().write(to:ev.appendingPathComponent("drift-')
j=s.index('                        }',i)
s=s[:i]+"""
                            let name="drift-"+key+"-"+String(round)+"-"+String(idx)+".rgba"
                            drift.append(name)
                            try t.read().write(to:path.appendingPathComponent(name))
"""+s[j:]
s=once(s,'try write(["device":device.name,"rows":rows','try write(["drift":drift,"device":device.name,"rows":rows')
''' +code[a:]
code=code.replace("for k in 'HR':","for k in 'HRQ':")
exec(code)
drifts=[]
for name in run['drift']:
    k=name.split('-')[1]
    b=np.fromfile(work/name,'<f2').reshape(-1,4).astype('f')
    a=np.fromfile(work/(k+'0.rgba'),'<f2').reshape(-1,4).astype('f')
    err=abs(b-a)
    drifts.append(dict(file=name,sha=sha((work/name).read_bytes()),peak=float(err.max()),alpha=float(err[:,3].max()),pixels=int((err.max(1)>0).sum())))
    if len(drifts)<=2:
        shutil.copyfile(work/name,ev/name)
        shutil.copyfile(work/(k+'0.rgba'),ev/(k+'0.rgba'))
(ev/'stability.json').write_text(json.dumps(dict(exact=not drifts,failures=drifts)))
print('exact output stability',not drifts,'mismatch count',len(drifts))

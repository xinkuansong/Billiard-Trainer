# Continue inside the owned copy, using the project's UI-only build scheme.
# The first invocation never installed or launched. Use an unchanged app and test selector.
assert i==1
(src/view).write_text((src/view).read_text()+(base/'LampMotion.swift').read_text())
after=q.working_files(src,q.ROOTS)
changed={k:v for k,v in after.items() if before[k]!=v}
assert after.keys()==before.keys()
identity=json.loads((ev/'identity0.json').read_text())
assert changed==identity['changes'] and identity['base']==q.digest(ev/'before.json')
assert set(changed)=={proj,plist,page,scene,view,ref,rig,vm,close,ui}
args=json.loads((ev/'cmd0.json').read_text())
assert args.count('SCHEME=CuePhys')==1
cmd=[x.replace('SCHEME=CuePhys','SCHEME=CuePhysUITour').replace('/build0.log','/build1.log').replace('/build0.xml','/build1.xml') for x in args]
assert 'ONLY_TESTING=CuePhysUITests/V52DailyClearanceUITests/testWave41Onset' in cmd
(ev/'cmd1.json').write_text(json.dumps(cmd))
(ev/'identity1.json').write_text(json.dumps(identity,indent=2))
shutil.copyfile(base/'resume.py',ev/'resume.py')
shutil.copyfile(base/'probe.py',ev/'probe1.py')
shutil.copyfile(base/'device.py',ev/'device.py')
print('Retry UI-only build. Source and selector unchanged.',flush=True)
with (ev/'make1.log').open('w') as log:
    code=subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT).returncode
print('UI build result',code,flush=True)
if code:raise SystemExit(code)
(ev/'buildcmd.json').write_text(json.dumps(cmd))
raise SystemExit(subprocess.call([sys.executable,str(ev/'device.py'),uid,bid]))

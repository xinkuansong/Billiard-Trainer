import pathlib, subprocess, os, json, hashlib
R = pathlib.Path(__file__).resolve().parents[2]
v = json.loads((R/'tasks/replay-lifecycle-20261130/final.json').read_text())
E = pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE'])
W, S = pathlib.Path(v['work']), pathlib.Path(v['source'])
(E/'candidate.json').write_text(json.dumps(v,indent=2))
app = S/'CuePhys/App/CuePhysApp.swift'; isolated = app.read_bytes()
normal = (pathlib.Path(v['evidence'])/'NormalCuePhysApp.swift').read_bytes()
(E/'normal-entry-sha256.txt').write_text(hashlib.sha256(normal).hexdigest())
def build(label, action):
    args = ['make','-f','scripts/Makefile','test','TEST_ACTION='+action,
      'BUILD_DIR='+str(W/'build'),'TEST_LOG='+str(E/(label+'-raw.log')),
      'TEST_JUNIT='+str(E/(label+'.xml')),'TEST_DESTINATION=generic/platform=iOS Simulator',
      'TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=CODE_SIGNING_ALLOWED=NO ARCHS=arm64 -jobs 4 -resultBundlePath '+str(E/(label+'.xcresult'))]
    (E/(label+'-command.json')).write_text(json.dumps(args,indent=2))
    with (E/(label+'.log')).open('w') as log: result = subprocess.run(args,cwd=S,stdout=log,stderr=subprocess.STDOUT)
    (E/(label+'-result.json')).write_text(json.dumps({'exitCode':result.returncode}))
    print(label,result.returncode,flush=True)
    if result.returncode: raise SystemExit(result.returncode)
try:
    app.write_bytes(normal); build('normal-app','build')
finally:
    app.write_bytes(isolated)
build('isolated-tests','build-for-testing')

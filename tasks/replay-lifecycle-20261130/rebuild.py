import pathlib, subprocess, os, json
R = pathlib.Path(__file__).resolve().parents[2]
v = json.loads((R/'tasks/replay-lifecycle-20261130/final.json').read_text())
E = pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE'])
W, S = pathlib.Path(v['work']), pathlib.Path(v['source'])
(E/'candidate.json').write_text(json.dumps(v, indent=2))
args = ['make','-f','scripts/Makefile','test','TEST_ACTION=build-for-testing',
        'BUILD_DIR='+str(W/'build'),'TEST_LOG='+str(E/'build-raw.log'),
        'TEST_JUNIT='+str(E/'build.xml'),'TEST_DESTINATION=generic/platform=iOS Simulator',
        'TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=CODE_SIGNING_ALLOWED=NO ARCHS=arm64 -jobs 4 -resultBundlePath '+str(E/'build.xcresult')]
(E/'build-command.json').write_text(json.dumps(args, indent=2))
with (E/'build.log').open('w') as f: result = subprocess.run(args, cwd=S, stdout=f, stderr=subprocess.STDOUT)
(E/'build-result.json').write_text(json.dumps({'exitCode':result.returncode}))
print('build exit', result.returncode, flush=True)
raise SystemExit(result.returncode)

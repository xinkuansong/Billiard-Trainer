import os,sys,pathlib,subprocess,json
root=pathlib.Path(__file__).resolve().parent
evidence=pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE'])
for mode in ['real','core','three-year']:
    stage=evidence/mode;stage.mkdir()
    env=dict(os.environ,QIUJI_TEST_EVIDENCE=str(stage))
    print('Starting',mode,flush=True)
    result=subprocess.run([sys.executable,str(root/'run_tests.py'),sys.argv[1],mode],env=env)
    if result.returncode:raise SystemExit(result.returncode)
print('All three isolated test processes passed',flush=True)

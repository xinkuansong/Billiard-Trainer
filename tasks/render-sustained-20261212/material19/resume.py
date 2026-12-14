"""Only after hands-on use ends. Via local_test_lifecycle run, supplied a verified build and paired ID."""
from low import *
def run(build,uid):
    rec=Path('output/local-test-runs')/build
    meta=json.loads((rec/'run.json').read_bytes())
    assert meta['task']=='render-first19' and meta['state']=='complete' and meta['hold']
    src,blob,dev=generate()
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
    work=(rec/'work').resolve()
    assert digest((work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app/CuePhys').read_bytes())==sealed('hash.txt',build).decode()
    assert sealed('LampBench.swift',build)==src.encode() and sealed('device.py',build)==dev.encode()
    assert sealed('run.py',build)==buildonly().encode()
    for k in ['args.json','run.py','identity0.json','LampBench.swift','device.py','hash.txt']:
        (ev/k).write_bytes(sealed(k,build))
    shutil.copyfile(__file__,ev/'resume.py')
    (ev/'build.txt').write_text(build)
    env=dict(os.environ,QIUJI_TEST_WORK=str(work))
    subprocess.run([sys.executable,'-B',ev/'device.py',uid,'com.youbilliards.lampcheck1212'],check=True,env=env)
if __name__=='__main__':run(*sys.argv[1:])

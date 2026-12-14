"""Build-only, no device control. Resume the missing first-person pose after the hands-on session."""
from finish import *
import time
thirdJob='5602e55c7d1843aeafb6f877ff14be9b'
def generate():
    s,b,d=materials()
    assert s.encode()==sealed('LampBench.swift',thirdJob)
    begin=s.index('                guard trial(vm,"third")')
    end=s.index('    func trial(',begin)
    s=s[:begin]+'''                requestLow(vm,0)
            }
        }
    }
    func requestLow(_ vm:PositionPlayViewModel,_ attempt:Int) {
        guard thermal < 2, UIApplication.shared.applicationState == .active else {
            save("done",["status":"thermal or inactive"])
            return
        }
        let accepted=vm.requestPlayerView(.firstPerson)
        DispatchQueue.main.asyncAfter(deadline:.now()+3) { [self] in
            let scene=vm.scene
            let low=scene.cameraRig?.playerView == .firstPerson
            let ready=scene.closeupViewport != nil
            save("request-\\(attempt)",["accepted":accepted,"low":low,"ready":ready])
            guard low && ready else {
                if attempt < 2 { requestLow(vm,attempt+1) }
                else { save("done",["status":"view not ready"]) }
                return
            }
            guard trial(vm,"first") else {return}
            save("done",["status":"complete"])
        }
    }
'''+s[end:]
    assert 'trial(vm,"third")' not in s
    d=once(d,"assert bid not in pre and","assert 'com.youbilliards.w63power' not in pre and bid not in pre and")
    d=once(d,"device('install.txt'","original('pre-install.txt')\ndevice('install.txt'")
    return s,b,d
def buildonly():
    return once(sealed('run.py',prior).decode(),"raise SystemExit(subprocess.call([sys.executable,str(ev/'device.py'),uid,bid]))","print('build only'); raise SystemExit(0)")
if __name__=='__main__':
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
    work=Path(os.environ['QIUJI_TEST_WORK'])
    bench=work/'probe';bench.mkdir()
    src,blob,dev=generate()
    for name in ['low.py','finish.py','remainder.py','probe.py','loop.swift','arms.swift','PLAN.md']:shutil.copyfile(folder/name,ev/name)
    (bench/'LampBench.swift').write_text(src)
    (bench/'ResponseProbe.bin').write_bytes(blob)
    (bench/'device.py').write_text(dev)
    (bench/'run.py').write_text(buildonly())
    (bench/'args.json').write_bytes(sealed('args.json',prior))
    subprocess.run([sys.executable,'-B',bench/'run.py','build-only'],check=True)
    app=work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
    subprocess.run(['codesign','--verify','--deep',app],check=True)
    (ev/'hash.txt').write_text(digest((app/'CuePhys').read_bytes()))

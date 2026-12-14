from stage import *
original=here.parent/'lamps/device'
def code():
    s=(original/'LampBench.swift').read_text()
    s=s[:s.index('                        let test=AngleTrainingScene()')]+s[s.index('                        save("done",["status":"complete"'):]
    end=s.index('        if label=="third" {')
    s=s[:end]+'\n    }\n}\n#endif\n'
    s=once(s,'        started=true','        UIDevice.current.isBatteryMonitoringEnabled=true\n        started=true')
    s=once(s,'        func draw() throws ->Double {','        func draw(_ build:Bool) throws ->Double {')
    s=once(s,'            r.render(atTime:1,','            if build {encode(cmd)}\n            r.render(atTime:1,')
    payload=json.dumps(shader('W30'),sort_keys=True).encode()
    pre=(here/'mobile.swift').read_text().replace('REF18',digest(sealed('W30-W.surface','2d8c258a1b5f4254a69884a1d8257059'))).replace('BLOB18',digest(payload))
    pre=once(pre,'let payload=try? Data(contentsOf:url),','let payload=Optional(try Data(contentsOf:url)),')
    s=s[:s.index('        let old=scene.lampSources')]+pre+s[s.index('        var samples='):]
    s=once(s,'        func draw(_ build:Bool)', '        func draw(_ build:Bool)')
    # Local draw() captures encode; place after resource setup so initialization dominates the capture.
    st=s.index('        func draw(_ build:Bool)');ed=s.index('        func pixels()',st)
    draw=s[st:ed];s=s[:st]+s[ed:];s=once(s,'        var samples=',draw+'        var samples=')
    s=once(s,'for _ in 0..<warm { _=try draw() }','for i in 0..<warm { _=try autoreleasepool {try draw(arm=="D" && i==0)} }')
    s=once(s,'for _ in 0..<count { times.append(try draw()) }','for i in 0..<count { times.append(try autoreleasepool {try draw(arm=="D" && i==0)}) }')
    s=s[:s.index('        try image("before"')]+'''        for arm in ["A","D","G"] {_=try render(arm,3,3)}
        for arm in ["A","G","D","A"] {try image("before",arm)}
        for (j,order) in ["AAGDA","ADGAA","AADGA","AGDAA"].enumerated() {
            for (k,ch) in order.enumerated() {
                let arm=String(ch)
                let t=try render(arm,3,60)
                samples.append(["pair":j,"side":k,"arm":arm,"ms":t,"thermal":thermal])
            }
            save(label+"-progress",["samples":samples])
        }
        for arm in ["D","G","A"] {try image("after",arm)}
'''+s[s.index('        save(label,["samples":'):]
    return s,payload
def materialize():
    swift,payload=code()
    work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
    bench=work/'probe';bench.mkdir()
    (bench/'LampBench.swift').write_text(swift)
    (bench/'ResponseProbe.bin').write_bytes(payload)
    shutil.copyfile(original/'args.json',bench/'args.json')
    for key in ['mobile.swift','stage.py','PLAN.md','mobile.py']:shutil.copyfile(here/key,ev/key)
    (ev/'source18.json').write_text(json.dumps({k:digest(v.encode())for k,v in shader('W30').items()}))
    text=(here.parent/'response/device.py').read_text()
    helper=text[text.index('def splice'):text.index("swift=(old/'LampBench.swift')")]
    args=dict(once=once,old=original,bench=bench,digest=digest(payload),ev=ev)
    exec(helper+text[text.index('device=once('):text.index('for p in [Path(__file__)')],args)
    return bench
if __name__=='__main__':
    bench=materialize()
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[1]],check=True)

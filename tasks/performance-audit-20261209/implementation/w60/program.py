"""Inspect one library on first camera motion in the signed W60 diagnostic app, no drag benchmark."""
from pathlib import Path
import sys,json,subprocess
here=Path(__file__).resolve().parent
base=Path(sys.argv[1]).resolve()
dst=base/'attach'
dst.mkdir()
template=(base/'matched/record.py').read_text()
setup=template[:template.index("    cmd=['xcrun','xctrace'")].replace("home/'matched'","home/'attach'").replace("h=Path(__file__).resolve().parent.parent/'w59'","h=here.parent/'w59'")
main="""
    uuid=(ev/'CuePhys.uuid').read_text().split()[1]
    assert (home/'matched/CuePhys.uuid').read_text()==(ev/'CuePhys.uuid').read_text()
    swift=(work/'source/CuePhys/Core/Scene/AngleSceneView.swift').read_text().splitlines()
    assert 'requestPlayerView(.firstPerson)' in swift[3620] and 'pause(240)' in swift[3662]
    run('launch.log',['xcrun','devicectl','device','process','launch','--device',uid,'--timeout','30','--start-stopped','--json-output',str(ev/'launch.json'),bid,'--',*args])
    result=json.loads((ev/'launch.json').read_bytes())['result']
    pid=result['process']['processIdentifier']
    assert isinstance(pid,int) and pid>1
    commands=['settings set auto-confirm true', 'settings set target.load-cwd-lldbinit false',
              'device select '+uid, 'target create "'+str(prod/'CuePhys.app/CuePhys')+'"',
              'device process attach -p '+str(pid), 'command script import "'+str(here/'program60.py')+'"',
              'script program60.listen('+repr(str(ev/'request.jsonl'))+','+str(pid)+','+repr(uuid)+')',
              'process status','breakpoint set -s CuePhys -f AngleSceneView.swift -l 3621 -o true','continue',
              'breakpoint set -S newLibraryWithSource:options:error:', 'breakpoint command add -F program60.onLibrary 2',
              'breakpoint set -s CuePhys -f AngleSceneView.swift -l 3663','continue','thread backtrace -c 10','quit']
    path=ev/'read.lldb'
    path.write_text(chr(10).join(commands)+chr(10))
    with (ev/'debug.log').open('w')as f:
        debug=subprocess.run(['xcrun','lldb','--no-lldbinit','-b','-s',str(path)],stdout=f,stderr=subprocess.STDOUT,timeout=105)
    print('debugger exit',debug.returncode,'request', (ev/'request.jsonl').exists(),flush=True)
"""
body=setup+main+template[template.index('finally:'):]
(dst/'capture.py').write_text(body)
exec(compile(body,str(dst/'capture.py'),'exec'))

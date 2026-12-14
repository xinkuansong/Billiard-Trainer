"""Extract the actual forwarding implementation. Exercise new conditions in real Combine, with substitute page flags."""
import json,sys,hashlib,subprocess
from pathlib import Path
from candidate import owner,route,fields
h=Path(__file__).resolve().parent
out=Path(sys.argv[1])
p=h/'candidate.patch'
added='\n'.join(r[1:]for r in p.read_text().splitlines()if r.startswith('+') and not r.startswith('+++'))
prefix=owner.split('// Only the gain')[0]
assert prefix.strip() in added and route.strip() in added
mutations=[]
for name,typ in fields.items():
    key='    @Published private(set) var '+name+(': '+typ if typ else ' = false')
    mutations.append(key+added.split(key)[1].split('\n    }')[0]+'\n    }')
program=(h/'route.swift.in').read_text().replace('/*owner*/',prefix).replace('/*scope*/',route).replace('/*fields*/','\n'.join(mutations))
src=out/'main.swift'
src.write_text(program)
exe=out/'route-test'
subprocess.run(['swiftc','-O','-DDEBUG','-parse-as-library',str(src),'-o',str(exe)],check=True)
runs={}
for key,flags in [('normal',[]),('layout',['-dailyLayout.probe']),('diagnostics',['-v63.cameraDiagnostics'])]:
    runs[key]=json.loads(subprocess.check_output([str(exe)]+flags))
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
data=dict(results=runs,candidate=sha(p),program=sha(src),template=sha(h/'route.swift.in'))
(h/'route.json').write_text(json.dumps(data,indent=1)+'\n')
print(data)

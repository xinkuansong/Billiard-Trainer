from pathlib import Path
import json,hashlib,subprocess,re,sys
sys.path.insert(0,'scripts')
import mac_mini_queue as q
root=Path('output/product-handbook/tech12')
base=Path(__file__).parent
p=root/'plus'/'edge'
d=root/'focus'
prior=q.read_json(p/'manifest-edge.json')
assert prior==q.read_json(p/'remote-edge/evidence/snapshot-manifest.json')
assert prior['snapshot_id']=='a01b93a066e70a32cc5ae4b68c6893b2a82bc9af5b86668250be63a90ab17baa'
ui='CuePhysUITests/CueLanguageUITests.swift'
host='CuePhys/App/RootView.swift'
scratch=d/'delta'
assert q.digest(p/'delta'/ui)==prior['files'][ui]['sha256']
assert q.digest(host)==prior['files'][host]['sha256']
h=scratch/host
if not h.exists():
 subprocess.run([sys.executable,'-IB',base/'count/prepare.py',host,h],check=True)
old=(p/'delta'/ui).read_bytes()
extra=b'\n'.join((base/s.lower()/(s+'.swift.in')).read_bytes() for s in ('Count','Route','Access'))
u=scratch/ui
u.parent.mkdir(exist_ok=True,parents=True)
u.write_bytes(old+b'\n'+extra)
subprocess.run(['xcrun','swiftc','-frontend','-parse',h,u],check=True)
for f,orig in [(h,host),(u,p/'delta'/ui)]:
 diff=subprocess.run(['diff','-u',orig,f],capture_output=True)
 assert diff.returncode==1
 (d/(f.name+'.diff')).write_bytes(diff.stdout)
files=q.tree_files(scratch)
assert set(files)=={host,ui}
m={k:prior[k] for k in ['origin','schema']}
m['files']={**prior['files'],**files}
m['snapshot_id']=hashlib.sha256(q.canonical(m)).hexdigest()
q.write_json(d/'manifest-focus.json',m)
passed={k for path in ['history','after','guest','plus','plus/edge'] for k,v in q.read_json(root/path/'cases.json').items() if v=='Passed'}
methods=re.findall(r'func (testFocus\w+)\(',extra.decode())
tests=['CuePhysUITests/CueLanguageUITests/'+n for n in methods]
assert len(tests)==len(set(tests))==6 and len(passed)==85 and set(tests).isdisjoint(passed)
assert all(u.read_text().count('func '+n+'(')==1 for n in methods)
(d/'selectors-focus').write_text('\n'.join(tests)+'\n')
print(m['snapshot_id'],len(m['files']),len(tests),'selected',len(passed),'previous passes excluded',methods)

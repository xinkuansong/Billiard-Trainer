"""Only correct the failed menu probe, with all production and fixture inputs held fixed."""
from pathlib import Path
import sys,hashlib,json,subprocess
sys.path.insert(0,'scripts')
import mac_mini_queue as q
d=Path('output/product-handbook/tech12/focus')
p=d/'rack';u='CuePhysUITests/CueLanguageUITests.swift';h='CuePhys/App/RootView.swift'
m=q.read_json(d/'manifest-focus.json')
assert m.pop('snapshot_id')=='9d886013102795ebb6abaa59b6edbd6001a328fe46f55f9fc688e1c7a2c71e7b'
cases=q.read_json(d/'cases.json')
only='CuePhysUITests/CueLanguageUITests/testFocusMultiRack'
assert cases[only]=='Failed' and [x for x in cases if cases[x]!='Passed']==[only]
for name in (h,u):
 src=d/'delta'/name
 assert q.digest(src)==m['files'][name]['sha256']
 f=p/'delta'/name
 f.parent.mkdir(parents=True,exist_ok=True)
 text=src.read_text()
 if name==u:
  i=text.index('        // The camera action closes the menu.')
  j=text.index('        let change = revealTableMenuItem',i)
  text=text[:i]+'''        // The view segment leaves the root menu mounted. Scroll it to the offscreen row.
        XCTAssertNotNil(switched["view"])
        XCTAssertNotEqual(first["view"] as? NSObject, switched["view"] as? NSObject)
        let scroll = app.scrollViews["dailyClearance.menuScroll"].firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 8))
'''+text[j:]
  text=text.replace('"focus-rack-reopened"', '"focus-rack-visible"')
 f.write_text(text)
 m['files'][name]['sha256']=q.digest(f)
subprocess.run(['xcrun','swiftc','-frontend','-parse',p/'delta'/u],check=True)
delta=subprocess.run(['diff','-u',d/'delta'/u,p/'delta'/u],capture_output=True)
assert delta.returncode==1
(p/'menu.diff').write_bytes(delta.stdout)
m['snapshot_id']=hashlib.sha256(q.canonical(m)).hexdigest()
q.write_json(p/'manifest-rack.json',m)
(p/'selectors-rack').write_text(only+'\n')
(p/'observe.py').write_text((d/'observe.py').read_text().replace('handbook-tech12-1222-focus','handbook-tech12-1222-rack'))
print(m['snapshot_id'],only)

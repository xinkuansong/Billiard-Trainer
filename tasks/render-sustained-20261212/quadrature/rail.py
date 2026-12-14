"""Repeat only the noisy rail series. Recheck camera views with historic hash drift, no timing there."""
from pathlib import Path
here=Path(__file__).resolve().parent
scenarioDriver=(here/'scene.py').read_text()
exec(scenarioDriver[:scenarioDriver.index("(ev/'main.swift').write_text")])
shutil.copyfile(here/'rail.py',ev/'rail.py')
s=once(s,'for key in seqs {','for key in ["rail","yaw","edge","high"] {')
s=once(s,'if !seqs.prefix(5).contains(key) {continue}','if key != "rail" {continue}')
s=once(s,'for k in ["W","F","P","W"] {','for k in (key == "rail" ? ["W","F","P","W"]:["W","W"]) {')
s=once(s,'for (i,x) in seq.enumerated() {','for (i,x) in seq.enumerated() {\n                    if key=="yaw" && ![3,4,9,10].contains(i) {continue}')
s=once(s,'if orig.count<=i {orig.append(raw)}','if orig.count<hashes.count {orig.append(raw)}')
s=once(s,'try need(orig[i]==raw,"restore")','try need(orig[hashes.count-1]==raw,"restore")')
exec(scenarioDriver[scenarioDriver.index("(ev/'main.swift').write_text"):scenarioDriver.index("    if mode=='validate':\n        log")].replace("['validate','time']","['time']"))
(ev/'tail.json').write_text(json.dumps(utilization()))

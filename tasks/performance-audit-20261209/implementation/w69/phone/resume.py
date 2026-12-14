"""Continue only our signed installation after a no-shot preflight. Never install a second time."""
import sys
from pathlib import Path
source=(Path(__file__).parent/'device.py').read_text()
exec(source[:source.index("ev.mkdir(exist_ok=True)")])
assert read(ev/'retained.json')['sha']==sha(prod/'CuePhys') and bid not in (ev/'before.txt').read_text()
assert 'bundleID: '+bid in (ev/'install.log').read_text()
after=(ev/'installed.txt').read_text()
assert inventorySet(inventory('current-'+sys.argv[2]+'.txt'))==inventorySet(after)
for part in ev.iterdir():
    if (part/'launch.json').is_file():pids.append(read(part/'launch.json')['result']['process']['processIdentifier'])
exec(source[source.index('def launch(tag):'):source.index("a=launch('A1')")])
if sys.argv[2]=='hand':
    assert read(ev/'A1/state.json')['status']=='invalid start'
    m=launch('manual')
    print(m['status'],str({k:m['samples'][0][k] for k in ('first','active','thermal','lowPower','charging','level','brightness','target','velocity','rate')}))

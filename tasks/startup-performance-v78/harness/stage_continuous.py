#!/usr/bin/env python3
"""Copy frozen synthetic stores only into the isolated native app, under a lease."""
from pathlib import Path
import argparse, json, os, plistlib, shutil

p = argparse.ArgumentParser()
p.add_argument('--container', required=True)
a = p.parse_args()
assert os.environ.get('QIUJI_SIMULATOR_UDID'), 'Use simulator_lifecycle.py run'
root = Path(__file__).resolve().parents[3]
run = json.loads((root/'tasks/startup-performance-v78/run.json').read_text())
evidence = Path(run['evidence'])
container = Path(a.container).resolve()
metadata = plistlib.loads((container/'.com.apple.mobile_container_manager.metadata.plist').read_bytes())
assert metadata['MCMMetadataIdentifier'] == 'com.youbilliards.cuephys.v78native'
assert os.environ['QIUJI_SIMULATOR_UDID'] in str(container)
source = evidence/'w4-frozen-L3-ready'
remote = evidence/'w4-frozen-D2'
assert (source/'v78-read-audit.json').exists()
assert json.loads((source/'v78-read-audit.json').read_text())['passed']
destinations = []
for mode in ['restore', 'control']:
    dest = container/'Documents/v76'/f'v9-v78-w4-live-{mode}-32850'
    assert not dest.exists(), 'Never overwrite a prior test result'
    shutil.copytree(source, dest)
    shutil.copytree(remote, dest/'remote')
    destinations.append(str(dest))
(evidence/'w4-live-staged.json').write_text(json.dumps({
    'source': str(source), 'remote': str(remote), 'destinations': destinations,
    'scope': 'isolated synthetic app only; no phone or production app data'
}, indent=2))
print(json.dumps(destinations))

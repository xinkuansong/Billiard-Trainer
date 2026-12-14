#!/usr/bin/env python3
"""Stage fresh native profiles from the audited synthetic frozen store, under lease."""
from pathlib import Path
import argparse, json, os, plistlib, subprocess

parser = argparse.ArgumentParser()
parser.add_argument('--tag', required=True)
args = parser.parse_args()
assert args.tag.replace('-', '').isalnum()
root = Path(__file__).resolve().parents[3]
run = json.loads((root/'tasks/startup-performance-v78/run.json').read_text())
evidence = Path(run['evidence'])
udid = os.environ['QIUJI_SIMULATOR_UDID']
base = Path.home()/'Library/Developer/CoreSimulator/Devices'/udid/'data/Containers/Data/Application'
matches = [p.parent for p in base.glob('*/.com.apple.mobile_container_manager.metadata.plist')
           if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier') == 'com.youbilliards.cuephys.v78native']
assert len(matches) == 1
source = evidence/'r2-frozen-L3-cleaned'
audit = json.loads((source/'replay-audit.json').read_text())
assert audit['rawIntegrityPassed'] and audit['summaryCount'] == 32_850
receipt = evidence/('w4-live-staged-' + args.tag + '.json')
assert not receipt.exists()
destinations = []
for mode in ['control', 'restore']:
    dest = matches[0]/'Documents/v76'/('v9-v78-' + args.tag + '-live-' + mode + '-32850')
    assert not dest.exists(), 'Preserve prior runs and partial failures'
    subprocess.run(['cp', '-cR', str(source), str(dest)], check=True)
    subprocess.run(['cp', '-cR', str(evidence/'w4-frozen-D2'), str(dest/'remote')], check=True)
    destinations.append(str(dest))
receipt.write_text(json.dumps({'source': str(source), 'destinations': destinations, 'udid': udid,
                              'rawIntegrityPassed': True, 'statisticsEqual': audit['statisticsEqual'],
                              'scope': 'isolated synthetic profiles only'}, indent=2))
print(receipt)

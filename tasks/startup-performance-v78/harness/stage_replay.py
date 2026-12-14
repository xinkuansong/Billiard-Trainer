#!/usr/bin/env python3
"""Clone the frozen synthetic L3 DB only into the isolated unit-test app."""
from pathlib import Path
import argparse, json, os, plistlib, subprocess, hashlib

parser = argparse.ArgumentParser()
parser.add_argument('--archive-existing', help='Explicit evidence suffix for preserving a previous run')
parser.add_argument('--receipt-name', help='Separate device/run receipt without overwriting evidence')
args = parser.parse_args()

root = Path(__file__).resolve().parents[3]
run = json.loads((root/'tasks/startup-performance-v78/run.json').read_text())
udid = os.environ['QIUJI_SIMULATOR_UDID']
bundle = 'com.youbilliards.cuephys.v78tests'
data_root = Path.home()/'Library/Developer/CoreSimulator/Devices'/udid/'data/Containers/Data/Application'
matches = [p.parent for p in data_root.glob('*/.com.apple.mobile_container_manager.metadata.plist')
           if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier') == bundle]
assert len(matches) == 1, 'Require exactly one verified existing test-app container'
container = matches[0]
metadata = plistlib.loads((container/'.com.apple.mobile_container_manager.metadata.plist').read_bytes())
assert metadata['MCMMetadataIdentifier'] == bundle and udid in str(container)
source = Path(run['evidence'])/'w4-frozen-L3-ready'
assert json.loads((source/'v78-read-audit.json').read_text())['passed']
receipt_name = 'r2-L3-staged' + ('-after-' + args.archive_existing if args.archive_existing else '') + '.json'
if args.receipt_name:
    assert args.receipt_name.replace('-', '').isalnum()
    receipt_name=args.receipt_name+'.json'
assert not (Path(run['evidence'])/receipt_name).exists()
dest = container/'Documents/v78-r2-L3'
if args.archive_existing:
    assert args.archive_existing.replace('-', '').isalnum()
    previous = json.loads((dest/'staged.json').read_text())
    assert previous['scope'] == 'isolated synthetic data only'
    archived = dest.with_name(dest.name + '-' + args.archive_existing)
    assert not archived.exists()
    dest.rename(archived)
    (Path(run['evidence'])/('r2-L3-archived-' + args.archive_existing + '.json')).write_text(json.dumps({
        'oldPath':str(dest),'preservedPath':str(archived),'previousReceipt':previous}, indent=2))
assert not dest.exists(), 'Never overwrite an earlier staged input or evidence'
identity = {}
for name in ['default.store','default.store-wal','default.store-shm']:
    p = source/name
    if p.exists(): identity[name] = hashlib.file_digest(p.open('rb'),'sha256').hexdigest()
for kind in ['original','working']:
    d = dest/kind; d.mkdir(parents=True)
    for name in identity:
        subprocess.run(['cp','-c',str(source/name),str(d/name)],check=True)
receipt = {'source':str(source),'destination':str(dest),'sha256':identity,'scope':'isolated synthetic data only'}
(dest/'staged.json').write_text(json.dumps(receipt,indent=2))
(Path(run['evidence'])/receipt_name).write_text(json.dumps(receipt,indent=2))
print(json.dumps(receipt,indent=2))

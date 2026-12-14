#!/usr/bin/env python3
"""Reclaim only explicitly completed synthetic profiles, under the device lease."""
from pathlib import Path
import hashlib
import json
import os
import plistlib
import shutil
import subprocess

root = Path(__file__).resolve().parents[3]
run = json.loads((root / 'tasks/startup-performance-v78/run.json').read_text())
udid = os.environ['QIUJI_SIMULATOR_UDID']
assert udid == 'AE86244C-EE61-4585-882F-E39B892214DB'
devices = json.loads(subprocess.check_output(['xcrun', 'simctl', 'list', 'devices', '--json'], text=True))
device = next(d for values in devices['devices'].values() for d in values if d['udid'] == udid)
assert device['state'] == 'Shutdown', 'Do not touch an active app fixture'
base = Path.home() / 'Library/Developer/CoreSimulator/Devices' / udid / 'data/Containers/Data/Application'
containers = [p.parent for p in base.glob('*/.com.apple.mobile_container_manager.metadata.plist')
              if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier') == 'com.youbilliards.cuephys.v78native']
assert len(containers) == 1
selected = ['v9-v78-r2-live-control-32850', 'v9-v78-indexed01-live-restore-32850',
            'v9-v78-prepared01-live-restore-32850', 'v9-v78-delete01-live-control-32850',
            'v9-v78-delete01-live-restore-32850']
out = Path(run['evidence']) / 'w4-reclaimed-completed-profiles01'
out.mkdir(exist_ok=False)
manifest = {'scope': 'completed synthetic native profiles only; failed profiles, latest foreground02, frozen inputs and real app data retained',
            'udid': udid, 'freeBefore': shutil.disk_usage(root).free, 'profiles': []}
for name in selected:
    path = containers[0] / 'Documents/v76' / name
    assert path.is_dir() and not path.is_symlink()
    report = json.loads((path / 'v78-continuous.json').read_text())
    assert report['passed'] and report['originalBusinessRowsChecked'] == 183776 and report['seconds'] >= 595
    files = {}
    for p in path.rglob('*'):
        assert not p.is_symlink()
        if p.is_file():
            digest = hashlib.sha256()
            with p.open('rb') as f:
                while block := f.read(1024 * 1024): digest.update(block)
            files[str(p.relative_to(path))] = {'bytes': p.stat().st_size, 'sha256': digest.hexdigest()}
    item = {'name': name, 'path': str(path), 'report': report, 'files': files, 'removed': False}
    manifest['profiles'].append(item)
    (out / 'manifest.json').write_text(json.dumps(manifest, indent=2))
    shutil.rmtree(path)
    item['removed'] = True
    (out / 'manifest.json').write_text(json.dumps(manifest, indent=2))
manifest['freeAfter'] = shutil.disk_usage(root).free
(out / 'manifest.json').write_text(json.dumps(manifest, indent=2))
print(json.dumps({'removedProfiles': len(selected), 'freeBefore': manifest['freeBefore'], 'freeAfter': manifest['freeAfter'], 'manifest': str(out / 'manifest.json')}))

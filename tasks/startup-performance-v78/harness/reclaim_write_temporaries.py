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
              if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier') == 'com.youbilliards.cuephys.v78tests']
assert len(containers) == 1
selected = ['v78-write-DB3ACA10-B53F-4AD7-9675-98C02D681C3A', 'v78-write-DC17C92A-05E0-445A-BFA8-329259315CF1',
            'v78-write-1373C179-A8C8-4612-B904-9865BAF8E7A5', 'v78-write-4418D12E-8B7A-4A19-BE03-995AD3A2B34E',
            'v78-write-2C3DC1CA-00C1-4BD0-B1E3-C7F6EF06513F', 'v78-write-6530D08E-7CBF-4ECA-A08F-16192E07D15A']
out = Path(run['evidence']) / 'w4-reclaimed-write-temporaries01'
out.mkdir(exist_ok=False)
manifest = {'scope': 'completed isolated write benchmark temporaries only; all reports and file hashes retained; frozen inputs, latest foreground benchmark, failed profiles and real app data retained',
            'udid': udid, 'freeBefore': shutil.disk_usage(root).free, 'profiles': []}
for name in selected:
    path = containers[0] / 'tmp' / name
    assert path.is_dir() and not path.is_symlink()
    report = json.loads((path / 'result.json').read_text())
    assert report['passed'] and report['records'] == 32850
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

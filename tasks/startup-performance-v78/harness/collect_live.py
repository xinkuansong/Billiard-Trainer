#!/usr/bin/env python3
"""Collect a completed native continuous run without changing simulator state."""
from pathlib import Path
import argparse
import json
import math
import plistlib
import shutil
import statistics

parser = argparse.ArgumentParser()
parser.add_argument('--run', required=True)
parser.add_argument('--tag', required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[3]
run = json.loads((root / 'tasks/startup-performance-v78/run.json').read_text())
evidence = Path(run['evidence']) / args.run
summary = json.loads((evidence / 'summary.json').read_text())
assert summary['result'] == 'Passed' and summary['totalTestCount'] == 2
udid = json.loads((evidence / 'result.json').read_text())['udid']
base = Path.home() / 'Library/Developer/CoreSimulator/Devices' / udid / 'data/Containers/Data/Application'
containers = [p.parent for p in base.glob('*/.com.apple.mobile_container_manager.metadata.plist')
              if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier') == 'com.youbilliards.cuephys.v78native']
assert len(containers) == 1

def distribution(values):
    ordered = sorted(values)
    return {'n': len(ordered), 'median': statistics.median(ordered),
            'p95': ordered[math.ceil(len(ordered) * .95) - 1], 'max': max(ordered)}

reports = {}
for mode in ['control', 'restore']:
    path = containers[0] / 'Documents/v76' / ('v9-v78-' + args.tag + '-live-' + mode + '-32850') / 'v78-continuous.json'
    value = json.loads(path.read_text())
    assert value['passed'] and value['originalBusinessRowsChecked'] == 183776
    assert value['seconds'] >= 595
    assert path.stat().st_mtime >= (evidence / 'command.json').stat().st_mtime
    target = evidence / (mode + '-report.json')
    assert not target.exists(), 'Preserve previous collection'
    shutil.copy2(path, target)
    record = {key: distribution(value[key]) for key in ['mainSynchronousWriteMS', 'repositorySaveWallMS']}
    if 'production completion/score/delete APIs' in value['scope']:
        # The frozen diagnostic loop appends completion, score edit, then a
        # deletion every fifth round. Keep the original mixed series intact.
        values = iter(value['repositorySaveWallMS'])
        operations = {'completion': [], 'scoreEdit': [], 'delete': []}
        for index in range(value['localOperations']):
            operations['completion'].append(next(values))
            operations['scoreEdit'].append(next(values))
            if index % 5 == 4:
                operations['delete'].append(next(values))
        assert next(values, None) is None, 'Operation stream differs from the frozen workload'
        record['saveByOperation'] = {key: distribution(samples) for key, samples in operations.items() if samples}
        record['operationAssignment'] = 'Derived from the frozen loop append order; original mixed samples retained'
    if 'mainTimingSections' in value:
        record['sections'] = {key: distribution(values) for key, values in value['mainTimingSections'].items() if values}
        production = [sample for key, values in value['mainTimingSections'].items() if key != 'diagnostic-lookup' for sample in values]
        record['productionInstrumentedMain'] = distribution(production)
    record.update({key: value[key] for key in ['seconds', 'localOperations', 'localSurvivors', 'originalBusinessRowsChecked', 'restoreRounds', 'scope']})
    record['memoryFirstLast'] = [value['memory'][0], value['memory'][-1]]
    reports[mode] = record
(evidence / 'percentiles.json').write_text(json.dumps(reports, indent=2))
print(json.dumps(reports, indent=2))

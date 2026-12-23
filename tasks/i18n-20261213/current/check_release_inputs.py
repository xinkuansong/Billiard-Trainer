"""Compare a staged build with a sealed simulator source before adding local configuration."""
import argparse
from collections import Counter
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'scripts'))
import mac_mini_queue as queue

SWIFT_ROOTS = ('CuePhys', 'CuePhysLiveActivity', 'Packages', 'CuePhysTests', 'CuePhysUITests')


def verify(staged, bundle):
    manifest = queue.verify(bundle)
    expected = manifest['files']
    if not staged.is_dir() or staged.is_symlink() or (staged / 'Config/Secrets.xcconfig').exists():
        raise ValueError('Expected an isolated source tree before local configuration')
    actual = queue.tree_files(staged)
    if actual != expected:
        changed = sorted(name for name in actual.keys() | expected.keys() if actual.get(name) != expected.get(name))
        raise ValueError(f'Build input mismatch ({len(changed)}): {changed[:5]}')
    swift = {name: entry['sha256'] for name, entry in actual.items()
             if name.endswith('.swift') and name.partition('/')[0] in SWIFT_ROOTS}
    counts = Counter(name.partition('/')[0] for name in swift)
    if set(counts) != set(SWIFT_ROOTS):
        raise ValueError('Missing Swift source group')
    return dict(snapshot=manifest['snapshot_id'], files=len(actual), groups=counts, swift=swift)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('staged', type=Path)
    parser.add_argument('bundle', type=Path)
    args = parser.parse_args()
    print(json.dumps(verify(args.staged, args.bundle), sort_keys=True, indent=2))

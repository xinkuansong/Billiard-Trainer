"""Compare the executed UI methods with the frozen task and the old failure set."""
from collections import Counter
import json
from hashlib import sha256
import sys
from pathlib import Path

base = Path('output/product-handbook/resolution/w572')
old = Path('output/i18n-20261213/wave14/review-zdit')
current = base/'remote-zdiv/evidence'

def read(path):
    return json.loads(path.read_bytes())

def methods(nodes):
    for node in nodes:
        if node.get('nodeType')=='Test Case':
            yield node['nodeIdentifier'].removesuffix('()'), node['result']
        yield from methods(node.get('children', []))

def check(folder):
    r = read(folder/('tests.json' if folder==old else 'test-details.json'))
    assert len(r['devices']) == 1
    dev = r['devices'][0]
    print([dev[k] for k in ('modelName','osVersion','platform','osBuildNumber')])
    assert (dev['modelName'],dev['osVersion'],dev['platform']) == ('iPhone 16','26.2','iOS Simulator')
    return list(methods(r['testNodes']))

before = check(old)
after = check(current)
targets = [x.split('/',1)[1] for x in (base/'selectors-zdiv').read_text().splitlines() if x]
assert len(set(targets)) == len(targets) == 12
assert Counter(x for x,y in after)==Counter(targets)
assert all(v=='Passed' for _,v in after)
failures = {x for x,y in before if y=='Failed'}
assert len(failures)==3 and failures<=set(targets)
assert all('testSpatialLanguage' in x for x in failures)
print('previous',Counter(v for _,v in before),'current',Counter(v for _,v in after))
assert read(current/'snapshot-manifest.json')==read(base/'manifest-zdiv.json')
print('frozen inputs',len(read(current/'snapshot-manifest.json')['files']))
print('previous failures passed',sorted(failures))
fingerprints = [json.loads(x) for x in (base/'bundle-fingerprints.jsonl').read_text().splitlines()]
assert len(fingerprints)==4 and fingerprints[-1]['state']=='succeeded'
x,y=fingerprints[1:3]
assert all(x.get(k) and x[k]==y[k] for k in ('sha256','count','executables'))
print('app and extension matched',x['count'],x['sha256'])
assert read(current.parent/'fetch-verification.json')['verified']
print('verified download',len(read(current/'evidence-sha256.json')))

hashes=read(current/'evidence-sha256.json')
assert all(sha256((current/p).read_bytes()).hexdigest()==h for p,h in hashes.items())
print('verified all evidence bytes',len(hashes))

# The retake repeats only the statistics methods, after scrolling the selected row.
if __name__ == '__main__' and sys.argv[1:] == ['--retake']:
    root = base/'zdiw'
    folder = root/'remote-zdiw/evidence'
    changed = 'CuePhysUITests/CueLanguageUITests.swift'
    refs = read(base/'manifest-zdiv.json')['files']
    new = read(root/'manifest-zdiw.json')
    assert read(folder/'snapshot-manifest.json') == new
    assert refs.keys() == new['files'].keys()
    assert [key for key in refs if refs[key]!=new['files'][key]] == [changed]
    assert sha256(Path(changed).read_bytes()).hexdigest()==new['files'][changed]['sha256']
    print('retake, changed only',changed)
    expected = [x.split('/',1)[1] for x in (root/'selectors-zdiw').read_text().splitlines() if x]
    assert set(expected)=={x for x in targets if 'testAngleStatistics' in x}
    assert len(expected) == len(set(expected)) == 3
    results = check(folder)
    assert Counter(results)==Counter((x,'Passed') for x in expected)
    print('retake',results)
    retake = [json.loads(x) for x in (root/'bundle-fingerprints.jsonl').read_text().splitlines()]
    assert len(retake)==4 and retake[-1]['state']=='succeeded'
    start,finish = retake[1:3]
    assert all(start[k] and start[k]==finish[k] for k in ('sha256','count','executables'))
    print('retake app and extension matched', start['count'],start['sha256'])
    assert read(folder.parent/'fetch-verification.json')['verified']
    receipts = read(folder/'evidence-sha256.json')
    assert receipts and all(sha256((folder/p).read_bytes()).hexdigest()==h for p,h in receipts.items())
    print('verified retake evidence bytes',len(receipts))

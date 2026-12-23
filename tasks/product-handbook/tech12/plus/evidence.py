"""Check the returned state and show how far the two catalogue samples reach."""
from pathlib import Path
import hashlib,json,re,sys,collections
n=Path(__file__).parent
root=Path('output/product-handbook/tech12/plus')
def read(p):return json.loads(p.read_bytes())
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def batch(o,key):
    j=read(o/('remote-'+key)/'job.json')
    r=o/('review-'+key)
    ev=o/('remote-'+key)/'evidence'
    frames=read(r/'frames.json')
    h=read(ev/'evidence-sha256.json')
    assert read(o/('remote-'+key)/'fetch-verification.json')['verified']
    assert read(o/('remote-'+key)/'cleanup-response.json')['acknowledged']
    assert all(digest(ev/k)==v for k,v in h.items())
    assert all(digest(r/'all'/t['fn'])==t['sha'] for t in frames)
    a=[json.loads(x) for x in (o/'bundle-fingerprints.jsonl').read_text().splitlines()]
    assert a[1]['sha256']==a[2]['sha256'] and a[1]['count']==a[2]['count']
    print(j['sequence'],j['state'],len(h),'digests',a[1]['count'],a[1]['sha256'])
    print('cases',collections.Counter(read(o/'cases.json').values()))
    images=[t for t in frames if t['fn'].endswith('.png')]
    trees={(t['method'],t['name'][:-5]):(r/'all'/t['fn']).read_text() for t in frames if t['name'].endswith('-tree')}
    assert all((t['method'],t['name']) in trees for t in images)
    print(len(images),'paired screens')
    return {k:v for (_,k),v in trees.items()}
ax=batch(root,'plus')
frozen=read(root/'current-files.json')
def check(p):
    assert frozen[str(p)]['sha256']==digest(p)
    return p
for name in ['SubscriptionView','SubscriptionStatusView','ProOffer']:
    check(Path('CuePhys/Features/Profile/Views')/(name+'.swift'))
names={read(p)['nameZh']:read(p)['id'] for p in Path('CuePhys/Resources/Drills').glob('*/drill*.json') if read(check(p)).get('isPremium')}
assert len(names)==30
allrows={}
for group in ['plans','tools','drills']:
    def items(role):
        labels=[]
        for suffix in ['','-more']:
            page=ax[role+'-'+group+suffix].split('subscription.catalog.done')[-1]
            labels.extend([x for x in re.findall("label: '([^']*)'",page) if x not in ['完成','CuePhys'] and '滚动条' not in x])
        return list(dict.fromkeys(labels))
    rows=items('member')
    assert rows==items('offer')
    allrows[group]=rows
    print(group,'same ordered sample',len(rows) if group!='tools' else len(rows)//2)
    if group=='drills':
        print('outside AX sample',sorted(set(names)-set(rows)))
        print('titles different from JSON',sorted(set(rows)-set(names)))
(n/'paired-benefits.json').write_text(json.dumps(dict(rows=allrows,source=names),indent=2,ensure_ascii=False)+'\n')
lines=(root/'remote-plus/evidence/tests.log').read_text().splitlines()
for key in ['aimPointTraining','angleTraining','multiBall','separation','twoBall','threeBall']:
    headers=[i for i,s in enumerate(lines) if re.match('^BOOK-(RETURN|SWITCH) '+key+' ',s)]
    assert len(headers)==3
    records=[]
    for i in headers:
        end=next(j for j in range(i+1,len(lines)) if lines[j]=='}')
        for block in '\n'.join(lines[i+1:end]).split('} {'):
            records.append(dict(re.findall('^    (phase|view|quota|used|attempts|answers|question|session|number|remaining|scoreCount) = (.*?);',block,re.M)))
    assert [r.pop('view') for r in records]==['2D','2D','3D','2D']
    assert all(r==records[0] for r in records)
    print(key,[i+1 for i in headers],{k:v for k,v in records[0].items() if k not in ('question','session')})
if '--edge' in sys.argv:
    other=root/'edge'
    ax=batch(other,'edge')
    x,y=[read(d/('manifest-'+k+'.json'))['files'] for d,k in [(root,'plus'),(other,'edge')]]
    assert x.keys()==y.keys() and [k for k in x if x[k]!=y[k]]==['CuePhysUITests/CueLanguageUITests.swift']
    previous={t for d in [root,root.parent/'history',root.parent/'after',root.parent/'guest'] for t,v in read(d/'cases.json').items() if v=='Passed'}
    assert not previous.intersection(read(other/'cases.json'))
    print('prior unique passes excluded',len(previous),'fixed identical files',len(x)-1)

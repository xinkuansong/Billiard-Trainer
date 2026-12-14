"""Offline evidence, model and timing verification. Run from the repository root."""
from pathlib import Path
from analysis import kernel,read,zones,np,json
from variants import routes
from regions import regions
from hashlib import sha256
import static,scalar
here=Path(__file__).resolve().parent
if not __debug__:raise RuntimeError('requires assertions')
book={}
def evidence(label,uid,files=(),success=True):
    root=Path('output/local-test-runs')/uid
    meta=read(root/'run.json');ev=root/'evidence'
    assert (meta['exit_code']==0)==success and meta['state']=='reclaimed'
    for name,digest in meta['evidence_sha256'].items():
        assert sha256((ev/name).read_bytes()).hexdigest()==digest
    for name in files:assert (ev/name).read_bytes()==(here/name).read_bytes()
    book[label]=dict(id=uid,files=len(meta['evidence_sha256']),exit=meta['exit_code'])
    return ev
def save(name,data):
    (here/(name+'.json')).write_text(json.dumps(data,indent=2,allow_nan=False,ensure_ascii=False)+'\n')
files=['variants.py','run.py','probe.swift','PLAN.md']
prior=evidence('prior','2abf29c5926d49dda7a91b733d30e4a4')
evidence('pathError','766c7252e18c4dd3932813d7ed32666a',success=False)
main=evidence('main','06ebad01b5b54e38beae1e21538cded0',files)
z=evidence('zones','707ead91ecee49b39faefde255452623',files+['REGIONS.md','regions.py'])
src=(prior/'forward.metal').read_text()
poses=['base','turn','low','high','rack']
results={};meta={};frames=0
for ev,name,code in [(main,'cost',routes(src)),(z,'region',regions(src))]:
    for arm,msl in code.items():
        assert (ev/(arm+'.metal')).read_text()==msl
    log=(ev/'validate.log').read_text().lower()
    assert 'validation enabled' in log and 'error:' not in log
    assert all(n==0 and v<450 for v,n in read(ev/'cpu.json')[-4:-1])
    assert read(ev/'base-validate.json')['images']==read(ev/'base-time.json')['images']
    cases={}
    for k in poses:
        trace=read(ev/(k+'-time.json'))
        assert trace['device']=='Apple M5 Pro' and trace['active']==(16 if k=='rack' else 5)
        assert set(row['thermal'] for row in trace['rows'])=={0}
        frames+=sum(len(x['gpu']) for x in trace['rows'])
        assert trace['balls']==read(main/(k+'-time.json'))['balls']
        img=trace['images']
        assert set(img)==set(code)|({'empty'} if ev==main else set())
        assert img['f15']==read(main/(k+'-time.json'))['images']['f15']
        if k!='rack':
            assert img['f15']==read(prior/'time-images.json')[k]['metal']
            assert trace['balls']==sha256((ev/'balls.bin').read_bytes()).hexdigest()
        assert (ev/(k+'-zones.npz')).read_bytes()==(main/(k+'-zones.npz')).read_bytes()
        assert read(ev/'images.json')[k]['peak']<=(0.00025 if ev==main else 0)
        t=kernel(k,ev);alt=kernel(k,ev,np.median)
        t['medianSensitivity']=dict(base=alt['base'],share=alt['share'])
        cases[k]=t
        if ev==main:meta[k]=zones(ev,k)
        print(name,k,round(t['base'],4),np.round(list(t['share'].values()),4),'med',np.round(list(alt['share'].values()),4))
    results[name]=cases
assert frames==20800 and read(main/'base-time.json')['balls']!=read(main/'rack-time.json')['balls']
assert np.array_equal(*[np.load(main/(k+'-zones.npz'))['counts'][:,:,0] for k in ('base','rack')])
proof=dict(runs=book,frames=frames,coverage=meta,scalarImages=read(main/'images.json'),staticTiles=static.study(main),scalarMath=scalar.study())
save('evidence',proof)
for name,cases in results.items():save(name,cases)
print('OK',frames,book)

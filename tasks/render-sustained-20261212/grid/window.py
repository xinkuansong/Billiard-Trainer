"""Separate active and release GPU work in W41 or W42 native traces, without rerunning it."""
from pathlib import Path
import hashlib, json, sys
if not __debug__:raise RuntimeError("checks disabled")
here=Path(__file__).resolve().parent
prior=here.parents[1]/'performance-audit-20261209/implementation/w41/native/T1.json'
if sys.argv[1:]==['w42']:
    out=here.parent/'share/w42.json'
    other=Path('output/local-test-runs/e31b14c725de4528b5cbc0610c88a097')
    hashes=json.loads((other/'run.json').read_bytes())['evidence_sha256']
    def checked(name):
        b=(other/'evidence'/name).read_bytes()
        assert hashlib.sha256(b).hexdigest()==hashes[name]
        return b
    manifest=dict(run=other.name,status=json.loads(checked('T1/done.json')),sha256=hashes)
    assert json.loads(checked('T1/started.json'))['pid']==manifest['status']['pid']
    assert b'metal.framebufferOnly=true' in checked('Surface.swift')
else:
    assert not sys.argv[1:]
    out=here/'window.json'
    manifest=json.loads(prior.read_bytes())
root=Path('output/local-test-runs')/manifest['run']
run=json.loads((root/'run.json').read_bytes())
assert run['exit_code']==0 and manifest['status']['status']=='complete'
raw=(root/'evidence/T1/motion.json').read_bytes()
digest=hashlib.sha256(raw).hexdigest()
assert run['evidence_sha256']['T1/motion.json']==digest==manifest['sha256']['T1/motion.json']
events=json.loads(raw)['events']
def get(kind):
    return sorted([e for e in events if e['k']==kind],key=lambda e:e['t'])
def by(kind,field='seq'):
    entries=get(kind)
    keyed={r[field]:r for r in entries}
    assert len(entries)==len(keyed)
    return keyed
def one(seq):
    v,=seq
    return v
release=one(get('release'))['t']
final=one(get('after'))
assert final['surface38'] and final['first'] and final['balls']==5 and not final['pending']
assert max(z['t'] for z in get('input'))<release
receipt=max(z['received'] for z in get('solve'))
assert receipt>release
snapshot=get('will')
cmd,issued,gpu,on=by('submit'),by('issued'),by('gpu'),by('on','j')
assert cmd.keys()==issued.keys()==gpu.keys()==on.keys() and len(cmd)==len(snapshot)
frames=[]
def ms(t):return 1000*(t-release)
for j,r in sorted(cmd.items()):
    sample=one(w for w in snapshot if r['start']<=w['t']<=r['encoded'])
    g=gpu[j]
    assert g['end']>g['t'] and g['status']==4 and not g['error']
    assert issued[j]['t']==r['issued'] and issued[j]['t']<=sample['t']
    frames.append(dict(id=j,issue=ms(r['issued']),sample=ms(sample['t']),pose=sample['pose'],
                       start=ms(g['t']),end=ms(g['end']),shown=ms(on[j]['t']) if on[j]['t']>0 else None))
assert [f['sample'] for f in frames]==list(map(lambda w:ms(w['t']),snapshot))
def summarize(rows):
    return dict(frames=len(rows),poseCount=len({tuple(r['pose']) for r in rows}),
                positiveReceiptCount=sum(r['shown'] is not None for r in rows),
                gpuSpanSumMs=sum(r['end']-r['start'] for r in rows),
                firstIssuedMs=rows[0]['issue'],lastIssuedMs=rows[-1]['issue'])
after=[r for r in frames if r['issue']>=0]
post=[r for r in after if r['issue']>ms(receipt)]
result=dict(run=manifest['run'],sha=digest,inputs=len(get('input')),releaseTime=release,
            finalSolveReceiptMs=ms(receipt),all=summarize(frames),
            beforeRelease=summarize([f for f in frames if f['issue']<0]),
            afterRelease=summarize(after),afterSolveReceipt=summarize(post),
            afterFirstPostSolveFrame=summarize(post[1:]),
            lastInputExact=get('input')[-1]['pose']==final['pose'],
            tailPoseMatchesSettled=sum(r['pose']==final['pose'] for r in post))
print(json.dumps(result,indent=2))
out.write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')

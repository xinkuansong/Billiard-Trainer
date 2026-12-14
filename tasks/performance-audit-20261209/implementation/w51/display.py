"""For direct scanout, identify each surface lifetime using GPU writes, not a reused surface ID alone."""
from pathlib import Path
import sys,json,collections,hashlib,statistics
dst=Path(sys.argv[1])
exec((Path(__file__).parent/'link.py').read_text().split('frames=[]')[0])
paired=json.loads((dst/'joined.json').read_bytes())
assert paired['pid']==pid and paired['raw']==hashlib.sha256(source.read_bytes()).hexdigest()
gpus=collections.defaultdict(list)
bySurface=collections.defaultdict(list)
output=collections.defaultdict(list)
exchanges=collections.defaultdict(list)
ids={c['cmd'] for c in buffers}
for r in rows('metal-gpu-intervals'):
    k=val(r,'cmdbuffer-id')
    if k in ids:gpus[k].append((t(r),end(r),fmt(r,'channel-name')))
for c in buffers:
    g=gpus[c['cmd']]
    if not g:continue
    c['gpuStart']=min(x[0] for x in g)
    c['gpuEnd']=max(x[1] for x in g)
    c['fragmentMS']=sum(1000*(y-x) for x,y,ch in g if ch=='Fragment')
    bySurface[c['surface']].append(c)
for r in rows('displayed-surfaces-interval'):
    stamp=val(r,'start')
    surf=val(r,'surface-id')
    if stamp not in vsync or sum(val(q,'surface-id')==surf for q in swaps[stamp])!=1:continue
    if 'Built-In' in fmt(r,'display-name'): exchanges[surf].append(t(r))
    if fmt(r,'direct-to-display')!='Yes' or '('+str(pid)+')' not in fmt(r,'event-label'):continue
    output[surf].append(t(r))
print('direct surface swaps',sum(map(len,output.values())),file=sys.stderr)
# The compositor dependency graph also includes reused surface reads. Track those
# separately and keep disagreements instead of forcing them to match app receipts.
for f in paired['frames']:
    if 'ready' not in f:continue
    if 'cmd' not in f:continue
    lifetime=sorted(bySurface[f['surface']],key=lambda c:c['gpuEnd'])
    this=next((i for i,c in enumerate(lifetime) if c['cmd']==f['cmd']),None)
    if this is None:continue
    c=lifetime[this]
    f.update({k:c[k] for k in ('gpuStart','gpuEnd','fragmentMS')})
    limit=lifetime[this+1]['gpuEnd'] if this+1<len(lifetime) else float('inf')
    # Separate evidence for the built-in display swap. 'Direct to Display'
    # is not set for every swap. Never infer it from the layer class.
    history=[x for x in exchanges[f['surface']] if c['gpuEnd']<=x<limit]
    if len(history)==1:
        f['swapTime']=history[0]
        f['confirmed']=bool(f.get('receipt') and abs(history[0]-f['receipt'])<.00001)
    visible=[x for x in output[f['surface']] if c['gpuEnd']<=x<limit]
    f['displayCandidates']=len(visible)
    if len(visible)!=1:continue
    f['scan']=visible[0]
    f['matchesApp']=bool(f.get('receipt') and abs(f['scan']-f['receipt'])<.00001)
    f['matchesDependency']=bool(f.get('system') and abs(f['scan']-f['system'])<.00001)
for s in raw['samples']:
    a=s['inputs'][0]['sent']
    g=[r for r in paired['frames'] if r['n']==s['n']]
    print('segment',s['n'],len(g),collections.Counter((r.get('displayCandidates'),r.get('matchesApp')) for r in g),file=sys.stderr)
    print('first',[[round((r[k]-a)*1000,2) if r.get(k) else None for k in ('commit','gpuStart','gpuEnd','scan','receipt')] for r in g[:3]],file=sys.stderr)
    print('steady',[(k,sum(k in r for r in g if r['will']<s['inputs'][-1]['sent']))for k in ('ready','scan','receipt')],file=sys.stderr)
(dst/'display.json').write_text(json.dumps(paired))

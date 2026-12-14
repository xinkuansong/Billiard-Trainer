"""Read frozen inputs and new trace exports by reference, never rewrite a W51 record."""
from pathlib import Path
from xml.etree import ElementTree as et
import json,collections,statistics,sys,bisect,hashlib
base=Path(__file__).resolve().parent
prior=base.parent/'w51'
def read(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def fmt(r,k):return r[k].get('fmt',r[k].text or '')
def val(r,k):
    q=r[k].text
    return int(q) if q else None
def group(rows,key):
    d=collections.defaultdict(list)
    for r in rows:d[val(r,key)].append(r)
    return d
def xml(f):
    tree=et.parse(f)
    cache={r.get('id'):r for r in tree.iter() if r.get('id')}
    cols=[c.text for c in tree.find('.//schema').findall('col/mnemonic')]
    for row in tree.iter('row'):
        yield dict(zip(cols,[cache[v.get('ref')] if v.get('ref') else v for v in row]))
class Trace:
    def __init__(self,p,q,mode,*,trial=False):
        self.old=Path(p)/mode
        self.dst=Path(q)/mode
        self.mode=mode
        self.d=read(self.old/'display.json')
        self.e=read(self.old/'state.json')
        self.n=self.e['pid']
        self.files={}
        self.baseline={} if trial else read(prior/'identity.json')['raw']
        self.fixed=None if trial else read(prior/'gaps.json')[mode]['rows']
        self.check(self.old/'display.json'); self.check(self.old/'state.json')
        assert self.d['pid']==self.n and self.d['raw']==sha(self.old/'state.json')
        self.v=sorted(val(r,'timestamp') for r in self.rows('display-vsyncs-interval'))
        self.swaps={(val(r,'timestamp'),val(r,'surface-id')):r for r in self.rows('display-surface-swap')}
        self.queues={val(r,'swap-id'):val(r,'timestamp')for r in self.rows('display-surface-queue')}
    def check(self,p):
        key=str(p.relative_to(p.parent.parent));identity=sha(p)
        if key in self.baseline:assert self.baseline[key]==identity
        self.files[key]=identity
    def rows(self,name):
        path=self.dst/(name+'.xml')
        if not path.exists():path=self.old/(name+'.xml')
        self.check(path)
        return xml(path)
    def stamp(self,x):return round((x+self.d['offset'])*1e9)
    def frames(self,n):return [r for r in self.d['frames'] if r['n']==n and r.get('confirmed')]
    def points(self):
        byid={(p['n'],p['idx']):p for p in (self.fixed or [])}
        for s in self.e['samples']:
            n=s['n'];frame=self.frames(n)
            for j,f in enumerate(frame):
                k=n,f['idx']
                if j>=3:
                    if self.fixed is not None:
                        if k not in byid:continue
                    else:
                        start=s['inputs'][2]['planned']
                        if not start<=frame[j-1]['swapTime']<f['swapTime']<start+.45:continue
                b=self.stamp(frame[j-1]['swapTime']) if j else self.stamp(s['inputs'][0]['sent'])
                t=self.stamp(f['swapTime'])
                v=self.v[bisect.bisect_right(self.v,b)]
                z=self.swaps[t,f['surface']]
                u=self.queues[val(z,'swap-id')]
                if k in byid:assert abs((t-b)*1.e-6-byid[k]['gap'])<.001
                yield f,s,z,t,u,v,b,'first'+str(j+1) if j<3 else ('long' if t-b>25e6 else 'regular')

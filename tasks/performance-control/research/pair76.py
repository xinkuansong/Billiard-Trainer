"""W76 original event order, first shot only. Never credit a partial run as an ABBA."""
from pathlib import Path
import math,statistics as st,hashlib,sys,json,itertools
if not __debug__:raise RuntimeError('assertions required')
root=Path(__file__).resolve().parents[3]
def read(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def one(p,program):
    b,s=[read(p/(k+'.json')) for k in ('block','state')]
    log=b['inputs']
    start,contact,stop=[q['t'] for q in log[:3]]
    assert [q['action'] for q in log[:3]]==['strike','contact','stop']
    assert start<contact<stop and s['status']=='done' and s['native']
    assert all(s[q]['shas']==[program] and s[q]['eligible23'] for q in ('ready69','final69'))
    assert s['msaa'] and s['size']==[1640,2360] and len(s['keys65'])==16
    extra=[v for v in log[3:] if v['action'] in ('strike','contact','stop')]
    def data(k,key):return sorted((e for e in b['events']if e['event']==k),key=lambda z:z[key])
    w,g,done,sh=data('will','start'),data('get','start'),data('did','start'),data('shown','cb')
    receipt={v['id']:v['time']for v in sh}
    assert len(w)==len(g)==len(done)==len(set(v['id']for v in g))
    assert len(sh)==len(receipt) and receipt.keys()<={v['id']for v in g}
    missing=[(v['id'],v['start']-stop)for v in g if v['id'] not in receipt]
    if missing:assert extra and all(delay>extra[0]['t']-stop for _,delay in missing)
    assert all(i['thread']==j['thread']==k['thread'] and i['end']<=k['start']<=k['end']<=j['start']for i,j,k in zip(w,g,done))
    assert all(v['start']<u['start']for v,u in zip(g,w[1:]))
    shown=[(receipt[j['id']],i)for j,i in zip(g,w)if j['id'] in receipt and receipt[j['id']]>0]
    assert [t for t,_ in shown]==sorted(set(t for t,_ in shown))
    def phase(a,b):
        rows=[(t,i)for t,i in shown if a<=t<b]
        gaps=[(v[0]-u[0])*1000 for u,v in zip(rows,rows[1:])]
        def changed(inds,cue=False):
            return sum((not cue or not i['hidden'] and not j['hidden']) and any(i['poses'][h][12:15]!=j['poses'][h][12:15] for h in inds)
                       for (_,i),(_,j) in zip(rows,rows[1:]))
        club,balls=changed([17],True),changed(range(16))
        return dict(n=len(rows),duration=b-a,fps=len(rows)/(b-a),slow=sum(d>20 for d in gaps),
          share=100*sum(d<=20 for d in gaps)/len(gaps),longestRun=max([len(list(seq)) for status,seq in itertools.groupby(gaps,lambda d:d>20)if status]or[0]),
          p95=sorted(gaps)[math.ceil(.95*len(gaps))-1],maximum=max(gaps),club=club,balls=balls,
          clubHz=club/(b-a),ballsHz=balls/(b-a),msFirst=1000*(rows[0][0]-a))
    return dict(program=program,pid=s['pid'],raw={k:sha(p/(k+'.json'))for k in ('block','state')},
       positive=len(shown),zero=len(sh)-len(shown),missing=missing,extra=[(q['action'],q['t']-stop)for q in extra],
       shot=phase(start,stop),stroke=phase(start,contact),steady=phase(start+.2,contact),
       roll=phase(contact,stop),early=phase(contact,contact+2),after=phase(contact+2,stop),
       oldEarly=phase(contact+.2,contact+2.2)),s
def run(folder,order):
    d={};states=[]
    for tag in order:
        row,s=one(folder/tag,('029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0' if tag[0]=='A' else
            '896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'))
        d[tag]=row;states.append(s)
    assert all(s['samples'][0]['board']==states[0]['samples'][0]['board'] for s in states)
    assert all(s['solved']['direction']==states[0]['solved']['direction'] for s in states)
    assert all(s['samples'][0]['pose']==states[0]['samples'][0]['pose'] for s in states)
    for s in states:
        assert all(x['active'] and x['charging']==1 and x['attached'] and x['thermal']==0 and not x['lowPower'] and x['brightness']==states[0]['samples'][0]['brightness']for x in s['samples'])
    return dict(fullOrderAndNoExtraShot=order==['A1','B1','B2','A2'] and not any(v['extra']for v in d.values()),results=d)
if __name__=='__main__':
    folder,tags=(Path(sys.argv[1]),['A1','B1','B2','A2']) if len(sys.argv)>1 else (root/'output/performance-daily-wave76-20261214/device',['A1','B1'])
    print(json.dumps(run(folder,tags),indent=1,allow_nan=False))

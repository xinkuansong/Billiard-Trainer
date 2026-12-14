"""Link camera inputs to actual receipts. Separate elapsed time before and after GPU completion."""
from pathlib import Path
import sys,json,statistics,hashlib,math,collections
K=Path(__file__).resolve().parent
P=K.parent/'w51'
sys.path.insert(0,str(P))
from events import match
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def ms(a,b):return round(1000*(a-b),5)
def stats(rows,k):
    a=sorted(r[k] for r in rows if r.get(k)!=None)
    if not a:return None
    return dict(n=len(a),min=a[0],med=round(statistics.median(a),4),p95=a[math.ceil(len(a)*.95)-1],max=a[-1])
def summarize(rows):
    return {k:stats(rows,k) for k in ('get','age','wait','enter','postGet','lag','sampleToSubmit','submitToGPU','gpuSpan',
        'toGPUend','callbackLag','postGPU','margin','earlierReceiptLead','inputToSample','inputToPresent','inputAfterRequest','captureGap','gap')}
refs=read(K.parent/'w52/feedback-depth.json')
out={}
recs={}
for name,p in [('W51',Path(refs['W51pan']['file'])),('W52C',Path(refs['W52Cpan']['file'])),('W53',Path('output/performance-daily-wave53-20261213/gesture/direct.json'))]:
    if name!='W53':
        assert sha(p)==refs[name+'pan']['sha256'] and sha(P/'events.py')==refs[name+'pan']['matchSHA256']
    r=read(p)
    pans,x,receipts,frames,start,seen,on,intervals=match(r)
    recs[name]=r,x
    def group(k):return sorted((v for v in r['frames']if v['event']==k),key=lambda v:v['id'])
    gets=group('get');will=group('will');did=group('did');gpu=group('gpu53')
    assert len(gets)==len(will)==len(did)==len(receipts)==len(set(z['drawable'] for z in gets))
    assert len(gpu)==len(set(z['drawable']for z in gpu))
    commands={v['drawable']:v for v in gpu}
    included={a['frame']:i for i,a in seen.items()}
    out[name]=rep=dict(path=str(p),sha=sha(p),pid=r['pid'],env=r['environment'],end=r['end'],accepted=len(x),
        shots=len(gets),completions=len(gpu),zero=[],missing=[],during=len(on),firstMatched=list(seen.items())[0],
        latest=seen.get(len(x)),lastKept=r['after']['aim']==x[-1]['aim'],solved=r['current'],idle=r['rest'],released=not r['after']['drag'])
    rows=[]
    t0=will[0]['time']
    for i,(g,w,d) in enumerate(zip(gets,will,did)):
        k=i+1
        assert g['start']<=g['time']<=w['start']<=w['time']<=d['start']<=d['time']
        if i:assert did[i-1]['time']<=g['start']
        assert (g['width'],g['height'])==(2360,1640)
        t=receipts[g['id']]
        u=w['time']
        before=[f for f in frames if f['frame']<k and f['at']>u]
        a=dict(k=k,drawable=g['drawable'],sample=ms(u,t0),display=ms(t,t0)if t else None,older=len(before),get=ms(g['time'],g['start']),
            age=ms(t,u)if t else None,active=bool(start<=t<r['release']),input=included.get(k),captureGap=ms(u,will[i-1]['time'])if i else None)
        last=receipts[gets[i-1]['id']] if i else None
        if t and last:a['gap']=ms(t,last)
        if not t:rep['zero'].append(k)
        if k in included:
            v=x[included[k]-1]
            a.update(inputToSample=ms(u,v['t']),inputToPresent=ms(t,v['t']))
        if name=='W53':
            c=commands.get(g['drawable'])
            if not c:rep['missing'].append(k)
            else:
                assert c['ok'] and c['issued']<=c['entered']<=g['start']<=g['time']<=c['encode']<=u<=d['time']<=c['submit']<=c['gpuStart']<=c['gpuEnd']<=c['callback']
                assert not t or c['gpuEnd']<=t
                a.update(issue=ms(c['issued'],t0),end=ms(c['gpuEnd'],t0),ahead=c['ahead'],
                     wait=ms(c['entered'],c['issued']),enter=ms(g['start'],c['entered']),postGet=ms(u,g['time']),lag=ms(u,c['issued']),
                     sampleToSubmit=ms(c['submit'],u),submitToGPU=ms(c['gpuStart'],c['submit']),gpuSpan=ms(c['gpuEnd'],c['gpuStart']),
                     toGPUend=ms(c['gpuEnd'],u),callbackLag=ms(c['callback'],c['gpuEnd']),postGPU=ms(t,c['gpuEnd']) if t else None,
                     margin=ms(t,c['gpuEnd'])-1000/60 if t else None,earlierReceiptLead=ms(last,c['gpuEnd']) if last else None,
                     prevCompleted=sum(bool(commands.get(gets[b['frame']-1]['drawable'],{}).get('gpuEnd',math.inf)<=u)for b in before))
                if k in included:a['inputAfterRequest']=ms(v['t'],c['issued'])
        rows.append(a)
    active=[a for a in rows if a['active']]
    longs=[a for a in active if a.get('gap',0)>25]
    rep['long']=[a['k']for a in longs]
    first=longs[0]['k'] if longs else math.inf
    rep['groups']={}
    for label,sub in [('all',active),('pre',[a for a in active if a['k']<first]),('post',[a for a in active if a['k']>=first]),
                      ('matched',[a for a in active if a['input']]),('matchedPost',[a for a in active if a['input']and a['k']>=first])]:
        rep['groups'][label]=dict(n=len(sub),metrics=summarize(sub),older=collections.Counter(a['older']for a in sub),
            previousDone=collections.Counter(a.get('prevCompleted')for a in sub) if gpu else None)
    rep['rows']=rows
    print(name,rep['long'],rep['missing'],rep['zero'],rep['firstMatched'],rep['latest'])
    for label in ('pre','post','matched','matchedPost') if gpu else ('pre','post'):
        g=rep['groups'][label]
        print(label,g['n'],dict(g['older']),dict((k,round(m['med'],2))for k,m in g['metrics'].items()if m and k not in ['margin','earlierReceiptLead','callbackLag','enter','postGet','gap']))
a,old=recs['W52C'];b,new=recs['W53']
out['same']={k:a[k]==b[k]for k in ['before','after','rate','closeup','msaa','scale','bounds']}
out['same'].update({k:sum(x[k]==y[k] for x,y in zip(old,new))for k in ('pose','aim','delta')})
print(out['same'])
(K/'pan.json').write_text(json.dumps(out,separators=(',',':'))+'\n')

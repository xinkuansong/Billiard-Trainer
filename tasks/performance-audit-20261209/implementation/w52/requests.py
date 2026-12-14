"""Which intervals were already targeted a refresh later, and what led up to that?"""
from trace52 import *
def details(q):
    present=group(q.rows('ca-client-present-request'),'cmdbuffer-id')
    a=[]
    for f,s,z,t,u,v,b,kind in q.points():
        if kind not in ('long','regular'):continue
        p=q.frames(s['n'])
        i=p.index(f)
        previous=q.swaps[b,p[i-1]['surface']]
        prior=q.stamp(p[i-2]['swapTime'])
        before=q.stamp(p[i-3]['swapTime'])
        c=present[f['cmd']]
        assert len(c)==1 and val(c[0],'surface-id')==f['surface']
        def diff(a,b):return round((a-b)/1.e6,3)
        a.append(dict(n=s['n'],idx=f['idx'],kind=kind,wantsNext=val(z,'desired-presentation-time')>v,
            priorGap=diff(prior,before),readyAfterPrior=diff(q.stamp(f['ready']),prior),
            wait=diff(q.stamp(f['ready']),q.stamp(f['get'])),request=diff(val(c[0],'timestamp'),v),
            specifiedTime=fmt(c[0],'at-time'),minimumDuration=val(c[0],'minimal-duration'),
            generationGap=diff(val(z,'generation-time'),val(previous,'generation-time')),
            targetGap=diff(val(z,'desired-presentation-time'),val(previous,'desired-presentation-time'))))
    return {'data':a,'sha':q.files}
files={}
for k,p in zip(('direct','trial','handoff','equal'),sys.argv[1:]):
    d=details(Trace(p,p,'direct',trial=k!='direct'))
    files[k]=d
    g=[v for v in d['data'] if v['wantsNext']]
    print(k,'all',collections.Counter((r['specifiedTime'],r['minimumDuration']) for r in d['data']),'late',len(g))
    print('by prior gap',collections.Counter((r['priorGap']>25,r['wantsNext']) for r in d['data']))
    print([(v['n'],v['idx'],v['priorGap'],v['wait'],v['readyAfterPrior'],v['generationGap'],v['targetGap'],v['request'])for v in g])
(base/'requests.json').write_text(json.dumps(files,indent=1))

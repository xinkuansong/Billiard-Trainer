"""Apply the W51 matcher only to new inputs and use its frozen result as both references."""
from trace52 import *
import math
home=Path(sys.argv[1]);old=Path(sys.argv[2])
data=[read(home/'direct/state.json')]
people=['direct']
report={}
suffix='-'+sys.argv[3] if len(sys.argv)>3 else ''
assert data[0]['direct'] and not data[0]['native'] and data[0]['status']=='done'
assert read(home/'direct/args.json')==read(old/'direct/args.json')
fixed=read(prior/'result.json')
reference=read(old/'direct/state.json')
assert sha(old/'direct/state.json')==fixed['direct']['raw']
assert all(data[0][k]==reference[k]for k in ('msaa','bounds','scale','rate','closeup'))
source=(prior/'compare.py').read_text()
exec(source[source.index('def ms('):source.index('people=')])
exec(source[source.index('for role,r in zip(people,data):'):source.index('for n,p in enumerate(checks):')])
d=json.loads(json.dumps(report['direct']))
summary={'settings':d['settings'],'build':read(home/'summary.json'),'matcher':sha(prior/'compare.py'),'frozen':sha(prior/'result.json'),'trialSHA':d['raw'],'samples':[]}
for i,(a,b) in enumerate(zip(reference['samples'],data[0]['samples'])):
    z=d['samples'][i]
    match={k:sum(x[k]==y[k]for x,y in zip(a['inputs'],b['inputs']))for k in ('aim','pose','first','free','drag')}
    summary['samples'].append(dict(n=b['n'],matches=match,before=b['before']==a['before'],after=b['after']==a['after'],solved=b['solved'],rest=b['rest'],env=b['env'],
        routed=[l-k for k,l in zip(b['routedBefore'],b['routedAfter'])],shown=z['fromSent'],secondAt=z['secondAt'],
        long=z['longGaps'],active=z['activeCount'],mapped=z['changedCount'],unknown=z['activeUnmapped']))
refs=[('native',fixed['native']),('direct',fixed['direct'])]
if suffix:refs.append(('trialA',read(base/'result.json')['direct']))
for name,a in refs+[('trial',d)]:
    delta=[]
    for y,x in zip(a['samples'],d['samples']):
        for k in sorted(set(y['firstShown'])&set(x['firstShown'])):
            delta.append(round(x['firstShown'][k]-y['firstShown'][k],4))
    summary[name]=dict(earlier=sum(z<0 for z in delta),paired=stats(delta),
          active=sum(z['activeCount']for z in a['samples']),long=sum(z['longGaps'] for z in a['samples']),
          response=stats([z['fromSent'][0]for z in a['samples']]),second=stats([z['fromSent'][1]for z in a['samples']]),
          mapped=sum(z['changedCount']for z in a['samples']),stats=a['stats'])
    if name=='trial':summary[name].pop('paired');summary[name].pop('earlier')
(base/('result'+suffix+'.json')).write_text(json.dumps(report,indent=1))
(base/('summary'+suffix+'.json')).write_text(json.dumps(summary,indent=1))
for k in ('native','direct','trial'):
    print(k,{i:q for i,q in summary[k].items() if i!='stats'},summary[k]['stats']['frameGaps'])
for s in summary['samples']:print(s)

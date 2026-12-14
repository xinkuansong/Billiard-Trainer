"""Locate main-thread work between the first and next delivered aim. No app replay."""
import sys,hashlib,json
from pathlib import Path
from xml.etree import ElementTree as et
from collections import Counter
home=Path(__file__).resolve().parent
def read(p):return json.loads(p.read_bytes())
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def cpu(xml,origin,pid,start,end):
    tree=et.parse(xml)
    ids={v.get('id'):v for v in tree.iter() if v.get('id')}
    def at(v):return ids[v.get('ref')] if v.get('ref') else v
    samples=[]
    for row in tree.iter('row'):
        time=round(int(at(row[0]).text)/1e6-origin,6)
        if not start<time<end:continue
        thread=at(row[1]).get('fmt','')
        if not thread.startswith('Main Thread') or not thread.endswith('pid: '+str(pid)+')'):continue
        stack=[at(x).get('name','?') for x in at(row[-1])]
        app=[x for x in stack if any(n in x for n in ('FreePlayView.','DailyTemplateHeader','AngleSceneView.','FreeControlHost.','BTHUDControlBackground','AimCloseup','PositionPlayViewModel.'))]
        group='unresolved' if not stack else 'other'
        if any('GraphHost.flushTransactions' in x for x in stack):group='flush'
        samples.append(dict(t=time,cpu=at(row[3]).get('fmt'),state=at(row[4]).text,group=group,leaf=stack[:2],app=app[:3]))
    assert len({s['t']for s in samples})==len(samples)
    return dict(sha=digest(xml),interval=[start,end],counts=Counter(s['group']for s in samples),
        palette=sum(any('dailyPaletteBall' in x for x in s['app'])for s in samples),samples=samples)
if __name__=='__main__':
    old,xml,w27,f1=map(Path,sys.argv[1:])
    prev=home.parent/'w39'
    sys39=read(prev/'system.json')
    raw=old/'T1/motion.json'
    assert digest(raw)==read(prev/'T1.json')['sha256']['T1/motion.json']
    e=read(raw)['events']
    z=next(i['src'] for i in e if i['k']=='arrival')
    ms=lambda t:round((t-z)*1000,6)
    first=next(i for i in e if i['k']=='post')
    second=next(i for i in e if i['k']=='arrival' and i['i']==1)
    base=sum(sys39['originBoundsMs'])/2
    stats=cpu(xml,base,sys39['pid'],ms(first['t']),ms(second['t']))
    print('T1',stats['interval'],stats['counts'],stats['palette'])
    d=read(w27)
    assert not d['overflow'] and digest(w27)==read(Path('output/performance-daily-wave27-20261212/analysis.json'))['sha256']
    r=sorted(d['rows'],key=lambda x:x['t'])
    pan,=[x for x in r if x['name']=='pan' and x['a']==1]
    chain=[(x['name'],round((x['t']-pan['t'])*1000,6))for x in r if x['source'] in (pan['source'],0) and pan['t']<=x['t']<pan['t']+.12 and x['name'] in ('pan','aim','poseEnd','aimEnd','panEnd','will','did')]
    print('W27',chain)
    assert digest(f1)==read(prev/'F1.json')['sha']['motion.json']
    full=read(f1)['events']
    pairs=[]
    for arm in (0,1):
        arrivals=[x for x in full if x['k']=='arrival' and x['n']==arm]
        z=arrivals[0]['src']
        req=[x for x in full if x['k']=='issued' and z<=x['t']<arrivals[5]['t']]
        assert req[0]['wakeIndex']==1 and req[1]['wakeIndex']==2
        sub,=[x for x in full if x['k']=='submit' and x['seq']==req[1]['seq']]
        will,=[x for x in full if x['k']=='will' and sub['start']<=x['t']<=sub['encoded']]
        pairs.append(dict(arm=arm,secondIssue=ms(req[1]['t']),secondSample=ms(will['t']),secondPost=ms(arrivals[1]['src']),secondEntry=ms(arrivals[1]['t'])))
    print('F1',pairs)
    (home/'history.json').write_text(json.dumps(dict(T1=stats,W27=dict(sha=digest(w27),events=chain),F1=pairs),indent=2)+'\n')

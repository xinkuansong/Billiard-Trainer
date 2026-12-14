"""Count distinct confirmed presents independently of input, pose and GPU trace joins."""
from pathlib import Path
import json,statistics as st,collections,bisect,math,hashlib,sys
from power import analyze
def metrics(seq):
    a=sorted(seq)
    if not a:return {'n':0}
    return dict(n=len(a),p50=round(st.median(a),4),p95=round(a[math.ceil(len(a)*.95)-1],4),p99=round(a[math.ceil(len(a)*.99)-1],4),maximum=round(a[-1],4),mean=round(st.mean(a),4))
def intervals(ts):
    return [1000*(b-a) for a,b in zip(ts,ts[1:])]
def sha(f):
    return hashlib.sha256(f.read_bytes()).hexdigest()
def load(folder):
    items=[json.loads(f.read_bytes()) for f in (folder/'raw').glob('block-*.json')]
    source=[z for part in items for z in part['events']]
    inp=sorted([z for part in items for z in part['inputs']],key=lambda z:z['index'])
    get=lambda tag,by:sorted([z for z in source if z['event']==tag],key=lambda z:z[by])
    wants=get('get','time');shown=get('shown','time');gpu=get('gpu53','encode')
    will=get('will','start');did=get('did','start')
    receipts={z['id']:z for z in shown}
    assert len(receipts)==len(shown)
    times=[x['time'] for x in wants];pending={x['id']:x for x in wants}
    assert len(pending)==len(times)
    bycamera=collections.defaultdict(list)
    for e in inp:bycamera[tuple(e['pose'])].append(e)
    for r in wants:r.update(display=receipts.get(r['id'],{}).get('time'))
    bound=set()
    for cmd in gpu:
        i=bisect.bisect_right(times,cmd['encode'])-1
        if i<0:continue
        record=wants[i]
        if cmd['drawable']==record['drawable'] and cmd['ok'] and 0<cmd['gpuStart']<=cmd['gpuEnd'] and 'cmd' not in record:
            record['cmd']=cmd
    after=[e['start']for e in did]
    for w in will:
        i=bisect.bisect_right(times,w['start'])-1
        if i<0:continue
        r=wants[i]
        j=bisect.bisect_left(after,w['time'])
        if j>=len(did) or 'cmd' not in r:continue
        cmd=r['cmd'];end=did[j]
        if not (cmd['encode']<=w['start']<=end['start']<=cmd['submit']):continue
        assert 'will' not in r and j not in bound
        bound.add(j)
        r['will']=w
        r['stable']=w['m']==end['m'] and w['p']==end['p'] and w['m'][12:15]==w['p'][12:15]
        if not r['stable']:continue
        # Only associate temporally unambiguous camera poses. Forward and backward passages can coincide.
        candidates=[u for u in bycamera.get(tuple(w['m']),[]) if 0<=w['time']-u['end']<.20]
        if len(candidates)==1:r['input']=candidates[0]
    present=sorted((r for r in wants if r['display']),key=lambda e:e['display'])
    unique=[];seen=set();last=None
    for r in present:
        if r.get('display')==last:continue
        last=r['display']
        if 'input' in r and r['input']['index'] not in seen:
            seen.add(r['input']['index']);r['novel']=True
        unique.append(r)
    audit=dict(events=dict(collections.Counter(x['event']for x in source)),blocks=len(items),inputs=len(inp),
        receiptMissing=sum(x['display'] is None for x in wants),receiptZero=sum(x['display']==0 for x in wants),
        duplicate=len(present)-len(unique),present=len(unique),unmatchedReceipt=len(set(receipts)-set(pending)),
        joinedCommands=sum('cmd' in r for r in wants),joinedPoses=len(bound),
        native=sum(w['native'] for w in will),sizes=list({(x['width'],x['height']) for x in wants}),gpuFailed=sum(not c['ok']for c in gpu))
    return unique,wants,inp,audit
def spans(s,match):
    samples=s['samples'];windows={}
    def add(name,t,u):
        if t<u:windows.setdefault(name,[]).append((t,u))
    if not match:
        lo=s['zero'];hi=s['release'];duration=hi-lo
        add('idle',lo-40,lo-2)
        add('drag',lo,hi)
        if s['status']=='error input':
            # Exclude the last partial second and its adjacent second with a new page event.
            end=next(e['second'] for e in samples if e['phase']=='drag' and not e['drag'])
            add('continuous',lo,min(hi,lo+end-2))
            add('fullMinutes',lo,lo+60*((end-2)//60))
        add('steady',lo+.3,hi)
        add('rest',hi+5,samples[-1]['t']-.1)
        for i in range(round(duration/60)):
            add('m'+str(i+1),lo+i*60,min(hi,lo+(i+1)*60))
        return windows
    pick=lambda stage:[e for e in samples if e['phase']==stage]
    add('idle',samples[0]['t']+3,pick('idleEnd')[0]['t']-1)
    add('game',pick('select')[0]['t'],pick('end')[-1]['t'])
    for i,sample in enumerate(samples):
        if sample['phase']=='settled':
            t=next(u['t']for u in pick('strike')if u['shot']==sample['shot'])
            touch=sample['events']['contact'];stop=sample['events']['stop']
            assert t<touch<stop<=sample['t']
            add('shot',t,stop);add('stroke',t,touch);add('rolling',touch,stop)
            add('shot'+str(sample['shot']),t,stop)
            add('roll'+str(sample['shot']),touch,stop)
            add('shotF' if next(u['first']for u in pick('strike')if u['shot']==sample['shot'])else 'shotT',t,stop)
        elif sample['phase']=='cameraDone':
            before=samples[i-1]
            assert before['phase'] in ['toThird','toFirst']
            add('camera',before['t'],sample['t']);add(before['phase'],before['t'],sample['t'])
            add('cam'+str(len(windows['camera'])),before['t'],sample['t'])
        elif sample['phase']=='next':add('settle',samples[i-1]['t'],sample['t'])
    return windows
def window(records,wants,inputs,ranges):
    def contains(t):return any(a<=t<b for a,b in ranges)
    total=sum(b-a for a,b in ranges)
    rows=[r for r in records if contains(r['display'])]
    draw=[r for r in wants if contains(r['time'])]
    foreground=[u for u in inputs if contains(u['begin'])]
    changed=[r for r in rows if r.get('novel')]
    times=[r['display']for r in rows]
    gaps=[];newgap=[];first=[];end=[];motion=0;poses=0
    for a,b in ranges:
        current=[r for r in rows if a<=r['display']<b]
        if not current:continue
        gaps.extend(intervals([r['display'] for r in current]))
        newgap.extend(intervals([r['display'] for r in current if r.get('novel')]))
        first.append(1000*(current[0]['display']-a))
        end.append(1000*(b-current[-1]['display']))
        pairs=[r['will']['m']for r in current if 'will'in r]
        poses+=max(0,len(pairs)-1)
        motion+=sum(a!=b for a,b in zip(pairs,pairs[1:]))
    delays=[1000*(r['display']-r['input']['begin']) for r in changed]
    gpu=[1000*(r['cmd']['gpuEnd']-r['cmd']['gpuStart']) for r in draw if 'cmd'in r]
    return dict(seconds=round(total,5),segments=len(ranges),inputs=len(foreground),draws=len(draw),
        zero=sum(r['display']==0 for r in draw),missing=sum(r['display']==None for r in draw),
        displays=len(times),fps=round(len(times)/total,4),intervalFPS=round(1000/st.mean(gaps),4)if gaps else None,
        gap=metrics(gaps),over25=sum(g>25 for g in gaps),over50=sum(g>50 for g in gaps),first=metrics(first),tail=metrics(end),
        sampledPoses=poses,movingPoses=motion,poseChangesPerSec=round(motion/total,4),
        new=len(changed),newFPS=round(len(changed)/total,4),response=metrics(delays),newGap=metrics(newgap),
        newLong=sum(g>25 for g in newgap),gpu=metrics(gpu),gpuOver=sum(g>1000/60 for g in gpu),
        inputMs=metrics(1000*(r['end']-r['begin'])for r in foreground),scheduledMs=metrics(1000*(r['begin']-r['planned'])for r in foreground))
def main():
    folder=Path(sys.argv[1]);out=Path(sys.argv[2]);match=folder.parent.parent.name=='match'
    s=json.loads((folder/'state.json').read_bytes());rec,draw,inputs,audit=load(folder)
    samples=s['samples']
    assert s['direct'] and not s['native'] and s['rate']==60 and s['msaa'] and s['recipe62']['hdr'] and not s['closeup']
    assert all(z['pid']==s['pid'] for z in samples)
    audit.update(pid=s['pid'],status=s['status'],progress=len(samples),stored=s.get('records'),recipe=s['recipe62'],
        selectedAllDirect=all(x['direct'] for x in samples),active=all(x['active'] for x in samples),
        batteryStates=sorted({x['charging']for x in samples}),brightness=sorted({x['brightness']for x in samples}),lowPower=sorted({x['lowPower']for x in samples}),
        thermalCounts=dict(collections.Counter(x['thermal'] for x in samples)),levels=[(round(x['t']-samples[0]['t'],2),x['level'])for i,x in enumerate(samples)if i==0 or samples[i-1]['level']!=x['level']])
    if not match:
        data=json.loads((Path((folder.parent.parent/'run.txt').read_text().strip())/'evidence/input.json').read_bytes())
        audit.update(inputOrder=[u['index']for u in inputs]==list(range(1,len(inputs)+1)),forwardMatches=data['aim']==[u['aim']for u in inputs[:79]],
            inputMode=all(z['first'] and z['free'] and z['drag'] for z in inputs),
            latest=s.get('final',{}).get('direction')==inputs[-1]['aim'],complete=s.get('final',{}).get('complete'),
            current=s.get('final',{}).get('current'),solves=samples[-1]['solves'],idleAtEnd=not samples[-1]['playing'],
            lastShownMs=next((round(1000*(r['display']-s['release']),4)for r in rec if r.get('input',{}).get('index')==len(inputs)),None))
    else:
        audit.update(shotFacts=[{k:e[k] for k in ('shot','shotCount','fouls','ruling','events','velocity')} for e in samples if e['phase']=='settled'],
            transitions=[{'shot':e['shot'],'endFirst':e['first'],'poseChanged':samples[i-1]['pose']!=e['pose']}for i,e in enumerate(samples)if e['phase']=='cameraDone'])
    windows=spans(s,match)
    summary={k:window(rec,draw,inputs,ranges)for k,ranges in windows.items()}
    result=dict(audit=audit,windows=summary,spans=windows,sha={str(p.relative_to(folder)):sha(p) for p in [folder/'state.json',*sorted((folder/'raw').glob('*.json'))]})
    if (folder/'SystemPowerLevel.xml').exists():
        result['power']=analyze(folder,s,windows)
        result['sha'].update({p.name:sha(p) for p in folder.glob('*.xml')})
    out.write_text(json.dumps(result,ensure_ascii=False,indent=1)+'\n')
    print({k:v for k,v in audit.items() if k not in ('recipe','transitions','shotFacts')})
    for key,row in summary.items():
        if key not in ('idle','rest','game','camera','toFirst','toThird','shot','rolling','stroke','drag','steady','m1','m10'):continue
        print(key,*[row[k] for k in ('seconds','displays','fps','over25','newFPS')],row['gap'].get('p95'),row['gpu'].get('mean'),result.get('power',{}).get('windows',{}).get(key,{}).get('system',{}).get('mean'))
if __name__=='__main__':main()

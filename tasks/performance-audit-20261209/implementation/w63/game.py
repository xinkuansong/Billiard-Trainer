"""Reduce the frozen W64 manual capture. Usage: python3 game.py <hands/complete>."""
from bisect import bisect_right
import collections
import hashlib
import json
import math
from pathlib import Path
import statistics
import sys

root = Path(sys.argv[1])
out = Path(__file__).resolve().parent
status = root / 'status.json'
state = json.loads(status.read_bytes())
samples = state['samples']
start, end = samples[0]['t'], state['tick']
assert state['pid'] == 1161 and state['rate'] == 60 and len(state['startRack']) == 16
# PID 1157's one-off break is stored alongside the real game.
files = sorted((root / 'raw').glob('block-*.json'))
files = [p for p in files if p.name != 'block-1001.json']
assert {int(p.stem.split('-')[1]) for p in files} == set(range(0,271,5))
parts = [json.loads(p.read_bytes()) for p in files]
events = sorted((e for part in parts for e in part['events']), key=lambda e:e['id'])
inputs = sorted((e for part in parts for e in part['inputs']), key=lambda e:e['t'])
assert all(start <= e['t'] <= end for e in inputs)

def pick(tag):
    return [e for e in events if e['event'] == tag]

gets, shown, gpu, will, did = map(pick, ['get','shown','gpu53','will','did'])
receipts = {e['id']:e['time'] for e in shown}
commands = {e['drawable']:e for e in gpu}
assert len(commands) == len(gpu)
assert len(gets) == len({e['drawable'] for e in gets}) == len(receipts) == len(shown) == len(will) == len(did)
assert {e['id'] for e in gets} == receipts.keys()
unmatched = [e for e in gpu if e['encode'] < gets[0]['time']]
assert len(unmatched) == len(gpu)-len(gets) == 2
frames = []
for i,(get,w,d) in enumerate(zip(gets,will,did)):
    cmd = commands[get['drawable']]
    present = receipts[get['id']]
    bound = gets[i+1]['time'] if i+1<len(gets) else end
    assert get['start']<=get['time']<=cmd['encode']<=w['start']<=w['time']<=d['start']<=d['time']<=cmd['submit']<=bound
    assert cmd['ok'] and 0 < cmd['gpuStart'] <= cmd['gpuEnd']
    assert w['p'] == d['p'] and not w['native'] and not d['native']
    if present:
        assert start <= present <= end and cmd['gpuEnd'] <= present
        assert not frames or frames[-1]['t'] < present
        frames.append(dict(t=present, pose=w['p'], read=w['time'], seq=i, cmd=cmd, acquire=get['time']-get['start']))

marks = [e for e in inputs if e['action'] in ('strike','contact','stop')]
assert [e['action'] for e in marks] == ['strike','contact','stop'] * 13
intervals = [tuple(e['t'] for e in marks[i:i+3]) for i in range(0,len(marks),3)]
assert all(a<b<c<frames[-1]['t'] for a,b,c in intervals)
counts = [len(next(s for s in reversed(samples) if s['t']<a)['keys']) for a,_,_ in intervals]

def stats(windows):
    # Do not count time between strokes as stutter. Adjacent frame pairs stay in one window.
    groups = [[r for r in frames if left<=r['t']<right] for left,right in windows]
    records = [r for group in groups for r in group]
    pairs = [(a,b) for group in groups for a,b in zip(group,group[1:])]
    elapsed = sum(b-a for a,b in windows)
    gaps = sorted(1000*(b['t']-a['t']) for a,b in pairs)
    def by_pose(changed):
        group = [(a,b) for a,b in pairs if (a['pose']!=b['pose'])==changed]
        return dict(n=len(group),over25=sum(b['t']-a['t']>.025 for a,b in group))
    # This reference tick is not the unobserved compositor deadline.
    slack = [1000*(a['t']+1/state['rate']-b['cmd']['gpuEnd']) for a,b in pairs if b['t']-a['t']>.025]
    slow = [(a,b) for a,b in pairs if b['t']-a['t']>.025]
    pending = [1000*(r['cmd']['entered']-r['cmd']['issued']) for r in records]
    mean_ms = lambda seq: round(statistics.mean(seq)*1000,4)
    return dict(seconds=elapsed,n=len(records),fps=len(records)/elapsed,intervals=len(gaps),
                over25=len(slack),over25Pct=100*len(slack)/len(gaps),
                p95=gaps[math.ceil(.95*len(gaps))-1],maxMs=max(gaps),
                zeroBetween=sum(b['seq']-a['seq']-1 for a,b in pairs),
                poseChanged=by_pose(True),poseUnchanged=by_pose(False),
                gpuEndVsNextTick=dict(later=sum(v<0 for v in slack),earlyUnder3=sum(0<=v<3 for v in slack),
                                      early3plus=sum(v>=3 for v in slack),early8plus=sum(v>=8 for v in slack)),
                requestWaitMedianMs=statistics.median(pending),requestWaitMaxMs=max(pending),
                poseReadToShownMedianMs=statistics.median((r['t']-r['read'])*1000 for r in records),
                slowWithSubmitGapOver25=sum(b['cmd']['submit']-a['cmd']['submit']>.025 for a,b in slow),
                slowWithAcquireOver25=sum(b['acquire']>.025 for a,b in slow),
                gpuSpanMs=mean_ms(r['cmd']['gpuEnd']-r['cmd']['gpuStart'] for r in records),
                gpuOverlapPairs=sum(a['cmd']['gpuEnd']>b['cmd']['gpuStart'] for a,b in pairs),
                encodeToSubmitMs=mean_ms(r['cmd']['submit']-r['cmd']['encode'] for r in records),
                drawableWaitMs=mean_ms(r['acquire'] for r in records))
def phases(seq):
    return dict(shot=stats([(a,c) for a,b,c in seq]),stroke=stats([(a,b) for a,b,c in seq]),
                roll=stats([(b,c) for a,b,c in seq]))

shots = [dict(number=i+1,balls=counts[i],times=[t-start for t in triple],**phases([triple]))
         for i,triple in enumerate(intervals)]
transitions = [(a['t'],b['t']) for a,b in zip(samples,samples[1:]) if a['first']!=b['first']]
assert len(transitions)==1 and transitions[0][1]<intervals[0][0]
# Count only requests observable via a completed command. 'ahead' is read
# inside the dispatch block, so does not see work still waiting to enter it.
cmds = sorted(gpu,key=lambda v:v['issued'])
issued = [v['issued'] for v in cmds]
entered = [v['entered'] for v in cmds]
assert all(a<=b<=v['encode'] for a,b,v in zip(issued,entered,cmds))
assert all(b>a for a,b in zip(entered,entered[1:]))
def pending_at(t):
    return bisect_right(issued,t)-bisect_right(entered,t)
peak,when = max((pending_at(t),t) for t in issued)
left,right = max(zip(issued, issued[1:]),key=lambda span:span[1]-span[0])
tail = [r for r in frames if left<r['t']<right]
tail_samples = [s for s in samples if left<s['t']<right]
assert all(r['cmd']['issued']<=left for r in tail)
assert not any(left<e['t']<right for e in inputs)
for shot,(a,_,c) in zip(shots,intervals):
    shot.update(pendingAtStrike=pending_at(a),pendingAtStop=pending_at(c),
                shownFromEarlierRequests=sum(a<=r['t']<c and r['cmd']['issued']<a for r in frames))
queue = dict(tracked=len(cmds),peak=peak,peakAt=when-start,maxAhead=max(v['ahead'] for v in cmds),
             maxWaitSeconds=max(b-a for a,b in zip(issued,entered)),
             longestIssueGap=dict(begin=left-start,end=right-start,seconds=right-left,
                pendingAtStart=pending_at(left),presented=len(tail),
                encoded=sum(left<v['encode']<right for v in cmds),
                poses=len(set(tuple(r['pose']) for r in tail)),samples=len(tail_samples),
                playing=sum(s['playing'] for s in tail_samples),drag=sum(s['drag'] for s in tail_samples)))
fields = ['thermal','charging','level','brightness','lowPower','active','attached','drag','first']
result = dict(queue=queue,pid=state['pid'],startWall=samples[0]['wall'],duration=end-start,
              sha256={str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in [status]+files},
              samples=len(samples),conditions={k:collections.Counter(s[k] for s in samples) for k in fields},
              events=collections.Counter(e['event'] for e in events),inputs=collections.Counter(e['action'] for e in inputs),
              unpairedInitialCommands=len(unmatched),positive=len(frames),zero=len(gets)-len(frames),
              lastShown=frames[-1]['t']-start,firstToThirdBounds=[t-start for t in transitions[0]],
              firstToThirdBracket=stats(transitions),shots=shots,all=phases(intervals),
              early=phases(intervals[:8]),late=phases(intervals[8:]))
(out/'game.json').write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
print(queue)
for key in ('all','early','late'):
    for phase,v in result[key].items():
        print(key,phase,*(round(v[k],2) for k in ('fps','requestWaitMedianMs','poseReadToShownMedianMs','slowWithSubmitGapOver25','slowWithAcquireOver25')))

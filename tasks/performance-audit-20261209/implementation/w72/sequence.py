"""Cross-check native cadence vs completed input. Uses W62's will-based sustained cohort."""
from phase import *
main=here/'phase.json'
runs=read(main)['runs']
def compute(k,v):
    f=v['frames'];ix={r['i']:r for r in f};state=read(data/k/'state.json')
    will=sorted((e for e in read(data/k/'block.json')['events'] if e['event']=='will'),key=lambda x:x['start'])
    ledger=read(data/k/'ledger71.json')['frames']
    assert len(ledger)==len(will)
    tr={tuple(x['pose'][12:15]):x['index']for x in state['steps']}
    after=[tr.get(tuple(will[u['i']]['p'][12:15])) for u in ledger if u['unique'] and u['display']>=v['up']]
    visible=set(r['p']for r in f)
    frames=[r for r in f if r['steady']]
    moves=[m for m in v['moves'] if m['steady']]
    lone=[m for m in moves if m['get']==0 and not any(m['start']<=r['will']<=m['end']for r in ledger)]
    long=[]
    for m in moves:
        if m['length']<=20:continue
        l,r=m['start'],m['end']
        hit=ix[m['over5'][0]];end=ix[m['over5'][-1]]
        assert m['i']==hit['p']+1
        at=[j for j in ledger if l<j['ready']<=r]
        long.append(dict(n=m['i'],first=hit['i'],last=end['i'],beginMinusWill=round(l-hit['will'],5),
          endAfterLong=round(r-end['getEnd'],6),endAfterAny=round(r-at[-1]['ready'],6),
          requestBeforeGet=m['request']<=hit['getStart'],seen=m['i']in visible,seenAfter=m['i']in after,
          matched=m['i']==hit['p']+1))
    def group(m):
        u=[r for r in frames if (r['get']>5)==m]
        return dict(delta3=stats(round(r['getEnd']-ix[r['i']-3]['display'],6) for r in u),age=stats(r['fromWill']for r in u),
                    get=stats(r['get']for r in u),afterGet=stats(r['afterGet']for r in u),
                    within1=sum(abs(r['getEnd']-ix[r['i']-3]['display'])<=1 for r in u))
    repeated=[r for r in frames if not r['new']]
    slices=[]
    for r in repeated:
        prev=ix[r['i']-1]
        recent=[u for u in v['previews'] if prev['will']<u['end']<=r['will'] and u['get']>5]
        a=r['nextStage']
        if a in ['modelAhead','sameModel']:cls='move'
        elif a=='queue:apply':cls='application'
        elif a=='queue:other'and len(recent)==1 and recent[0]['action']=='route':cls='afterRoute'
        else:cls='other'
        slices.append(dict(i=r['i'],phase=cls,next=r['p']+1,nextInWindow=r['p']+1 in visible,
            modelAhead=r['m']>r['p'],untilEnd=r['nextEnd'],sinceLastRoute=round(r['will']-recent[0]['end'],6)if cls=='afterRoute'else None))
    return dict(onset=[[m['length'],m['get'],round(m['length']-m['get'],5)]for m in v['first3']],
       only=stats(m['length']for m in lone),long=long,longCount=len(long),under1=sum(abs(x['beginMinusWill'])<=1 for x in long),
       endAfterLong=stats(x['endAfterLong']for x in long),endAfterAny=stats(x['endAfterAny']for x in long),
       confirmed=sum(x['seen']for x in long),confirmedLater=sum(x['seenAfter']for x in long),
       phase=count(slices,'phase'),rep=slices,extended=group(True),quick=group(False))
if __name__=='__main__':
    out={k:compute(k,v) for k,v in runs.items()}
    (here/'sequence.json').write_text(json.dumps(dict(phase=sha(main),runs=out),indent=1)+'\n')
    for k,r in out.items():
        print(k,r['phase'],r['only'],r['under1'],r['confirmed'],r['confirmedLater'],r['extended']['within1'],r['extended']['get']['p50'],r['quick']['get']['p50'],r['endAfterAny']['p50'])
        print('afterRoute',[u['sinceLastRoute']for u in r['rep'] if u['phase']=='afterRoute'])
    l=[u for r in out.values() for u in r['long']]
    print('83',stats(u['endAfterLong']for u in l),stats(u['endAfterAny']for u in l),sum(u['requestBeforeGet'] for u in l))
    print('first',stats(abs(u['beginMinusWill'])for u in l))
    print('resolution',stats(u['untilEnd']for r in out.values()for u in r['rep']if u['modelAhead']))
    print('appears',sum(u['endAfterAny']<=1 for u in l))

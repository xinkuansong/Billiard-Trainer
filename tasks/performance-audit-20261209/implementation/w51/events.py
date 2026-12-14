"""Find a unique input for each rendered and acknowledged camera under a physical pan."""
def match(r):
    pans=[e for e in r['events'] if e['type']=='pan']
    x=[e for e in r['events'] if e['type']=='aim']
    assert pans[0]['state']==1 and pans[-1]['state']==3 and len(x)>=2
    e=r['frames']
    kind=lambda k:sorted([z for z in e if z['event']==k],key=lambda f:f['id'])
    receipts={z['id']:z['time'] for z in kind('shown')}
    msFrames=[]
    will=kind('will')
    did=kind('did')
    gets=kind('get')
    for i,w in enumerate(will):
        prev=will[i-1]['time'] if i else r['received']-.10
        nxt=will[i+1]['start'] if i+1<len(will) else r['release']+.35
        z=[f for f in did if w['time']<=f['start']<nxt]
        gs=[g for g in gets if (prev<=g['start']<=g['time']<=w['start'] if r['direct'] else w['start']<=g['start']<=g['time']<=nxt)]
        if len(z)!=1 or len(gs)!=1:continue
        t=receipts.get(gs[0]['id'])
        if not t:continue
        match=None
        if w['m']==z[0]['m'] and w['p']==z[0]['p'] and w['p'][12:15]==w['m'][12:15]:
            matched=[k+1 for k,event in enumerate(x) if w['m']==event['pose'] and event['t']<=w['time']]
            if len(matched)==1:match=matched[0]
        msFrames.append(dict(n=match,at=t,frame=i+1))
    start=pans[0]['t']
    seen={}
    for z in msFrames:
        if z['n'] and z['at']<=r['release']:seen.setdefault(z['n'],z)
    on=[f['at'] for f in msFrames if start<=f['at']<r['release']]
    intervals=[round((b-a)*1000,4) for a,b in zip(on,on[1:])]
    return pans,x,receipts,msFrames,start,seen,on,intervals

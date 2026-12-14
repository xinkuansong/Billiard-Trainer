from trace52 import *
def analyze(q):
    g=group(q.rows('metal-gpu-intervals'),'cmdbuffer-id')
    io=list(q.rows('metal-io-surface-access'))
    commands=group(io,'cmdbuffer-id')
    end=group(q.rows('metal-command-buffer-completed'),'cmdbuffer-id')
    def ready(c):
        marks=[val(r,'timestamp') for r in end.get(c,[])]
        return max(marks) if marks else None
    def span(c):
        intervals=g.get(c)
        if not intervals:return (None,None)
        return min(val(r,'start')for r in intervals),max(val(r,'start')+val(r,'duration') for r in intervals)
    def fragment(c):return [(val(r,'start'),val(r,'start')+val(r,'duration'))for r in g.get(c,[]) if fmt(r,'channel-name')=='Fragment']
    def unique(x):return list(dict.fromkeys(x))
    writers=group([r for r in io if val(r,'access-type')==1],'surface-id')
    roots={}
    for r in io:
        if val(r,'pid')!=q.n or val(r,'access-type')!=1:continue
        c=val(r,'cmdbuffer-id')
        if any('RBLayer:root-layer' in fmt(x,'event-label') for x in g[c]):
            roots[c]=(val(r,'surface-id'),val(r,'timestamp'))
    result=[]
    for f,s,z,t,u,v,b,kind in q.points():
        n=s['n'];idx=f['idx']
        prev=q.stamp(s['inputs'][0]['sent'])
        l=val(z,'layer1-surface-id')
        zero=v if kind in ['long','regular'] else prev
        goal=val(z,'desired-presentation-time')
        generation=val(z,'generation-time')
        def rel(k):return round((k-zero)/1e6,5) if k else None
        # Only accept a command that reads this table surface and writes the same
        # secondary plane as the hardware swap during this display generation.
        candidates=unique(val(r,'cmdbuffer-id') for r in writers.get(l,[]) if generation<=val(r,'timestamp')<=u)
        pair=[k for k in candidates if any(val(r,'surface-id')==f['surface'] and val(r,'access-type')==0 for r in commands[k])]
        table=f['cmd']
        nextFrame=next((r for r in q.frames(n)if r['idx']==idx+1),{})
        nxt=nextFrame.get('cmd')
        m=dict(n=n,idx=idx,kind=kind,table=table,surface=f['surface'],plane=l,extra=val(z,'layer2-surface-id'),cmds=candidates,matched=pair,
            generation=rel(generation),queue=rel(u),target=rel(goal),actual=rel(t),
            tableEnd=rel(span(table)[1]),tableComplete=rel(ready(table)),
            nextStart=rel(span(nxt)[0]),nextEnd=rel(span(nxt)[1]),nextComplete=rel(ready(nxt)))
        if len(pair)==1:
            c=pair[0];first=candidates[0]
            routes=[r for r in commands[c]if val(r,'access-type')==0 and val(r,'surface-id')==f['surface']]
            reads=[val(r,'start')for r in g[c] if fmt(r,'channel-name')=='Fragment' and 'Read Surface: 'in fmt(r,'event-label') and str(f['surface'])in fmt(r,'event-label').split(' ->')[0].split()]
            work=sorted([p for a in candidates for p in fragment(a)])
            intervals=[(a[1],b[0])for a,b in zip(work,work[1:])if a[1]<b[0]]
            gap=max(intervals,key=lambda r:r[1]-r[0],default=(0,0))
            nextfrag=sorted(fragment(nxt),key=lambda z:z[0]-z[1])
            # Observed spans include idle time and dependencies. They are not sums of GPU utilization.
            inputs=set(val(r,'surface-id')for k in candidates for r in commands[k]if val(r,'access-type')==0)
            root=sorted((time,cmd,surface)for cmd,(surface,time) in roots.items() if surface in inputs and time<=u)
            overlap=sum(max(0,min(y,j)-max(x,i))for x,y in work for i,j in fragment(nxt))
            m.update(passes=len(work),overlap=round(overlap/1.e6,4),
                rootCommand=root[-1][1] if root else None,
                rootAge=round((u-root[-1][0])/1.e6,4) if root else None,
                rootsThisWindow=sum(q.stamp(s['inputs'][2]['planned'])<=time<q.stamp(s['inputs'][2]['planned']+.45) for _,time in roots.values()))
            m.update(owner=fmt(routes[0],'process'),firstGPU=rel(span(first)[0]),composite=rel(span(c)[0]),sourceRead=rel(min(reads))if reads else None,
                overlayEnd=rel(span(c)[1]),overlayComplete=rel(ready(c)),completeAll=rel(max((ready(i)or 0)for i in candidates)),
                compositorGap=[rel(x) for x in gap],nextLongest=[rel(x)for x in nextfrag[0]]if nextfrag else None,
                fragSum=round(sum(y-x for x,y in work)/1e6,4))
        result.append(m)
    return result
if __name__=='__main__':
    for mode in ['direct','native']:
        q=Trace(sys.argv[1],sys.argv[2],mode)
        a=analyze(q)
        print(mode,collections.Counter((x['kind'],len(x['matched']),len(x['cmds']))for x in a))
        (base/(mode+'.json')).write_text(json.dumps({'rows':a,'hash':q.files},indent=1))
        for x in a:
            if x['kind'] in ['long','first1','first2','first3'] and mode=='direct': print(x['n'],x['idx'],*[round(x.get(k),2) if x.get(k)!=None else '-' for k in ['target','queue','tableEnd','firstGPU','composite','sourceRead','overlayEnd','overlayComplete','nextEnd','fragSum','actual']])
        for kind in ['regular','long']:
            z=[x for x in a if x['kind']==kind and 'overlayEnd' in x]
            if z:print(kind,len(z),[(k,round(statistics.median(x[k] for x in z if x[k]!=None),2),sum((x[k] or -1)>0 for x in z))for k in ['queue','tableEnd','firstGPU','composite','overlayEnd','overlayComplete','nextEnd','fragSum']])

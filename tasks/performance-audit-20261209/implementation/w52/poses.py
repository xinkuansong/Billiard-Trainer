"""Keep all three categories separate: exact, one-move-behind and unassigned."""
from trace52 import *
def analyze(p):
    state=read(p/'state.json')
    display=read(p/'display.json')
    assert display['pid']==state['pid'] and display['raw']==sha(p/'state.json')
    rows=[]
    for s in state['samples']:
        inputs=s['inputs']
        start=inputs[2]['planned']
        fs=[r for r in display['frames']if r['n']==s['n']and r.get('confirmed') and start<=r['swapTime']<start+.45]
        for f in fs:
            a=next((x for x in inputs if x['pose']==f['m']),None)
            b=next((x for x in inputs if x['pose'][12:15]==f['p'][12:15]),None)
            early=a and a['arrival']<=f['will']
            pick='other'
            if early and b:
                if b['index']==a['index']:pick='aligned'
                if b['index']==a['index']-1:pick='prior'
            v={'n':s['n'],'idx':f['idx'],'class':pick,'model':a['index']if a else None,'position':b['index']if b else None}
            if a:
                v.update({k:round((t-a['arrival'])*1e3,4)for k,t in [('ready',f['ready']),('will',f['will']),('did',f['did']),('end',a['end'])]})
                v.update(inside=a['arrival']<=f['ready']<a['end'],willInside=a['arrival']<=f['will']<a['end'])
            rows.append(v)
    summary={}
    for k in ('aligned','prior','other'):
        r=[x for x in rows if x['class']==k]
        summary[k]=dict(n=len(r),textureInside=sum(x.get('inside',False)for x in r),willInside=sum(x.get('willInside',False)for x in r))
    return dict(summary=summary,rows=rows,sha=sha(p/'display.json'))
if __name__=='__main__':
    files={k:analyze(Path(p)/'direct') for k,p in zip(('direct','trial','handoff','equal'),sys.argv[1:])}
    for k,v in files.items():print(k,v['summary'])
    (base/'poses.json').write_text(json.dumps(files,indent=1))

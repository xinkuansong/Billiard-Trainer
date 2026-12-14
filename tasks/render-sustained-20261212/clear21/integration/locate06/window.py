"""Pick a single existing W66 window for a future dynamic check. No rendering."""
from gates import *
def main():
    p=Path('output/performance-daily-wave66-20261214/device/shot')
    assert sha(p/'block.json')=='52ce36245788dd80284e5e0cd06d247cd0b85cac3b8fb7b7399f6196fb3110e3'
    assert sha(p/'state.json')=='7956f4a835972a9a35be54dd86c1003430606b5fe84aeb4d0b3715cd55c40a85'
    b=read(p/'block.json');s=read(p/'state.json')
    ref=read(root/'third/images/frozen.json');m=matrix(ref['eye']);o=m[:3,3]
    assert s['keys65']==ref['keys'] and s['cameraFOV']==ref['fov'] and s['size']==ref['size']
    f=1180/np.tan(np.deg2rad(s['cameraFOV']/2))
    w,d,g=[sorted([e for e in b['events'] if e['event']==k],key=lambda x:x['start']) for k in ('will','did','get')]
    times={e['id']:e['time'] for e in b['events'] if e['event']=='shown'}
    poses=[]
    for i in range(57,65):
        assert w[i]['p']==d[i]['p']==ref['eye'] and w[i]['thread']==d[i]['thread']==g[i]['thread']
        assert w[i]['start']<=g[i]['start']<w[i+1]['start'] and times[g[i]['id']]>g[i]['end']
        assert not w[i]['hidden'] and len(w[i]['poses'])==18
        c=np.array([matrix(j)[:3,3] for j in w[i]['poses'][:16]])
        assert np.all(abs(c[:,1]-.828575)<1e-6)
        balls=np.column_stack((c[:,[0,2]],np.maximum(np.float32(.028575),c[:,1]-np.float32(.8)),np.ones(16)*.85))
        poses.append((i,c,balls))
    def sample(x,y):
        ray=m[:3,:3]@np.array([x+.5-820,1180-y-.5,-f])
        p=o+ray*(.8-o[1])/ray[1]
        window=[]
        for i,c,balls in poses:
            mask=(c-o)@unit(ray)
            clearance=np.where((mask>0)&(mask<norm(p-o)),norm(np.cross(unit(ray),c-o)),norm(c-p))-r
            tag,_,gap=evaluate(p,balls)
            window.append(dict(index=i,get=g[i]['id'],shown=times[g[i]['id']],branch=tag,coneMM=1000*gap,
                filterMM=1000*shadow(p,balls,8),clearanceMM=1000*clearance.min(),nearest=ref['keys'][clearance.argmin()]))
        return window
    points=[(1589,1239),(1225,1048),(1201,1084)]
    data={str(k):sample(*k) for k in points}
    test=data['(1201, 1084)']
    assert [v['branch'] for v in test]==['64']+['fallback']*4+['64']*3
    assert min(v['clearanceMM'] for v in test)>3 and all(v['filterMM']<0 for v in test[1:4])
    assert all(v['branch']=='fallback' for v in data['(1589, 1239)'])
    for k,rows in data.items():
        print(k,[(v['branch'],round(v['coneMM'],1),round(v['filterMM'],1),round(v['clearanceMM'],1)) for v in rows])
    (here/'window.json').write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')
if __name__=='__main__':main()

"""Order by confirmed content. Absolute times in ms from the actual first dispatch, including input 2."""
from trace52 import *
def onset(folder,kind):
    d=read(folder/'display.json')
    e=read(folder/'state.json')
    assert d['pid']==e['pid'] and d['raw']==sha(folder/'state.json')
    o=read(base/(kind+'.json'))['rows']
    result=[]
    for s in e['samples']:
        n=s['n']; x=s['inputs']
        t=lambda u:round((u-x[0]['sent'])*1000,3)
        active=[z for z in d['frames'] if z['n']==n and z['will']<s['release']]
        m={'n':n,'inputs':[{k:t(i[k])for k in ['sent','arrival','begin','end']} for i in x[:2]],'frames':[]}
        for f in active[:3]:
            assert f['confirmed']
            face=next((i['index']for i in x if i['pose']==f['m'] and f['m'][12:15]==f['p'][12:15] and i['arrival']<=f['will']),None)
            r=next(y for y in o if y['n']==n and y['idx']==f['idx'])
            a={k:t(f[k])for k in ('get','ready','will','did','commit','gpuStart','gpuEnd','swapTime')}
            a.update(input=face,wait=round(1000*(f['ready']-f['get']),3),target=r['target'],system=r.get('completeAll'),intervals=r.get('passes'))
            m['frames'].append(a)
        result.append(m)
    return result
if __name__=='__main__':
    files={'direct':Path(sys.argv[1])/'direct'}
    if len(sys.argv)>2:files['trial']=Path(sys.argv[2])/'direct'
    if len(sys.argv)>3:files["handoff"]=Path(sys.argv[3])/"direct"
    if len(sys.argv)>4:files["equal"]=Path(sys.argv[4])/"direct"
    a={k:onset(folder,k)for k,folder in files.items()}
    (base/'onset.json').write_text(json.dumps(a,indent=1))
    for k,rows in a.items():
        for z in rows:
            print(k,z['n'],z['inputs'][1]['end'],[(x['input'],x['wait'],x['gpuEnd'],x['system'],x['swapTime']) for x in z['frames']])

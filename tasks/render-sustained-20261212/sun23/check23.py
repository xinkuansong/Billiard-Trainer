"""Exercise the readback contract with synthetic data, without the app or any GPU work."""
from prepare23 import generate,here,read,sha,tempfile,json
from pathlib import Path
from reduce23 import order,reduce
import zlib

def check(root):
    folder=root/'Lamps'
    folder.mkdir()
    files=generate()
    manifest=read(here/'prepared23.json')
    for k,h in manifest.items():
        data=files.get(k)
        if data is None:data=((here.parent/'clear21' if k=='reduce21.py' else here)/k).read_bytes()
        assert sha(data)==h
        (root/k).write_bytes(data)
    def put(key,row):
        row.update(pid=1,thermal=0)
        (folder/(key+'.json')).write_text(json.dumps(row))
    (root/'inputs23.json').write_text(json.dumps(manifest))
    (root/'launch.json').write_text(json.dumps(dict(result=dict(process=dict(processIdentifier=1)))))
    x=json.loads(files['ResponseProbe.bin'])
    tags={k:sha(v.encode()) for k,v in x['shaders'].items()}
    put('done',dict(status='complete'))
    put('first23',dict(initial='test',first={k:[1,1.01,.99,1.02,.98] for k in tags}))
    put('scene21',dict(source=x['source'],lights=x['rig'],keys=x['keys'],mode=x['mode'],sha=tags['A'],
        initial='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6',hdr=True,
        w=1640,h=2360,format=81,samples=4,fov=x['fov'],projection=x['camera'],gpu='synthetic',battery=1))
    hashes={};records=[]
    for f in x['frames']:
        i=f['id']
        for tag in ['A','N','B','M','restored','final']:
            key=tag+'-'+str(i)
            data=bytes([255,0,255,255] if tag=='M' else [int(tag=='B'),0,0,255])+bytes([i])*(1640*2360*4-4)
            hashes[key]=sha(data)
            if tag in 'ABM':
                z=zlib.compressobj(level=1,wbits=-15)
                (folder/(key+'.deflate')).write_bytes(z.compress(data)+z.flush())
            records.append(dict(stage=tag,id=i,hash=hashes[key],surface=tags.get(tag,tags['A']),
                errors=[0,0],projection=x['camera'],pose=f['camera'],slots=sum(f['values'],[]),
                nodes=[f['bits'][k] for k in x['keys']+['cueStick.rootNode','cueStickModel']]+[f['camera']]))
    put('images',dict(hashes=hashes,frames=records))
    rows=[];t=1.
    ids=[i['id'] for i in x['frames']]
    for r,p,s,arm in order():
        times=[]
        for i in ids:
            cost=.009 if arm=='B' else .010
            times.append([t,t+cost,t-.0002,t+.012,t-.001]);t+=.02
        rows.append(dict(round=r,pair=p,side=s,arm=arm,ids=ids,thermal=0,time=times))
    put('result',dict(hashes=hashes,restored='test',samples=rows))
    out=reduce(folder)
    assert not out['screenOnly'] and [k for k,v in out['checks'].items() if not v]==['hardware']
    records[0]['slots'][3]=0.
    put('images',dict(hashes=hashes,frames=records))
    try:reduce(folder)
    except AssertionError:print('synthetic 48 image records + 512 packet frames, wrong hardware and wrong contact weight correctly blocked')
    else:raise AssertionError('invalid slot accepted')
if __name__=='__main__':
    with tempfile.TemporaryDirectory(dir=here) as temp:check(Path(temp))

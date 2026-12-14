"""Read-only decoder for one frozen W27 capture only. No application launch.
Record layouts are empirical. Fail closed on changes and cross-check the Xcode primitive counts.
"""
from pathlib import Path
import csv, hashlib, json, math, plistlib, re, struct, zlib


if not __debug__:
    raise RuntimeError('Requires assertions')
wave = Path('output/performance-daily-wave27-20261212')
evidence = Path('output/local-test-runs/8a51b7e76e294236a7cdaafc5fcc48f6/evidence/W27')
trace = wave / 'third.gputrace'
meta = plistlib.loads((trace/'metadata').read_bytes())
assert meta['(uuid)']=='E610B16A-9CC3-46E2-AFC9-144BCA8DC850'
provenance = {}

def read(path):
    b = path.read_bytes()
    provenance[str(path)] = hashlib.sha256(b).hexdigest()
    return b

def u(data, offset=0):
    return struct.unpack_from('<Q', data, offset)[0]

def name(data, offset=8):
    return data[offset:].split(b'\0',1)[0]

def records(path):
    raw = read(path)
    assert raw[:8] == b'MTSP\x00\x04\0\0'
    off = 8
    while off<len(raw):
        length, tag = struct.unpack_from('<Ii', raw, off)
        assert 40<=length<=len(raw)-off
        sig = name(raw[off:off+length],36)
        start = off+36+((len(sig)+4)//4)*4
        yield off,tag,sig,raw[start:off+length]
        off += length
    assert off == len(raw)

idx,store = read(trace/'index'),read(trace/'store0')
keys=idx[idx.index(b'(control device info)'):].split(b'\0')
assert idx[:4]==b'xdic' and len(keys)==1732
def block(k):
    assert keys.count(k)==1
    size,compressed,off,kind=struct.unpack_from('<IIQQ',idx,49172+24*keys.index(k))
    if kind==1:
        data=zlib.decompress(store[off:off+compressed])
    else:
        assert kind==2 and re.fullmatch(rb'MTLBuffer-\d+-\d+',k)
        path=(trace/k.decode()).resolve()
        assert path.parent==trace.resolve()
        data=read(path)
    assert size==len(data)
    return data

def named_ref(tag):
    return {u(d,len(d)-8):name(d) for o,t,s,d in res if t==tag}

cmd=list(records(trace/'capture'))
res=list(records(next(trace.glob('device-resources-*'))))
assert (len(cmd),len(res))==(1648,9927)
textures,pipelines,libraries=map(named_ref,[-16310,-16303,-16305])
functions={u(d,len(d)-8):u(d) for o,t,s,d in res if t==-16290}
indices=named_ref(-16313)
def texture(handle):
    b=block(textures[handle])
    assert u(b)==225
    return [u(b,i) for i in (24,32,56,16)]

def compact(s):
    return re.sub(r'\s+', '',re.sub(r'//[^\n]*','',s))

surface=read(evidence/'TaiNi-0.surface')
scene=json.loads(read(evidence/'scene.json'))
assert hashlib.sha256(surface).hexdigest()==scene['materials'][0]['sha']=='8576121e91a43a17cc4268ff5af826eda4721fa38aa513507b88cc126e7b1b49'
assert scene['ltc']=='unsupported-source' and scene['device']=='Apple A16 GPU'
body=compact(surface.decode().split('#pragma body')[1])
assert 'unknown surface' in json.loads(read(evidence/'ab-error.json'))['reason']
assert not surface.count(b'E=result.E;unoccludedE=result.unoccludedE;S=result.S;')
counters=list(csv.DictReader(read(wave/'A16-counters.csv').decode().splitlines()))
assert len(counters)==12

def grid(camera,balls):
    # Each 4x4 pixel cell contributes its center ray. Intersect only the nominal
    # world-space XZ rectangle, *before* pockets, geometry, occlusion and MSAA.
    m=camera[16:32]
    eye=m[12:15]
    sx,sy=camera[32],camera[37]
    assert abs(sy/sx-2360/1640)<1e-4 and abs(eye[1]-1.524379)<.001
    assert abs(camera[43]+1)<1e-6 and max(abs(camera[i]) for i in (33,34,36,38,40,41,44,45))<1e-6
    bounds=[]
    for x,z,h,w in balls:
        if w<=0:continue
        top=h+.028575
        assert top<2.2
        b=.028575+top/(2.2-top)*(math.hypot(x,z)+3.0931346330254206)
        bounds.append((x,z,b*b))
    inside=near=0
    for j in range(2,1640,4):
        v=(1-2*j/1640)/sy
        for i in range(2,2360,4):
            h=(2*i/2360-1)/sx
            dx,dy,dz=(m[k]*h+m[4+k]*v-m[8+k] for k in range(3))
            if dy>=0:continue
            t=(.8-eye[1])/dy
            x,z=eye[0]+t*dx,eye[2]+t*dz
            if abs(x)>1.27 or abs(z)>.635:continue
            inside+=1
            near+=any((x-x0)**2+(z-z0)**2<=b2 for x0,z0,b2 in bounds)
    return dict(step=4,onRectangle=inside,possibleShadow=near,possiblePct=100*near/inside,
                shareOfLampSamplesPct=100*near*64/(near*64+(inside-near)*8))

inventory=json.loads(read(Path('output/local-test-runs/d2f8b17a13d74432937e2abf56dc44de/evidence/geometry.json')))
legCounts={e['primitiveCount']*3 for n in inventory['nodes'] for e in n['elements']
           if e['material']=='MG_Gold' and e['primitiveType']==0}
assert {48429,197472}<=legCounts

def inspect_pass(start,counter,depth):
    off,tag,sig,desc=cmd[start]
    assert (tag,sig)==(-16353,b'CU')
    encoder=u(desc,32)
    cb=u(desc)
    attachments=block(name(desc))
    assert u(attachments)==225
    shadow_id=u(block(b'3E6826ED020127F0'),24)
    targets=[texture(u(attachments,i)) for i in ([24] if depth else [24,56,160])]
    assert targets==([[1024,1024,1,252]] if depth else
                     [[2360,1640,4,115],[2360,1640,1,115],[2360,1640,4,252]])
    updates={u(d,8):name(d,16) for _,tag,_,d in cmd[:start] if tag==-10240 and u(d)==cb}
    draws=[]
    state={}
    bound={}
    extra={}
    for pos,tag,sig,d in cmd[start+1:]:
        if u(d)!=encoder:break
        if tag==-16279:ps=u(d,8)
        if tag==-16263:bound[u(d,24)]=(u(d,8),u(d,16))
        if tag==-16260:
            n=int(re.fullmatch(rb'C@(\d+)t@2ul',sig).group(1))
            state['textures']=[u(d,8+i*8) for i in range(n)]
        if tag==-16248:
            assert sig==b'Cululultul' and u(d,8)==3 and u(d,16)%3==0
            count=u(d,16)
            row=dict(draw=len(draws)+1,offset=pos,indices=count)
            if count in (48429,58830,197472,300342):
                assert u(d,24)==1 and u(d,40)==0
                ib=indices[u(d,32)]
                assert (trace/ib.decode()).stat().st_size>=count*4
                pipeline=block(pipelines[ps])
                vs,fs=(libraries[functions[u(pipeline,i)]] for i in (8,16))
                assert vs==fs and re.fullmatch(rb'[0-9A-F]+',fs)
                program=read(trace/fs.decode()).decode()
                row.update(indexResource=ib.decode(),source=fs.decode(),pipeline=pipelines[ps].decode())
                if count==58830:
                    assert body in compact(program)
                    bindings=[d[12:].split(b'\0')[0] for _,tag,_,d in res if tag==-12272 and len(d)>12 and u(d)==ps]
                    assert {b'contactBalls',b'contactUniforms',b'bakedRailAO'}<=set(bindings)
                    assert (b'u_shadowTexture0' in bindings)==(not depth)
                    row['material']='TaiNi'
                    if not depth:
                        assert shadow_id in state['textures']
                        def uniform(slot,n):
                            addr,offset=bound[slot]
                            return block(updates[addr])[offset:offset+n]
                        balls=list(struct.iter_unpack('<4f',uniform(5,256)))
                        cam=struct.unpack('<64f',uniform(1,256))
                        extra['balls']={i:b for i,b in enumerate(balls) if b[3]>0}
                        assert len(extra['balls'])==5
                        extra['eye']=cam[28:31]
                        extra['gridEstimate']=grid(cam,balls)
                elif count==300342:
                    assert 'inlayY > 0.82' in program
                    row['material']='White'
                else:
                    # Depth uses a different program. Match shared index buffers below.
                    assert count in legCounts
                    if not depth:
                        assert '_surface.diffuse.rgb *= v62PanelDiffuse(p,n)/3.14159265+0.26;' in program
                    row['material']='MG_Gold'
            draws.append(row)
    triangles=sum(x['indices'] for x in draws)//3
    assert len(draws)==(24 if depth else 83)
    assert triangles==int(counter['Primitives']) and int(counter['Partial Render Count'])==0
    fields=['Encoder Label','CommandBuffer Label','GPU Time','Primitives','Fragment Stage Time','Vertex Stage Time',
            'ALU Limiter','Texture Read Limiter','FS Invocations','FS ALU Instructions','Average Pixel Overdraw']
    return dict(offset=off,attachments=targets,draws=len(draws),primitives=triangles,
                identified=[d for d in draws if 'source' in d],xcode={k:counter[k] for k in fields},**extra)

starts=[i for i,(_,t,_,d) in enumerate(cmd) if t==-16353 and name(d) in (b'3E6826ED020127F0',b'7FFB2928E0360CFE')]
assert len(starts)==4
passes=[inspect_pass(start,counters[k],k in (4,8)) for start,k in zip(starts,[4,6,8,10])]
for i in (0,2):
    j,h=starts[i:i+2]
    assert u(cmd[j][3])==u(cmd[h][3]) and sum(t==-16352 for o,t,s,d in cmd[j:h])==1
    assert [d['indexResource'] for d in passes[i]['identified']]==[d['indexResource'] for d in passes[i+1]['identified']]
assert passes[1]['balls']==passes[3]['balls']
print(json.dumps(dict(capture=meta['(uuid)'],scene=scene,passes=passes,inputs=provenance),indent=2))

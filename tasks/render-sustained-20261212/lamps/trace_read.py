"""Read only the frozen macOS capture. Layout derived from the project's W27 decoder."""
from pathlib import Path
import hashlib, json, plistlib, re, struct, zipfile, zlib
if not __debug__: raise RuntimeError("assertions required")
ev=Path("output/local-test-runs/746ae1a97e974ec3b6a0b8d202fd5819/evidence")
z=zipfile.ZipFile(ev/'trace.zip')
def get(p):
    return z.read('routes.gputrace/'+p)
uuid=plistlib.loads(get('metadata'))['(uuid)']
assert uuid=='21F9C6A9-4E4B-4B21-8A03-7A37CCA032D7'
def u(d,i=0):return struct.unpack_from('<Q',d,i)[0]
def name(d,i=8):return d[i:].split(b'\0',1)[0]
def records(p):
    data=get(p)
    assert data[:8]==b'MTSP\0\x04\0\0'
    i=8
    while i<len(data):
        n,t=struct.unpack_from('<Ii',data,i)
        assert 40<=n<=len(data)-i
        sig=name(data[i:i+n],36)
        yield i,t,sig,data[i+36+(len(sig)+4)//4*4:i+n]
        i+=n
    assert i==len(data)
idx,store=get('index'),get('store0')
assert idx[:4]==b'xdic' and struct.unpack_from('<II',idx,8)==(2048,721)
keys=idx[idx.index(b'(control device info)'):].split(b'\0')
assert len(keys)==722
def block(key):
    assert keys.count(key)==1
    size,c,off,kind=struct.unpack_from('<IIQQ',idx,24596+24*keys.index(key))
    if kind==1:raw=zlib.decompress(store[off:off+c])
    else:
        assert kind==2 and re.fullmatch(rb'MTLBuffer-\d+-\d+',key)
        raw=get(key.decode())
    assert len(raw)==size
    return raw
cmd=list(records('capture'))
res=list(records('device-resources-0x100909100'))
def refs(tag):return {u(d,len(d)-8):name(d) for _,t,_,d in res if t==tag}
textures,pipelines,libraries=map(refs,[-16310,-16303,-16305])
functions={u(d,len(d)-8):u(d) for _,t,_,d in res if t==-16290}
labels={u(d):name(d).decode() for _,t,_,d in cmd if t==-16365}
def texture(h):
    if not h:return None
    raw=block(textures[h])
    assert u(raw)==225
    return [u(raw,i) for i in (24,32,56,16)]
def pipeline_info(ps):
    desc=block(pipelines[ps])
    lib=libraries[functions[u(desc,16)]].decode()
    src=get(lib).decode()
    slots={}
    for _,t,_,e in res:
        if t==-12272 and len(e)>12 and u(e)==ps:
            key=name(e,12)
            if key in [b'u_areaLightBakedDataTexture',b'u_normalTexture',b'u_roughnessTexture',b'u_radianceTexture',b'u_specularDFGDiffuseHammonTexture',b'u_irradianceTexture',b'h18Table0',b'h18Table1',b'temporalField0',b'temporalField1',b'scn_lights',b'u_shadowTexture0',b'u_shadowTexture1',b'u_shadowTexture2',b'u_shadowTexture3',b'contactUniforms',b'bakedRailAO',b'bedRailVisibility']:
                slot=struct.unpack_from('<I',e,12+((len(key)+4)//4)*4+20)[0]
                assert slots.setdefault(key.decode(),slot)==slot
    return lib,src,slots
def passes():
    # Handles can be reused by a later unlabeled sentinel clear.
    active={}
    for start,(_,tag,_,d) in enumerate(cmd):
        if tag==-16365: active[u(d)]=name(d).decode()
        if tag==-16361: active.pop(u(d),None)
        if tag!=-16353 or u(d) not in active: continue
        label=active[u(d)]
        encoder=u(d,32)
        a=block(name(d))
        assert u(a)==225
        updates={u(x,8):name(x,16) for _,t,_,x in cmd[:start] if t==-10240 and u(x)==u(d)}
        draws=[]
        slots,bound={},{}
        for pos,t,sig,x in cmd[start+1:]:
            if u(x)!=encoder:break
            if t==-16279:ps=u(x,8)
            if t==-16263:slots[u(x,24)]=u(x,8),u(x,16)
            if t==-16261:bound[u(x,16)]=u(x,8)
            if t==-16260:
                n=int(sig.split(b'@')[1].split(b't')[0])
                first=u(x,8+n*8)
                for j in range(n):bound[first+j]=u(x,8+8*j)
            if t==-16248:
                assert u(x,8)==3 and u(x,16)%3==0
                draws.append((u(x,16),ps,slots.copy(),bound.copy()))
        yield label,a,updates,draws

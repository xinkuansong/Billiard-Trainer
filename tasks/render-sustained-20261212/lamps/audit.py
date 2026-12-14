"""Reconstruct the main and shadow pass bindings and compare raw BGRA data, no GPU."""
from trace_read import (Path, hashlib, json, re, struct, ev, uuid, cmd, res, labels,
                        u, block, texture, pipeline_info, passes)
def sha(raw):
    return hashlib.sha256(raw).hexdigest()
def read(p):
    return json.loads(p.read_bytes())
def compact(s):
    return re.sub(r'\s+','',re.sub(r'//[^\n]*','',s))
run=read(ev.parent/'run.json')
assert run['exit_code']==0 and run['state']=='reclaimed'
for name,digest in run['evidence_sha256'].items():
    assert sha((ev/name).read_bytes())==digest
for name,digest in read(ev/'inputs.json').items():
    assert sha(Path(name).read_bytes())==digest
assert (len(cmd),len(res))==(464,8433)
assert len(labels)==4 and set(labels.values())==set(read(ev/'capture.json'))
out=dict(uuid=uuid,run=run['id'],trace=run['evidence_sha256']['trace.zip'],scenes={})
terms=[
    '_surface.diffuse.rgb=float3(0.0);','_surface.metalness=1.0;',
    'pbr.albedo = surface.diffuse.rgb;',
    'pbr.reflectance = mix(PBR_F0_NON_METALLIC, pbr.albedo, surface.metalness);',
    'pbr.probeReflectance = pbr.reflectance * specularDFG.r + specularDFG.g;',
    'pbr.envSpecular += pbr.probeReflectance * LD * surface.ambientOcclusion * environmentIntensity;',
    'specular += specularAmount * lightColor * pbr.reflectance;',
    'color += _lightingContribution.pbr.envSpecular;','color += _surface.emission.rgb;']
def composition(src):
    assert all(q in src for q in terms)
    calls=re.findall(r'_lightingContribution\.add_(\w+)\(scn_lights\[(\d+)\]',src)
    area=src.split('void add_area_rectangle(scn_light light,',1)[1].split('void add_area_polygon',1)[0]
    assert 'specular += specularAmount * lightColor * pbr.reflectance;' in area
    assert 'effectiveAlbedo = mix(float3(1.0), float3(0.0), surface.metalness)' in area
    return dict(firstLines=[src[:src.index(q)].count('\n')+1 for q in terms],calls=calls)
archive=read(Path(__file__).resolve().parents[1]/'w27/map.json')
sources={v['source'] for i in [1,3] for v in archive['passes'][i]['identified'] if v.get('material')=='TaiNi'}
assert sources=={'BA0871DC07C7EAEE'}
path=Path('output/performance-daily-wave27-20261212/third.gputrace')/next(iter(sources))
assert sha(path.read_bytes())==archive['inputs'][str(path)]
out['terms']=terms
out['olderW8']=composition(path.read_text())
shadow={}
for label,a,updates,draws in passes():
    route,arm=label.split('-')
    old=arm=='installed'
    frame=out['scenes'].setdefault(label,dict())
    target=texture(u(a,24))
    if not draws:
        assert target==[2360,1640,1,81] and 'main' in frame and 'output' not in frame
        frame['output']=target
        continue
    depth=target==[1024,1024,1,252]
    if depth:
        assert old and label not in shadow
        shadow[label]=u(a,24)
    else:
        assert target==[2360,1640,4,115] and texture(u(a,56))==[2360,1640,1,115]
    counts=[x[0] for x in draws]
    stage='depth' if depth else 'main'
    assert len(draws)==10 and counts.count(58830)==1 and stage not in frame
    result=dict(target=target,indices=counts,triangles=sum(counts)//3)
    nshadow=0
    for count,ps,bs,ts in draws:
        lib,src,slots=pipeline_info(ps)
        names=[k for k in slots if k.startswith('u_shadowTexture')]
        assert len(names)==int(old and not depth)
        if names:
            assert ts[slots[names[0]]]==shadow[label]
            nshadow+=1
        if count!=58830:continue
        body=(ev/(route+'-base.surface')).read_text().split('#pragma body')[1]
        assert compact(body) in compact(src)
        addr,off=bs[slots['contactUniforms']]
        assert block(updates[addr])[off:off+256]==(ev/'balls.bin').read_bytes()
        result.update(clothSource=lib,clothSlot=slots['contactUniforms'])
        if depth:continue
        maps={k:[v,texture(ts[v])] for k,v in slots.items() if k not in ('contactUniforms','scn_lights')}
        assert maps['bakedRailAO'][1][:2]==[128,64]
        assert all(maps[k][1][:2]==[2048]*2 for k in ['u_normalTexture','u_roughnessTexture'])
        assert all((k in maps)==(route=='B3') for k in ['temporalField0','temporalField1','h18Table0','h18Table1','bedRailVisibility'])
        addr,off=bs[slots['scn_lights']]
        lights=block(updates[addr])
        types=re.findall(r'_lightingContribution\.add_(\w+)\(scn_lights\[(\d+)\]',src)
        assert sorted(t for t,_ in types)==['area_rectangle']*2+(['directional','spot'] if old else [])
        rgba=[]
        for t,i in types:
            assert int(i)==len(rgba)
            color=struct.unpack_from('<4f',lights,off+256*int(i))
            assert color[:3]==((28.15936279296875,)*3 if t=='area_rectangle' else (0.,)*3)
            if t=='spot':
                assert names==['u_shadowTexture'+i] and 'add_spot(scn_lights['+i+'], '+names[0]+', u_shadowKernel, 8)' in src
            rgba.append([t,color])
        result['composition']=composition(src)

        result.update(textures=maps,lights=rgba)
    result['shadowBindings']=nshadow
    frame[stage]=result
assert sum(t==-16248 for _,t,_,_ in cmd)==sum(len(f[k]['indices']) for f in out['scenes'].values() for k in ('main','depth') if k in f)==60
ref=Path('output/local-test-runs/8e4d71b242e1444fb033255077313261/evidence')
diffs=[]
images=[]
for route in ['W30','B3']:
    a,b=[out['scenes'][route+'-'+k] for k in ('installed','detached')]
    assert a['output']==b['output'] and a['depth']['indices']==a['main']['indices']
    assert sorted(a['main']['indices'])==sorted(b['main']['indices']) and a['main']['indices']!=b['main']['indices']
    assert 'depth' not in b
    row,=read(ev/(route+'-checks.json'))
    assert row['k']==row['pose']==0 and row['a']==row['back']==row['aa']
    assert read(ref/(route+'-checks.json'))['checks'][0]['a']==row['b']
    x,y=[(ev/(route+'-'+k+'.bgra8')).read_bytes() for k in ('installed','detached')]
    assert len(x)==len(y)==2360*1640*4
    for data,arm,key in [(x,'installed','a'),(y,'detached','b')]:
        assert sha(data)==row[key]==read(ev/'capture.json')[route+'-'+arm]
    images.append(x)
    changes=[(i//4%2360,i//4//2360,x[i:i+4].hex(),y[i:i+4].hex()) for i in range(0,len(x),4) if x[i:i+4]!=y[i:i+4]]
    deltas=[abs(c-d) for _,_,f,g in changes for c,d in zip(bytes.fromhex(f),bytes.fromhex(g)) if c!=d]
    assert row['diff']==dict(changedPixels=len(changes),changedChannels=len(deltas),maximumChannelDifference=max(deltas))
    diffs.append(changes)
assert diffs[0]==diffs[1]
out['sameDifferencesXY_BGRA']=diffs[0]
out['installedRouteDifferentPixels']=sum(images[0][i:i+4]!=images[1][i:i+4] for i in range(0,len(images[0]),4))
print(json.dumps(out,indent=2))

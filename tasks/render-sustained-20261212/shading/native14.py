"""Offline only, from the repository root. Empirical layouts for these two traces only."""
from pathlib import Path
import sys, hashlib, json, struct, re
sys.dont_write_bytecode = True
root = Path('tasks/render-sustained-20261212')
sys.path.insert(0, str(root / 'lamps'))
import trace_read as mac
exec((root / 'w27/map_capture.py').read_text().split('passes=[')[0])
with (mac.ev / 'trace.zip').open('rb') as stream:
    digest = hashlib.file_digest(stream,'sha256').hexdigest()
assert digest == json.loads((mac.ev.parent/'run.json').read_text())['evidence_sha256']['trace.zip']
old = json.loads((root/'w27/map.json').read_text())
out = []
for host, commands, resources, raw, libs, psos, fns, tex, load in [
    ('W27',cmd,res,block,libraries,pipelines,functions,texture,lambda key: read(trace/key)),
    ('Mac',mac.cmd,mac.res,mac.block,mac.libraries,mac.pipelines,mac.functions,mac.texture,mac.get)
]:
    states = {u(d,len(d)-8):name(d) for _,tag,_,d in resources if tag==-16309}
    for i,(pos,tag,sig,d) in enumerate(commands):
        if tag!=-16248 or u(d,16)!=58830: continue
        start=next(j for j in range(i,0,-1) if commands[j][1]==-16353)
        cb,enc=(u(commands[start][3],o) for o in (0,32))
        updates={u(x,8):name(x,16) for _,t,_,x in commands[:start] if t==-10240 and u(x)==cb}
        buffers, samplers, maps = {}, {}, {}
        for _,t,s,x in commands[start+1:i]:
            assert u(x)==enc
            if t==-16279: ps=u(x,8)
            if t in (-16278,-16263): buffers[t,u(x,24)]=u(x,8),u(x,16)
            if t==-16259: samplers[u(x,16)]=u(x,8)
            if t==-16261: maps[u(x,16)]=u(x,8)
            if t==-16260:
                n=int(re.fullmatch(rb'C@(\d+)t@2ul',s).group(1))
                assert u(x,16+8*n)==n
                for j in range(n): maps[u(x,8+8*n)+j]=u(x,8+8*j)
        lib=libs[fns[u(raw(psos[ps]),16)]].decode()
        slots, fields = {}, {}
        for _,t,_,x in resources:
            if t!=-12272 or u(x)!=ps: continue
            k=name(x,12).decode('ascii',errors='replace')
            at=12+((len(name(x,12))+4)//4)*4
            stage=struct.unpack_from('<I',x,8)[0]
            if stage in (103,104): slots[stage,k]=struct.unpack_from('<I',x,at+20)[0]
            if k in ('textureTransforms','normalIntensity','roughnessIntensity'):
                assert fields.setdefault(k,u(x,at))==u(x,at)
        target=tex(u(raw(name(commands[start][3])),24))
        if target==[1024,1024,1,252]: continue
        assert target==[2360,1640,4,115]
        assert fields==dict(textureTransforms=256,normalIntensity=176,roughnessIntensity=208)
        vb,fb=[buffers[t,slots[stage,'scn_commonprofile']] for t,stage in [(-16278,103),(-16263,104)]]
        assert vb==fb
        mat=raw(updates[vb[0]])[vb[1]:vb[1]+384]
        intensities=[struct.unpack_from('<f',mat,fields[k])[0] for k in ('normalIntensity','roughnessIntensity')]
        assert struct.pack('<ff',*intensities)==struct.pack('<ff',0.65,1)
        assert mat[256:]==struct.pack('<16f',2,0,0,0,0,2,0,0,0,0,1,0,0,0,0,1)*2
        taps=['u_normalTexture','u_roughnessTexture']
        ids=[slots[104,k+'Sampler'] for k in taps]
        a,b=[samplers[j] for j in ids]
        assert a==b and len(set(ids))==2
        desc=raw(states[a])
        vec=struct.unpack_from('<9Q',desc)
        assert vec==(225,1,1,2,1 if host=='W27' else 16,2,2,2,1)
        names=taps+['u_radianceTexture','u_irradianceTexture','u_specularDFGDiffuseHammonTexture','bakedRailAO']
        bindings={k: slots[104,k] for k in names}
        assert all(maps[j] for j in bindings.values())
        assert maps[bindings[taps[0]]]!=maps[bindings[taps[1]]]
        assert all(tex(maps[bindings[k]])==[2048,2048,1,70] for k in taps)
        source=load(lib).decode()
        terms=['u_roughnessTexture.sample(', 'u_normalTexture.sample(', 'scn_filteredAlphaFromRoughness(_surface.normal, roughness)', 'float clothFiber', '_lightingContribution.prepareForPBR(', '_lightingContribution.add_global_probe(u_radianceTexture']
        lines=[source[:source.index(term)].count('\n')+1 for term in terms]
        assert lines==sorted(lines)
        assert all(f'textureTransforms[{j}] * float4(_geometry.texcoords[0]' in source for j in (0,1))
        out.append(dict(host=host,offset=pos,shader=lib,bindings=bindings,samplerSlots=ids,
                        shared=states[a].decode(),descriptor=vec,intensity=intensities,uvScale=[2,2],lines=lines))
assert all(old['inputs'][path]==value for path,value in provenance.items())
assert [row['shader'] for row in out]==['BA0871DC07C7EAEE']*2+['7D9D0C39CCF9639A','1A4B574F2A33B886','806B064CF40F8EEC','3E99276F767DA454']
assert [row['host'] for row in out]==['W27']*2+['Mac']*4
print(json.dumps(dict(uuids=[meta['(uuid)'],mac.uuid],zipSHA=digest,draws=out),indent=2))

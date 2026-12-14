"""Dedicated plane sampler A/B, all archived mip levels, no native material edits."""
from pathlib import Path
from variants import once,span
def packed(src):
    s=once(src,'texture2d<float> roughness [[texture(1)]],','')
    return span(s,' float3 nt=normal.sample',' nt.y=-nt.y;', '''
 constexpr sampler aniso5(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy(16));
 float4 value=normal.sample(aniso5,vert.uv);
 float3 nt=value.xyz*2-1;
 float rough=value.a;
 ''')
def prepare(src):
    for a,b in [
        ('let textures=try [142,139,136]', 'let textures=try [142,139,136,143]'),
        ('for (i,t) in textures.enumerated(){e.setFragmentTexture(t,index:i)}','''e.setFragmentTexture(textures[current=="packed" ? 3:0],index:0)
            if current != "packed" {e.setFragmentTexture(textures[1],index:1)}
            e.setFragmentTexture(textures[2],index:2)'''),
        ('variants+["zones"]','variants'),
        ('if ["zones","scalar","f15"].contains(key) {','if ["packed","f15"].contains(key) {'),
        ('let inputHash=sha(balls)','try need(hashes["packed"]==hashes["f15"],"packed output mismatch");let inputHash=sha(balls)'),
        ('for (round,sequence) in order.enumerated() {','current="f15";_=try t.batch(30);for (round,sequence) in order.enumerated() {'),
        ('if key=="f15" && idx==sequence.count-1 {','do {')]:
        src=once(src,a,b)
    return src
def resources(work,ev):
    import numpy as np,json,hashlib
    levels=[]
    for i in range(12):
        a,b=[np.fromfile(work/f'{x}-{i}','u1').reshape(-1,4) for x in (142,139)]
        assert len(a)==len(b)==(2048>>i)**2
        c=a.copy()
        c[:,3]=b[:,0]
        path=work/f'143-{i}'
        c.tofile(path)
        saved=np.fromfile(path,'u1').reshape(-1,4)
        assert np.array_equal(saved[:,:3],a[:,:3]) and np.array_equal(saved[:,3],b[:,0])
        levels.append(dict(size=len(c)*4,sha=[hashlib.sha256(z.tobytes()).hexdigest() for z in [a,b,saved]]))
    (ev/'levels.json').write_text(json.dumps(levels,indent=2))
if __name__=='__main__':
    t=Path(__file__).with_name('run.py').read_text()
    t=once(t,"'probe.swift','PLAN.md'","'probe.swift','PLAN.md','pack.py','PACK.md'")
    t=span(t,"variants=routes(","(ev/'orders.json').write_text",'''resources(work,ev)
src=frozen('forward.metal')
variants={'f15':src,'packed':packed(src)}
for k,source in variants.items():(ev/(k+'.metal')).write_text(source)
names=list(variants)
orders=[s for _ in range(8) for s in (['f15','f15','packed'],['packed','f15','f15'])]
''')
    t=once(t,"(ev/'main.swift').write_text(s)","(ev/'main.swift').write_text(prepare(s))")
    t=t[:t.index('        def pixels(k):')]+'''        assert item['images']['f15']==item['images']['packed']
        images[pose]=item['images']
(ev/'images.json').write_text(json.dumps(images,indent=2))
'''
    exec(t)

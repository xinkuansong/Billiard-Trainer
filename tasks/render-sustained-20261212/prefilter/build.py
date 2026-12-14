"""Freeze both surface strings and compile full fragment wrappers for AIR inspection."""
from pathlib import Path
from hashlib import sha256
import os, re, json, difflib, subprocess, shutil

if not __debug__: raise RuntimeError("Checks required")
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
old=Path('output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence')
def sha(path):
    return sha256(Path(path).read_bytes()).hexdigest()
def once(text,x,y):
    assert text.count(x)==1,x
    return text.replace(x,y)

def wrap(source):
    decl,body=source.split('#pragma body')
    textures=re.findall(r'^texture[23]d<float> \w+;',decl,re.M)
    for t in textures: decl=once(decl,t,'')
    decl=once(decl,'QiuJiContactUniforms contactUniforms;','')
    params=', '.join(t[:-1]+' [[texture('+str(i)+')]]' for i,t in enumerate(textures))
    return '#include <metal_stdlib>\nusing namespace metal;\n'+re.sub(r'#pragma .*','',decl)+"""
struct F { float4x4 inverseViewTransform; };
struct S { float3 position,normal,geometryNormal; float4 diffuse,emission,multiply; float roughness,metalness,ambientOcclusion; };
fragment float4 surface(float4 loc [[position]],constant F &scn_frame [[buffer(0)]],
    constant QiuJiContactUniforms &contactUniforms [[buffer(1)]],device const S *input [[buffer(2)]],
    """+params+""") {
    S _surface=input[uint(loc.x)+uint(loc.y)*2360u];
"""+body+'\nreturn float4(_surface.emission.rgb,_surface.ambientOcclusion);\n}\n'

def generate():
    index=old/'sha.json'
    assert sha(index)=='4657f12892bc2b9fde57bec54d7118a6ac534cf20a68cd4461e03a81c06706bf'
    manifest=json.loads(index.read_text())
    for path,digest in manifest.items(): assert sha(path)==digest,path
    for p,h in json.loads((here.parent/'load/data.json').read_text())['source']['checked'].items():
        if '/Scene/' in p: assert sha(p)==h
    for f in ['camera.bin','balls.bin']: shutil.copyfile(old/f,ev/f)
    variants={}
    for key in ('W30','B3'):
        src=old/(key+'-base.surface')
        assert str(src.resolve()) in manifest or str(src) in manifest
        s=src.read_text()
        start=s.index('bool shadowPossible=false;')
        end=s.index('bool diagnosticConeEligible=',start)
        raw=s[start:end]
        assert raw.count('shadowPossible=shadowPossible ||')==16
        outside="""float4 rect=contactUniforms.supportRect;
bool skipSupport=p.x<rect.x || p.x>rect.y || p.z<rect.z || p.z>rect.w;
"""
        guarded=once(raw,'bool shadowPossible=false;',outside+'bool shadowPossible=false;\nif(!skipSupport) {')+'}\n'
        decl='float4 contactBalls[16];'
        padded=decl+'\nfloat4 supportRect;'
        test=once(once(s,decl,padded),raw,guarded)
        assert once(once(test,guarded,raw),padded,decl)==s
        marker=test+'\nif(skipSupport) _surface.emission.rgb=float3(5,0,0);\n'
        for k,v in [('base',s),('guarded',test),('marker',marker)]:
            (ev/(key+'-'+k+'.surface')).write_text(v)
        (ev/(key+'.diff')).write_text(''.join(difflib.unified_diff(s.splitlines(True),test.splitlines(True),'base','guarded')))
        if variants: assert variants==(raw,guarded)
        variants=(raw,guarded)
    return variants

if __name__=='__main__':
    generate()
    for key in ['W30','B3']:
        for kind in ['base','guarded']:
            name=key+'-'+kind
            path=ev/(name+'.metal')
            path.write_text(wrap((ev/(name+'.surface')).read_text()))
            out=ev/(name+'.ll')
            subprocess.run(['xcrun','-sdk','macosx','metal','-O3','-ffast-math','-S','-emit-llvm',
                            '-fmodules-cache-path='+str(work/'mod'),str(path),'-o',str(out)],check=True)
            text=out.read_text()
            print(name, len(text),text.count('br i1'),text.count('fcmp '),text.count('air.dot.v2f32'))

"""Compose the R21 arithmetic with W70's existing material wrapper, in memory only."""
from pathlib import Path
import difflib, json, hashlib, tempfile
from verifyStrip import syntax

here=Path(__file__).resolve().parent
read=lambda p: json.loads(p.read_bytes())
sha=lambda s: hashlib.sha256(s.encode()).hexdigest()
job=Path('output/local-test-runs/34e5d576c81344f6bca19c33c77286c2')
blob=job/'evidence/ResponseProbe.bin'
assert hashlib.sha256(blob.read_bytes()).hexdigest()==read(job/'run.json')['evidence_sha256'][blob.name]
w=read(blob)['shaders']
r=read(here.parents[1]/'clear21/integration/verified.json')
r21=read(Path('output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/ResponseProbe.bin'))['shaders']
n,b=r21['N'],r21['B']
assert w['P']==w['N']==n and sha(n)==r['N'] and sha(b)==r['generatedSHA']==r['B']
assert sha(w['C'])==read(here/'prepared.json')['checks']['shaderSHA']['C']
# Extract only the three gate insertions. The fallback computation always comes from B.
edits=[]
a=n.splitlines(keepends=True)
c=w['C'].splitlines(keepends=True)
for mode,i,j,k,l in difflib.SequenceMatcher(None,a,c,autojunk=False).get_opcodes():
    if mode=='equal': continue
    assert mode=='insert'
    edits.append((''.join(a[i:i+2]),''.join(c[k:l])))
assert len(edits)==3
def apply(text,reverse=False):
    for mark,extra in edits:
        src,dst=mark,extra+mark
        if reverse: src,dst=dst,src
        assert text.count(src)==1
        text=text.replace(src,dst)
    return text
assert apply(n)==w['C']
consumer=apply(b)
assert apply(consumer,True)==b
assert consumer.count('heldLight.read(')==1 and consumer.index('cachedHold.w==.625f')<consumer.index('bool clear21=')
assert consumer.index('bool clear21=')<consumer.index('// v64ClothNap')<consumer.index('_surface.diffuse.rgb=float3(0.0);')
with tempfile.TemporaryDirectory(dir=here) as tmp:
    syntax(consumer,tmp,'R21Consumer')
print('R21 baseline, R21 seed surface, R21 fallback and isolated consumer syntax verified')
(here/'join70.json').write_text(json.dumps(dict(base=sha(b),seedSurface=sha(b),consumerSurface=sha(consumer),
    inverse=sha(apply(consumer,True)),insertions=len(edits),isolatedSyntax=True,screenTested=False),indent=2)+'\n')
# Remove dead guard rows only in storage. Keep the original projected float and predicate.
# Offset the integer coordinate only AFTER bounds/finite checks and conversion.
compact=consumer.replace('heldLight.get_height()==1216u','heldLight.get_height()==1088u').replace(
    'heldLight.read(uint2(uvHold))','heldLight.read(uint2(uvHold)-uint2(0u,64u))')
assert 'get_height()==1088u' in compact and 'heldLight.read(uint2(uvHold)-uint2(0u,64u))' in compact
assert 'float2(0.f,768.f)' in compact and 'float2(2.f,64.f)' in compact and 'float2(1638.f,1152.f)' in compact
assert all(768+j==832+(j-64) and 0<=j-64<1088 for j in range(64,1152))
with tempfile.TemporaryDirectory(dir=here) as tmp:
    syntax(compact,tmp,'R21Packed')
(here/'compact70.json').write_text(json.dumps(dict(sourceRow=832,rows=1088,width=1640,
    surface=sha(compact),oldLogical=1640*1216*8,newLogical=1640*1088*8,
    savedLogical=1640*128*8,allRowsMatched=1088,isolatedSyntax=True,screenTested=False),indent=2)+'\n')

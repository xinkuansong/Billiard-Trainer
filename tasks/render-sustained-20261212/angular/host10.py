from pathlib import Path
import sys
here10=Path(__file__).resolve().parent
sys.path.insert(0,str(here10.parent/'factor'))
from lib9 import *
import angular_variants as alg
# Reuse all seven verified geometry streams, depth states and inputs.
source=(here9/'visible.py').read_text()
exec(source[:source.index('variants=variants9()')])
for f in here10.iterdir():
    if f.suffix in ('.py','.metal','.swift') or f.name=='PLAN.md':
        shutil.copyfile(f,ev/('f10-'+f.name))
old9=Path('output/local-test-runs/c23ee936d47c4752bb433ab0dfe52555')
def sealed9(name):
    b=(old9/'evidence'/name).read_bytes()
    assert sha(b)==json.loads((old9/'run.json').read_bytes())['evidence_sha256'][name]
    return b.decode()
parent=sealed9('H.metal')
assert fetch('scaled.metal')==sealed9('scaled.metal')
assert json.loads((ev/'proxy.json').read_bytes())==json.loads(sealed9('proxy.json'))
def shaders():
    shutil.copyfile(here10/'block.json',ev/'f10-block.json')
    return dict(W=parent,A=alg.divide(parent,False),M=alg.divide(parent,True),
        B=alg.lobes(parent,False),F=alg.lobes(parent,True),I=alg.grazing(parent),E=alg.support(parent),Q=alg.uniformGate(parent))
def swift(test):
    v=dict(globals(),test=test)
    exec(source[source.index('s=program(test)'):source.index('time9(test,s,')],v)
    return v['s']

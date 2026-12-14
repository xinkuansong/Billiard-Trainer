"""A only. Reuse the previous W30/T comparison harness with a new integral and grazing inputs."""
from pathlib import Path
source=(Path(__file__).resolve().parent.parent/'deep/light.py').read_text()
exec(source[:source.index('def field(')].replace("'light.py'","'A.py'"))
shutil.copyfile(here.parent/'deep/light.py',ev/'harness.py')
def replace(s,stop):
    return s[:s.index('inline float rimEdge')]+(here/'A.metal').read_text()+s[s.index(stop):]
(ev/'W30-A.surface').write_text(replace(load('W30-T.surface').decode(),'// Research-only mask predicate'))
(ev/'A.metal').write_text(replace(load('T.metal').decode(),'kernel void'))
def one(s,a,b):
    assert s.count(a)==1
    return s.replace(a,b)
exec(source[source.index("(ev/'check.swift')"):source.index('rng=np.random')])
grazing=(here.parent/'contour/run.py').read_text()
from textwrap import dedent
exec(dedent(grazing[grazing.index('    rng=np.random.default_rng(20261213)'):grazing.index("    sets['horizon']")]))
after=source[source.index('data=np.concatenate(sets+[r])'):]
after=after.replace('Q=Q.tolist()','grazing=len(r)').replace('fallbackDifferences','outsideOldFitDifferences').replace(" and result[k]['outsideOldFitDifferences']==0","")
exec(after)

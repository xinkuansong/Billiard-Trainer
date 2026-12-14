from base12 import *
from strip12 import install,extend

def withoutLight(w):
    # Diagnostic only. Keep normal map, contact AO, tint, original draw and compute.
    a=w.index('float3 E,S;')
    b=w.index('// v64ClothNap:')
    return w[:a]+'float3 E=compressed(p,n),S=0;\n'+w[b:]
def setup(s):return install(s,ev,('H','Q'))
play('rolling',dict(W=parent,L=parent,R=R,A=parent,H=extend(parent),Q=parent,
                    X=withoutLight(parent)),1202,patch=setup)

"""Search quartic error itself, on fresh seeds, including the high camera subdomain."""
from pathlib import Path
s=Path(__file__).with_name('series.py').read_text()
s=s[s.index('def stress('):s.index('def verify(')].replace('lamp,ny,dr','lamp,ny,dr,minV').replace('731713','809213').replace('np.pi,.05','np.pi,minV').replace('e[1]','e[2]')
from series import *
exec(s)
print(json.dumps({str((len(l),n,v)):stress(l,n,r,v) for n,r in [(.99,.04),(.985,.05)] for v in [.05,.2] for l in [L8,L]},indent=1))

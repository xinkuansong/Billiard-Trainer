"""Check the actual literals, and the angle range for the horizon integral."""
from pathlib import Path
import re,json,numpy as np
file=Path(__file__).with_name('horizon.metal')
line=next(q for q in file.read_text().splitlines() if q.startswith('#define ANGLE'))
vals=np.array(re.findall(r'([0-9.]+)f',line),dtype='f').astype(float)
p,q=vals[:4],vals[4:]
assert len(q)==4 and np.all(vals>0)
L2=2.54**2+1.27**2
lowest=(2.12**2-L2)/(2.12**2+L2)
assert lowest>-.4
# Reconstruct the least-squares fit for the three-over-three coefficients.
x=np.linspace(-.4,1,10001)[:-1]
f=np.arccos(x)/np.sqrt(1-x*x)
b=np.column_stack([x**k for k in range(4)])
c=np.linalg.lstsq(np.column_stack([b,-b[:,1:]*f[:,None]]),f,rcond=None)[0]
assert np.max(abs(np.r_[c[:4][::-1],c[4:][::-1],1]-vals))<1e-7
t=np.linspace(-.4,1,140001)
a=np.arccos(t[:-1])/np.sqrt((1-t[:-1])*(1+t[:-1]))
den=np.polyval(q,t)
assert np.polyval(np.polyder(q),-.4)>0 and np.polyval(np.polyder(q,2),-.4)>0
floor=np.polyval(q,-.4)
# F=integral_0^infty 1/(s²+2zs+1) ds, so |F''|<=pi/.6^3.
# Bound the quotient second derivative by sums of absolute polynomial coefficients.
mag=lambda c,k:np.abs(np.polyder(c,k)).sum()
slope=mag(q,1)
curv=np.pi/.6**3 + mag(p,2)/floor+(2*mag(p,1)*slope+mag(p,0)*mag(q,2))/floor**2+2*mag(p,0)*slope*slope/floor**3
err=float(abs(np.polyval(p,t)/den-np.r_[a,1]).max())
envelope=err+curv*1.e-10/8
print(json.dumps(dict(minCos=lowest,denMin=floor,gridPeak=err,estimate=envelope,irradianceEstimate=5*6.484720616872635/np.pi*envelope),indent=1))

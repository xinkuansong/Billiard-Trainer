"""Incremental error when tabulating H at the current camera. No claim about H's own fit."""
from check import *
import hashlib,ast
blob=Path('output/local-test-runs/245706cf640e49adb31cd0e3018c0934/evidence/response.bin').read_bytes()
assert hashlib.sha256(blob).hexdigest()=='8c80c83f30e7106c7ed28b3ef1630070c1764daa720c383151fa39f4cdcefe9b'
T=np.frombuffer(blob,'<f2').reshape(2,17,17,32,33,4).transpose(4,2,3,1,0,5).astype(float)
def world(t,offset):
    i,j=np.indices((int(t+1-2*offset),int(2*t+1-2*offset)),dtype=float).reshape(2,-1)
    return np.c_[(j+offset)/t*1.27-1.27,i*0+.8,(i+offset)/t*1.27-.635]
def h(eye,x):
    v=unit(eye-x)
    z=np.c_[16*(1+x[:,0]/1.27),8*(1+x[:,2]/.635),np.arctan2(v[:,2],v[:,0])*16/np.pi,np.arccos(v[:,1])*32/np.pi]
    i=np.floor(z).astype(int);f=z-i
    y=0
    for d in np.ndindex(2,2,2,2):
        a,b,c,e=(i+d).T
        y=y+np.where(d,f,1-f).prod(1)[:,None,None]*T[a.clip(0,32),b.clip(0,16),c%32,e.clip(0,16)]
    return y.reshape(len(x),8)
data=json.loads((here.parent/'response/device.json').read_bytes())
out={}
for view in ['first','third']:
    eye=np.array(ast.literal_eval(data[view]['cfg']['camera'].split('(',1)[1][:-1]))[-1,:3]
    x=world(160,.5);ref=h(eye,x)
    for t in [32,64]:
        c=h(eye,world(t,0.)).astype('f2').astype(float).reshape(t+1,2*t+1,8)
        d=abs(lookup(c,x)-ref).reshape(-1,2,4)
        b=d[:,:,0]+np.sqrt(1-.97**2)*np.hypot(d[:,:,1],d[:,:,2])+.08*d[:,:,3]
        out[str((view,t))]=[stats(i) for i in b.T]
print(json.dumps(out,indent=1))

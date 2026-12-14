"""Geometric screen proxy for contact changes outside direct shadow support."""
from stage import np, matrix, ref, vfov, w, c
assert __debug__
cam=matrix(ref)[0]
f=1180/np.tan(vfov*np.pi/360)
y,x=np.mgrid[0:2360:8,0:1640:8]
rays=np.c_[(x.ravel()+4-820)/f,(1180-y.ravel()-4)/f,-np.ones(x.size)]@cam[:3,:3].T
ground=cam[:3,3]+((.8-cam[1,3])/rays[:,1,None])*rays
P=ground[(abs(ground[:,0])<1.18)&(abs(ground[:,2])<.55)&(rays[:,1]<0)][:,[0,2]]
def get(ts):
 b=min(w,key=lambda q:abs(q['start']-c-ts))
 assert b['p']==ref and max(abs(matrix(b['poses'][:16])[:,1,3]-.828575))<1e-6
 return matrix(b['poses'][:16])[:,[0,2],3]
def masks(ball):
 r=.028575
 bound=r+2*r/(2.2-2*r)*(np.linalg.norm(ball,axis=1)+3.0931346330254206)
 d2=((P[:,None,:]-ball[None,:,:])**2).sum(2)
 return d2<=bound[None,:]**2,np.prod(1-.0008165306*r/(r*r+d2)**1.5,axis=1)
print('domain',P.shape[0],x.size)
A=get(-.4)
base,ao=masks(A)
for ts in (.15,.5,1.25,2,3,4,5.5):
 B=get(ts)
 test,delta=masks(B)
 changed=(B!=A).any(1)
 ok=~(base[:,changed]|test[:,changed]).any(1)
 D=abs(ao[ok]-delta[ok])
 print(ts,np.count_nonzero(changed),round(100*ok.mean(),1),'AO delta',np.percentile(D,[0,10,50,95,100]).round(7),'sameF16',np.mean(ao[ok].astype('f2')==delta[ok].astype('f2')).round(3))

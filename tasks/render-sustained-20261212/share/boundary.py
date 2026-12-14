"""Locate the fast-math changes using the hashes of the two actual Metal buffers."""
from rows import *
import hashlib
root=Path('output/local-test-runs/7978d9d46d3e45c4bb50afa57c27b3e0')
raw=(root/'evidence/classification.json').read_bytes()
assert hashlib.sha256(raw).hexdigest()==json.loads((root/'run.json').read_bytes())['evidence_sha256']['classification.json']
safe,fast=[row for row in json.loads(raw) if row['state']==4]
assert not safe['fast'] and fast['fast'] and safe['classificationBitDifferences']==0
balls=rows(next(k for k in audit['inputs'] if k.endswith('scatter-overview/balls.bin')),4)
table=np.zeros((16,N,N,2,2),'<u4')
candidates=[]
def distance(ball,kind,guard):
    x,z,h,w=ball
    lx,ly,lz=(lights-[x,.8+h,z]).T[:,:,None]
    r,k=(R-EPS-guard-max(1.e-6,K*(h+DY+R)/(2.2-DY)),0.) if kind else (R+EPS+guard+1.e-6,K)
    D=lx*lx+ly*ly+lz*lz-(r+k)**2
    G=h*ly+r*(r+k)-lz*LINE
    return (D-lx*lx)[:,:,None]*LINE**2+2*(G*lx)[:,:,None]*LINE+(D*(LINE**2+h*h-r*r)-G*G)[:,:,None]
for j,b in enumerate(balls):
    for kind in [0,1]:
        mat=spans(b,kind)[2]
        table[j,:,:,:,kind]=np.packbits(mat.transpose(1,2,0),axis=2,bitorder='little').copy().view('<u4')
        gap=np.abs(distance(b,kind,GUARD))
        for idx in np.argpartition(gap.ravel(),4)[:4]:
            di,row,col=np.unravel_index(idx,gap.shape)
            candidates.append((float(gap[di,row,col]),j,int(row),int(col),int(di),kind,int(mat[di,row,col])))
assert hashlib.sha256(table.tobytes()).hexdigest()==safe['sha']
found=[]
for gap,j,z,x,di,kind,old in sorted(candidates)[:fast['classificationBitDifferences']]:
    table[j,z,x,di//32,kind]^=np.uint32(1<<(di%32))
    residual=distance(balls[j],kind,0.)[di,z,x]
    found.append(dict(slot=j,row=z,column=x,direction=di,mask=kind,original=old,fast=1-old,
                      gap=gap,residualWithoutGuard=float(residual)))
assert hashlib.sha256(table.tobytes()).hexdigest()==fast['sha']
assert all(v['mask']==0 and v['fast']==0 and v['residualWithoutGuard']>0 for v in found)
out=dict(run=root.name,safe=safe,fast=fast,changed=found)
print(found)
(here/'boundary.json').write_text(json.dumps(out,indent=2)+'\n')

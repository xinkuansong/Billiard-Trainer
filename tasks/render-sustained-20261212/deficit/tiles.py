from setup16 import *
ev,work=folders(['host.swift','tile.metal','tiles.py'])
for f in ['range','row','value','index','eyes']:
    (ev/(f+'.bin')).write_bytes(sealed(f+'.bin',full))
read=lambda f,t:np.fromfile(ev/(f+'.bin'),'<'+t)
values=read('value','f4');indices=read('index','u2');rows=read('row','u2').reshape(-1,2);r=read('range','u2')
active,local=np.unique(indices,return_inverse=True)
assert len(active)==227 and len(rows)==474
pv=[];pi=[];pr=[];start=0
for pos,last in rows:
    a=len(pv)//4
    pv.extend(values[start:last]);pi.extend(local[start:last]);start=last
    while len(pv)%4:pv.append(0.);pi.append(0)
    pr.append([a,len(pv)//4,pos//8,10+pos%8])
assert max(b[2] for b in pr)<10 and max(b[3] for b in pr)<16
sp=np.c_[r[:-1],r[1:]]
cost=np.diff(np.r_[0,np.array(pr)[r[1:]-1,1]])
lists=[[] for _ in range(8)];load=[0]*8
for k in np.argsort(-cost):
    j=min((i for i in range(8)if len(lists[i])<(3 if i<4 else 2)),key=lambda i:load[i])
    lists[j].append(k);load[j]+=int(cost[k])
jobs=[ls[j]for j in range(3)for ls in lists if j<len(ls)]
assert sorted(jobs)==list(range(20))
for f,x,t in [('pval',pv,'f4'),('pidx',pi,'u1'),('prow',pr,'u2'),('pspan',sp,'u2')]:
    np.asarray(x,dtype='<'+t).tofile(ev/(f+'.bin'))
base=sealed('full.metal',full).decode()
feature=base[base.index('    float2 uv='):base.index('    for(uint a=0;a<96;')]
tile=once((here/'tile.metal').read_text(),'// FEATURES',feature)
parts=base[base.index('kernel void features'):base.index('kernel void multiply15')].replace('features(','features16(')
parts=parts[:parts.index('    for(uint a=0;a<96;')]+'''    for(uint j=0;j<10;j++)basis[j*stride15+i]=X[j];
    for(uint j=0;j<6;j++)basis[(10+j)*stride15+i]=Z[j];
    for(uint j=0;j<227;j++){
        uint p16=active16[j];
        basis[(16+j)*stride15+i]=A[p16/32]*F[p16%32];
    }
    basis[243*stride15+i]=1.f/(1.f-eye.w+eye.w*dot(delta,delta));
}
'''
parts+=base[base.index('kernel void normalize15'):base.index('kernel void balance15')].replace('normalize15','normalize16').replace('480*','243*')
defs='\nconstant ushort active16[227]={'+','.join(map(str,active))+'};\nconstant ushort jobs16[20]={'+','.join(map(str,jobs))+'};\n'
(ev/'field.metal').write_text(base+defs+parts+tile)
s=sealed('field.swift',first).decode().split('func run(')[0].replace('.rgba16Float','.rgba32Float')
(ev/'main.swift').write_text(s+(here/'host.swift').read_text())
eyes=read('eyes','f4').reshape(-1,4)
for i,(_,_,eye,x)in enumerate(cases()):
    assert np.array_equal(eye.astype('f'),eyes[i,:3])
    x.astype('<f4').tofile(work/f'x{i}')
build(ev,work)
for mode in ['verify','time']:
    if mode=='time':wait(ev,'tile')
    with (ev/(mode+'.log')).open('w') as log:
        subprocess.run([work/'main',ev,work,'52',mode],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER=str(int(mode=='verify'))))
    if mode=='verify':
        for i in range(52):
            y=np.fromfile(ev/f'W{i}','<f4')
            for arm in ['P','T']:
                z=np.fromfile(ev/f'{arm}{i}','<f4')
                assert np.isfinite(z).all() and np.max(abs(z-y))<1e-4

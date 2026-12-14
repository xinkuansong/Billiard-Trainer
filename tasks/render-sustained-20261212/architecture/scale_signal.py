"""Offline lower bounds for two affine representations of historical direct specular.
No shading, rendering, builds or device work. Run from any directory with NumPy.
"""
from pathlib import Path
import hashlib, json
import numpy as np
root = Path(__file__).resolve().parents[3]
a = root/'output/render-lowdim-20261113/pixel-lowk-r3'
b = root/'output/render-activity-20261113/b3'
hashes = {}
def checked(p):
    hashes[str(p.relative_to(root))] = hashlib.sha256(p.read_bytes()).hexdigest()
    return p

bench = json.loads(checked(b/'benchmark-results.json').read_text())
fixture = json.loads(checked(a/'pixel-fixtures.json').read_text())
checked(b/'aa.metal')
checked(b/'benchmark.swift')
W,H = fixture['dimensions']
assert (W,H)==(600,400)
rows = []
for item in bench:
    if item['arm']!='aa': continue
    name = item['pose']
    f = a/name
    d = b/'benchmark-results'/name/'aa'
    x = np.fromfile(checked(f/'samples.bin'),'<f4').reshape(-1,12)
    assert hashes[str((f/'samples.bin').relative_to(root))] == item['inputSHA256']
    k = np.load(checked(f/'pixel-indices.npy'),allow_pickle=False)
    bed = np.load(checked(f/'bed-mask.npy'),allow_pickle=False)
    y = np.fromfile(checked(d/'reference-diagnostic.bin'),'<f4').reshape(-1,16)
    rgb = np.fromfile(checked(d/'reference-lighting.bin'),'<f4').reshape(-1,8)
    assert np.array_equal(y[:,8:],rgb)
    assert len(x)==len(k)==len(y)==len(bed) and np.all(np.diff(k.astype(int))>0)
    assert np.all(np.isfinite(x)) and np.all(np.isfinite(y)) and np.isin(y[:,3],[0,1]).all()
    grid = np.full(W*H,-1)
    ok = bed & (y[:,3]==0) & (np.abs(x[:,1]-.8)<.0005)
    grid[k[ok]]=np.where(ok)[0]
    t=4
    g=grid.reshape(H//t,t,W//t,t).transpose(0,2,1,3).reshape(-1,t*t)
    g=g[(g>=0).all(axis=1)]
    z=y[g,12:15].astype(float)
    data=x[g].astype(float)
    n=data[:,:,4:7]
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    v,u=np.indices((t,t))
    model=np.tile(np.stack([np.ones(t*t),u.ravel(),v.ravel()],axis=1),(len(g),1,1))
    out=dict(scene=name,visible=len(k),eligible_pixels=int(ok.sum()),blocks=len(g),
             covered_percent=round(100*g.size/len(k),3),
             far8_sample_share_percent=round(100*g.size*8/(8*len(k)+56*int(y[:,3].sum())),3))
    U=u.reshape(1,-1,1)/(t-1)
    V=v.reshape(1,-1,1)/(t-1)
    four=(1-V)*((1-U)*z[:,0:1]+U*z[:,3:4])+V*((1-U)*z[:,12:13]+U*z[:,15:16])
    def proxy(estimate):
        # Display stress proxy with zero other terms, neutral gain and 1.7x
        # Lipschitz factor of the brightness mapping restricted to [0,1]^3.
        absolute=np.max(np.abs(estimate-z),axis=-1)
        codes=absolute*(0.35*1.7*12.92*255)
        return dict(p99=float(np.quantile(codes,.99)),peak=float(codes.max()),
                    over_one=int((codes>1).sum()),blocks_over_one=int((codes.max(axis=1)>1).sum()))
    out['four_corner_proxy']=proxy(four)
    for key,X in [('plane',model),('with_material',np.concatenate((model,n,data[:,:,11:12]),axis=2))]:
        fit=X@(np.linalg.pinv(X,rcond=1e-12)@z)
        err=np.abs(fit-z)
        delta=np.spacing(z.astype('<f4')).astype(float)
        ratio=np.linalg.norm(err,axis=(1,2))/np.linalg.norm(delta,axis=(1,2))
        half=z.astype('<f2')
        low=(half.astype(float)+np.nextafter(half,np.float16(-np.inf)).astype(float))/2
        high=(half.astype(float)+np.nextafter(half,np.float16(np.inf)).astype(float))/2
        # Diagnostic only. S is NOT stored as half in the actual shader.
        margin=np.maximum(z-low,high-z)
        impossible=np.linalg.norm(err,axis=(1,2))>np.linalg.norm(margin,axis=(1,2))
        out[key]=dict(display_proxy=proxy(fit),half_proxy_impossible=int(impossible.sum()),min_residual_over_ulp_norm=float(ratio.min()),linear_rgb_rmse=float(np.sqrt((err**2).mean())),
                      relative_L2=float(np.linalg.norm(err)/np.linalg.norm(z)),
                      p99_pixel_max_abs=float(np.quantile(err.max(axis=-1),.99)),
                      peak=float(err.max()),
                      reproduced_blocks_f32=int((fit.astype('<f4').view('<u4')==z.astype('<f4').view('<u4')).all(axis=(1,2)).sum()))
    rows.append(out)
assert len(rows)==5
print(json.dumps(dict(numpy=np.__version__,scenes=rows,inputs=hashes),indent=2))

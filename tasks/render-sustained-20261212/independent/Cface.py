"""C: change winding alone against the USDZ reference, measure the rest separately."""
from pathlib import Path
here=Path(__file__).resolve().parent
code=(here/'Cfilter.py').read_text()
exec(code[:code.index("exec(tail.replace")])
shutil.copyfile(here/'Cface.py',ev/'Cface.py')
sw=sw.replace('e.setCullMode(.none)','e.setCullMode(.none);e.setFrontFacing(.counterClockwise)')
sw=sw[:sw.index('["coverage",')]+ '["coverage","twoSided","flipN","back","norm"]'+sw[sw.index('.enumerated()'):]
sw=sw.replace('UInt32(j)','[UInt32(0),6,9,10,8][j]')
(ev/'draw.swift').write_text(sw)
tail=tail[:tail.index('for k,ref in')]+"""
for k,ref in [('twoSided','linear-ref'),('flipN','normal-ref'),('norm','normal-ref')]:
"""+tail[tail.index('    a=get(k)'):]
tail=tail.replace("    print(k,", """    if k=='twoSided':
        coords=np.argwhere(common)[delta>.05]
        np.savetxt(ev/'large.csv',np.c_[coords[:,::-1],delta[delta>.05]],fmt=['%d','%d','%.8f'],delimiter=',',header='x,y,abs')
        out['rows05']={str(i):int(c) for i,c in enumerate(np.bincount(coords[:,0]//100)) if c}
        out['cols05']={str(i):int(c) for i,c in enumerate(np.bincount(coords[:,1]//100)) if c}
    print(k,""")
exec(tail.replace('Cref.json','Cface.json'))

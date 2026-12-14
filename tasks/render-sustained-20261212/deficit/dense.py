from setup16 import *
base='2638fad0b4534313bf877304b16053be'
def inputs():
    sys.path.insert(0,str(here/'light'))
    import fixed16,sweep16
    yield from fixed16.inputs()
    for k,e,x in sweep16.cases():yield 'sweep',k,e,x
def program():
    sys.path.insert(0,str(old/'light'))
    import sparse15
    def bits(t):return str(sum(1<<j for j,m in enumerate(sparse15.powers[:,t]) if m%2))
    s=sealed('field.metal',base).decode()
    assert '&'+bits(0)+'u' in s
    s=once(s,'&477476u','&'+bits(1)+'u')
    assert bits(1)=='346404'
    extra=s[s.index('kernel void balance15'):s.index('constant ushort active16')].replace('balance15','balance97').replace('read15','read97')
    extra=extra.replace('65,33','97,49').replace('64,32','96,48').replace('65','97').replace('63u','95u').replace('31u','47u')
    horiz=s[s.index('kernel void horiz16'):].replace('65','97').replace(',64,ext.x',',96,ext.x').replace(',32,ext.y',',48,ext.y')
    return s+'\n'+extra+horiz.replace('horiz16','horiz97').replace('vert16','vert97')
if __name__=='__main__':
    ev,work=folders(['dense.py'])
    for f in ('coeff','quarter','columns','bounds'):(ev/(f+'.bin')).write_bytes(sealed(f+'.bin',base))
    (ev/'field.metal').write_text(program())
    s=sealed('main.swift',base).decode()
    s=s[:s.index('let sparse=')]+'''let eyes=try from(output.appendingPathComponent("eyes.bin"))
shape.width=97;shape.height=49
let fine=device.makeTexture(descriptor:shape)!
let result=device.makeBuffer(length:4753*20*4,options:.storageModePrivate)!
let more=try ["balance97","read97","horiz97","vert97"].map{try device.makeComputePipelineState(function:library.makeFunction(name:$0)!)}
'''+s[s.index('let tables='):]
    s=once(s,'length:65*17','length:97*17')
    s=once(s,'let p=k>=9 ? make[k-9]:(k>=5 ? groups[k-5]:pipelines[k])','''let p:MTLComputePipelineState
        if arm != "W" && k != 9 {
            let index = k==3 ? 0:(k==4 ? 1:(k==10 ? 2:3))
            p=more[index]
        }else{p=k>=9 ? make[k-9]:pipelines[k]}''')
    s=once(s,'e.setTexture(texture,index:0)','e.setTexture(arm=="W" ? texture:fine,index:0)')
    s=s[:s.index('        if arm=="W"{')]+'''        draw(9,[tables[arm=="M" ? 1:0],tables[2],tables[3],points,eyes])
        draw(10,[points,temp,eyes],(arm=="W" ? 65:97)*17*5)
        let n=arm=="W" ? 2145:4753
        draw(11,[temp,result,eyes],n)
        draw(3,[result],n)
'''+s[s.index('    cmd.commit();'):]
    s=s.replace('    cmd.commit();','    }\n    cmd.commit();')
    s=once(s,'"basis":basis.length,"compact":compact.length','"fine":fine.allocatedSize')
    (ev/'main.swift').write_text(s)
    sys.path.insert(0,str(here/"light"))
    import fixed16
    eyes=[]
    for i,(group,key,eye,x) in enumerate(inputs()):
        eyes.append([*eye,fixed16.src.points(eye)[1]])
        x.astype('<f4').tofile(work/f'x{i}')
    assert len(eyes)==85
    np.array(eyes,dtype='<f4').tofile(ev/'eyes.bin')
    build(ev,work)
    for mode in ['verify','time']:
        if mode=='time':wait(ev,'dense')
        with (ev/(mode+'.log')).open('w') as log:
            subprocess.run([work/'main',ev,work,'85',mode],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER=str(int(mode=='verify'))))
        if mode=='verify':
            for i in range(85):
                y=np.fromfile(ev/f'F{i}','<f4')
                z=np.fromfile(ev/f'M{i}','<f4')
                assert np.isfinite(y).all() and np.max(abs(z-y))<1e-5,(i,max(abs(z-y)))

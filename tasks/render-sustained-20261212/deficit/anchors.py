from setup16 import *
ev,work=folders(['anchors.py','anchor.metal'])
sys.path.insert(0,str(here/'light'))
import fixed16 as L
tile='bf7a0b777ed44dcabfe431543096b3b3'
for f in ['range','row','value','index','pval','pidx','prow','pspan']:
    (ev/(f+'.bin')).write_bytes(sealed(f+'.bin',tile))
a=L.packed();p,c=L.anchors(a,16,0)
ix=[np.where((a[:,:,j]!=0).any(0))[0] for j in range(20)]
cols=np.concatenate(ix)
bounds=np.cumsum([0]+list(map(len,ix)))
coeff=np.concatenate([c[:,ids,k]for k,ids in enumerate(ix)],axis=1)
quarter=coeff.reshape(17,33,-1)[8:,16:,:].copy()
for k,v,t in [('columns',cols,'<u2'),('bounds',bounds,'<u4'),('coeff',coeff,'<f4'),('quarter',quarter,'<f4')]:
    np.asarray(v,dtype=t).tofile(ev/(k+'.bin'))
assert len(cols)==2637
code=(here/'anchor.metal').read_text()
for key,ids in [('X_BITS',[1,5,6,10,13,14,15]),('Z_BITS',[2,5,8,11,14,16,17,18])]:
    code=code.replace(key,str(sum(1<<j for j in ids))+'u')
(ev/'field.metal').write_text(sealed('field.metal',tile).decode()+'\n'+code)
s=sealed('main.swift',tile).decode()
s=s.replace('let validation=', '''let tables=try ["coeff","quarter","columns","bounds"].map{try from(output.appendingPathComponent($0+".bin"))}
let make=try ["anchor16","horiz16","vert16"].map{try device.makeComputePipelineState(function:library.makeFunction(name:$0)!)}
precondition(make[0].threadExecutionWidth==32)
let points=device.makeBuffer(length:561*80,options:.storageModePrivate)!
let temp=device.makeBuffer(length:65*17*80,options:.storageModePrivate)!
let validation=''')
s=once(s,'let p=k>=5 ? groups[k-5]:pipelines[k]','let p=k>=9 ? make[k-9]:(k>=5 ? groups[k-5]:pipelines[k])')
s=once(s,'if k==8 {','''if k==9 {
            var mirror:UInt32=arm=="M" ? 1:0
            e.setBytes(&mirror,length:4,index:5)
            e.dispatchThreadgroups(MTLSize(width:561,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:128,height:1,depth:1))
        }else if k==8 {''')
s=s[:s.index('        if arm=="W"')]+'''        if arm=="W"{
            draw(5,[compact,eyes])
            draw(6,packed+[result,compact],2145,20)
            draw(7,[compact,result])
        }else{
            draw(9,[tables[arm=="M" ? 1:0],tables[2],tables[3],points,eyes])
            draw(10,[points,temp,eyes],65*17*5)
            draw(11,[temp,result,eyes])
        }
'''+s[s.index('        draw(3,[result])'):]
s=s.replace('["W","P","T"]','["W","F","M"]').replace('WWPWTW','WWFWMW').replace('WTWPWW','WMWFWW').replace('WWTWPW','WWMWFW').replace('WPWTWW','WFW MWW'.replace(' ',''))
s=s.replace('"tile":groups[3].staticThreadgroupMemoryLength','"tile":make[0].staticThreadgroupMemoryLength,"anchors":points.length,"temp":temp.length')
(ev/'main.swift').write_text(s)
eyes=[]
for i,(_,_,eye,x) in enumerate(L.inputs()):
    eyes.append([*eye,L.src.points(eye)[1]])
    x.astype('<f4').tofile(work/f'x{i}')
assert len(eyes)==64
np.array(eyes,dtype='<f4').tofile(ev/'eyes.bin')
build(ev,work)
for mode in ['verify','time']:
    if mode=='time':wait(ev,'anchor')
    with (ev/(mode+'.log')).open('w') as log:
        subprocess.run([work/'main',ev,work,'64',mode],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER=str(int(mode=='verify'))))
    if mode=='verify':
        for i in range(64):
            y=np.fromfile(ev/f'W{i}','<f4')
            for arm in ['F','M']:
                z=np.fromfile(ev/f'{arm}{i}','<f4')
                assert np.isfinite(z).all() and np.max(abs(z-y))<.001,(i,arm,max(abs(z-y)))

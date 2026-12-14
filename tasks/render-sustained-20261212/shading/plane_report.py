"""Paired native SCNRenderer analysis, positions and treatment order checked."""
from native_report import here,source,read,np,json,sys
p=source(sys.argv[1])
x=read(p/'table14.json')
ref=read(here/'table14.json')
base=source(ref['job'])
assert x['stream']==read(base/'table14.json')['stream']
assert len(x['rows'])==144
assert all(r['thermal']<2 and min(r['gpu'])>0 and len(r['cpu'])==len(r['gpu'])==12 for r in x['rows'])
out=dict(job=p.parent.name,device=x['device'],stream=x['stream'],arms={},loads=read(p/'cpu.json')[-3:],
         sameW=[i for i in range(24) if ref['hashes']['W'+str(i)]==x['hashes']['W'+str(i)]],
         restore={k:x['hashes'][k+'0']==x['hashes'][k+'restore'] for k in 'WSR'})
assert all(c<750 and n==0 for c,n in out['loads'])
print('W states',len(out['sameW']),'restore',out['restore'])
for tag in 'SR':
    images=read(p/('visual-'+tag+'.json'))
    assert len(images)==24
    item=dict(frames=images)
    print(tag,sum(r['changed'] for r in images),{k:max((r[k] or 0)for r in images)for k in ('alpha','peak','changed','over01','temp')})
    for h,label in enumerate(['five','three']):
        gains=[];noise=[];gpu={k:[]for k in ('W',tag)};cpu={k:[]for k in gpu}
        for i in range(12):
            rows=[r for r in x['rows']if r['round']==i and r['segment']==h]
            ids=''.join(r['tag'] for r in rows)
            assert ids==['WWSWRW','WRWSWW','WWRWSW','WSWRWW'][i%4]
            j=ids.index(tag)
            a=[np.mean(r['gpu'])for r in rows]
            gains.append(1-2*a[j]/(a[j-1]+a[j+1]))
            noise.append(abs(1-(a[1]/a[0] if i%2==0 else a[5]/a[4])))
            for r in rows:
                if r['tag'] in gpu:
                    gpu[r['tag']].extend(r['gpu'])
                    cpu[r['tag']].extend(r['cpu'])
        summary=lambda d:{k:np.percentile(v,[50,95]).tolist()for k,v in d.items()}
        item[label]=dict(gain=np.median(gains),order=[np.median(gains[i::2])for i in range(2)],
                         wins=sum(int(g>0) for g in gains),noise=np.median(noise),threshold=max(.05,2*np.median(noise)),
                         gpu=summary(gpu),encode=summary(cpu),pairs=gains,ww=noise)
        print(label,[(k,str(item[label][k]))for k in ('gain','order','wins','threshold','gpu')])
    out['arms'][tag]=item
(here/'plane14.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')

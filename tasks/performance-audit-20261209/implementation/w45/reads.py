"""Match paired 3D and UI reads in the compositor. No display swap is inferred."""
from pathlib import Path
from xml.etree import ElementTree as et
import sys,hashlib,json,re,collections
h=Path(__file__).resolve().parent
dev=Path(sys.argv[1])
r6=lambda t:round(t,6)
for mode in ['control','isolated']:
    out=h/mode
    stage=dev/mode
    load=lambda k:json.loads((out/(k+'.json')).read_bytes())
    b=load('blocked');a=load('alignment');o=load('order')
    assert a['pid']==b['pid'] and a['motionSha']==o['sha']
    base=sum(a['origin'])/2
    def parse(name):
        src=stage/(name+'.xml')
        with src.open('rb')as f:assert hashlib.file_digest(f,'sha256').hexdigest()=={**b['sha'],**a['sha']}[name]
        tree=et.parse(src)
        ref={x.get('id'):x for x in tree.iter() if x.get('id')}
        labels=[c.text for c in tree.findall('./node/schema/col/mnemonic')]
        at=lambda v:ref[v.get('ref')] if v.get('ref')else v
        for node in tree.iter('row'):
            yield dict(zip(labels,map(at,node)))
    def fmt(r,k):return r[k].get('fmt',r[k].text or '')
    def n(r,k):return int(r[k].text)
    def ts(r,k):return r6(n(r,k)/1e6-base)
    def cmd(r):return fmt(r,'cmdbuffer-id')
    app=a['pid']
    ui={r['cmd']:i+1 for i,r in enumerate(b['roots'])}
    draw={}
    for r in parse('metal-application-intervals'):
        if not fmt(r,'process').endswith('('+str(app)+')'):continue
        m=re.match(r'Wake39-(\d+) \(Frame \d+, Presents Surface (\d+)\)',fmt(r,'event-label'))
        if m and 0<=ts(r,'start')<200:
            assert cmd(r) not in draw
            draw[cmd(r)]=tuple(map(int,m.groups()))
    ios=[]
    for r in parse('metal-io-surface-access'):
        if not -20<ts(r,'timestamp')<260:continue
        dims=n(r,'width'),n(r,'height')
        if dims not in [(2360,1640),(2368,1664)]:continue
        ios.append(dict(t=ts(r,'timestamp'),cmd=cmd(r),gpu=n(r,'gpu-submission-id'),segment=n(r,'segment-id'),
            pid=n(r,'pid'),name=fmt(r,'process'),surface=n(r,'surface-id'),layer='3D'if dims[0]==2360 else 'UI',access=n(r,'access-type')))
    ios.sort(key=lambda row:row['t'])
    writes=[r for r in ios if r['access']==1]
    assert all(r['pid']==app for r in writes)
    roots=b['roots']
    reads=collections.defaultdict(list)
    for x in ios:
        if x['access']==0 and x['name'].startswith('backboardd ('):
            reads[(x['pid'],x['cmd'],x['gpu'],x['segment'])].append(x)
    first=[]
    for f in o['frames'][:4]:
        key,surf=next((k,s)for k,(seq,s) in draw.items()if seq==f['seq'])
        assert sum(seq==f['seq']for seq,s in draw.values())==1
        w,=[r for r in writes if r['cmd']==key and r['layer']=='3D']
        assert w['surface']==surf
        later=[r for r in writes if r['surface']==surf and r['t']>w['t']]
        assert later
        limit=later[0]['t']
        pairs=[]
        for group,seen in reads.items():
            match=[r for r in seen if r['surface']==surf and w['t']<r['t']<limit and r['layer']=='3D']
            if not match:continue
            r,=match
            pane,=[q for q in seen if q['layer']=='UI']
            assert pane['t']==r['t']
            prev=max((x for x in writes if x['surface']==pane['surface'] and x['t']<r['t']),key=lambda x:x['t'])
            assert prev['layer']=='UI' and prev['cmd'] in ui
            root=roots[ui[prev['cmd']]-1]
            assert root['write']['surface']==prev['surface'] and root['write']['t']==prev['t']
            pairs.append(dict(t=r['t'],pairKey=group,root=ui[prev['cmd']],uiWrite=prev['t'],uiSurface=pane['surface']))
        first.append(dict(seq=f['seq'],issue=f['issue'],eye=f['eye'],on=f['on'],draw=key,write=w['t'],surface=surf,
            nextWrite=limit,reads=pairs,firstRead=pairs[0]['t']if pairs else None))
    result=dict(arm=mode,pid=app,sha=a['motionSha'],appSha=a['sha']['metal-application-intervals'],
        accessSha=b['sha']['metal-io-surface-access'],frames=first)
    (out/'reads.json').write_text(json.dumps(result,indent=1)+'\n')
    for f in first:print(mode,f['seq'],f['issue'],f['write'],[(r['t'],r['root'])for r in f['reads']],f['on'])

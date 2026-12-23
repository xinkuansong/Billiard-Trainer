"""Local handbook publication. One immutable edition per validated input."""
import os, json, tempfile, fcntl, csv, io
from pathlib import Path
from contextlib import contextmanager

def encode(x):
    return (json.dumps(x,ensure_ascii=False,sort_keys=True,separators=(',',':'))+'\n').encode()

def table_bytes(cards,stale,stages=None):
    buf=io.StringIO()
    w=csv.writer(buf,delimiter='\t',lineterminator='\n')
    w.writerow(['id','volume','state','title','aliases','sources','stage'])
    for c in cards:
        w.writerow([c['id'],c['volume'],'过期' if c['id'] in stale else c['state'],c['title'],
                    ' | '.join(c['aliases']),' | '.join(c['sources']),(stages or {}).get(c['id'],'')])
    return buf.getvalue().encode()

def outstanding(x,stale):
    a=x.get('assessment',{})
    if x['id'] in stale:
        return ('过期',x['owner'],'原件或核实结论发生变化，重新检查引用和复核回执')
    if x['state']=='冲突':
        return ('冲突',x['owner'],x['summary'])
    if x['state']!='已核':
        return (x['state'],a.get('owner',x['owner']),a.get('gap',x['summary']))

def worklist(cards,stale,stages=None):
    buf=io.StringIO()
    w=csv.writer(buf,delimiter='\t',lineterminator='\n')
    w.writerow(['id','volume','state','owner','gap','title','stage'])
    for c in cards:
        entry=outstanding(c,stale)
        if entry:
            w.writerow([("'"+s if s.lstrip().startswith(('=','@','+','-')) else s)
                        for s in [c['id'],c['volume'],*entry,c['title'],(stages or {}).get(c['id'],'')]])
    return buf.getvalue().encode()

def write_once(k,folder,files):
    manifest={n:k.sha(data) for n,data in files.items()}
    key=k.digest(manifest)[:20]
    dest=folder/key
    k.require(folder.resolve()==folder and dest.resolve()==dest,'unsafe output')
    folder.mkdir(parents=True,exist_ok=True)
    if not dest.exists():
        with tempfile.TemporaryDirectory(dir=folder,prefix='.prepare-') as temp:
            for i,(name,data) in enumerate(files.items()):
                f=Path(temp)/name
                f.write_bytes(data)
                k.require(k.sha(f.read_bytes())==manifest[name],'incomplete output')
                if i==1 and os.environ.get('HANDBOOK_ABORT_BEFORE_PUBLISH')=='yes':
                    raise OSError('interruption requested')
            (Path(temp)/'manifest.json').write_bytes(encode(manifest))
            os.rename(temp,dest)
    for name,h in manifest.items():
        k.require(k.sha(k.read_bytes(dest/name))==h,'bad generation')
    k.require(k.read_bytes(dest/'manifest.json')==encode(manifest),'bad manifest')
    return key

@contextmanager
def writer(k):
    k.require(not (k.TASK/'PAUSED').exists(),'paused')
    # Use a stable file even if an editor replaces SOURCES.tsv atomically.
    with os.fdopen(os.open(k.TASK/'.publish.lock',os.O_RDONLY|os.O_CREAT|os.O_NOFOLLOW,0o600),'rb') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        k.require(not (k.TASK/'PAUSED').exists(),'paused')
        yield
def visible(d):
    return {k:v for k,v in d.items() if k not in ('date','meta','generation','freshness')}
def artifacts(k,d,site):
    import followup
    stages=followup.current(d,set(d['stale']))
    files={'handbook.json':encode(d),'catalog.tsv':table_bytes(d['items'],d['stale'],stages),
           'pending.tsv':worklist(d['items'],d['stale'],stages)}
    if site:
        import sitegen
        files['index.html']=sitegen.render(d).encode()
    return files
def publish(k,old,d,site):
    k.require(not (k.TASK/'PAUSED').exists(),'paused')
    files=artifacts(k,d,site)
    unchanged=old and visible(old)==visible(d)
    if unchanged:
        f=k.DOC/'editions'/old['generation']
        other=artifacts(k,{a:b for a,b in old.items() if a!='generation'},site)
        if all((f/n).exists() and k.read_bytes(f/n)==raw for n,raw in other.items()):
            return old['generation'],'unchanged'
    key=write_once(k,k.DOC/'editions',files)
    k.load_edition(key)
    k.require(not (k.TASK/'PAUSED').exists(),'paused')
    k.atomic(k.INDEX,encode(dict(generation=key,previous=old and old.get('generation'))).decode())
    return key,'updated'

def process(k,args):
    import maintenance
    return maintenance.run(k,args)

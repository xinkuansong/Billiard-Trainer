"""Make a minimal local read-only research packet from one edition."""
import argparse, sys, json, re
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import kb,reader
from lifecycle import encode
def make(destination,ids):
    kb.setup(kb.ROOT)
    d=kb.current()
    if not d:raise ValueError('missing edition')
    pending,missing=kb.health(d)
    docs=[];evidence={}
    for item in d['items']:
        if ids and item['id'] not in ids:continue
        x={k:v for k,v in item.items() if k!='card'}
        x['curated']='card' in item
        if x['id'] in pending:
            x['state']='过期'
            x.pop('assessment',None)
        docs.append(x)
        for s in item['sources']+x.get('assessment',{}).get('evidence',[]):
            if s in evidence:continue
            path,a,b=kb.locate(s)
            if not path.is_file() or path.suffix not in ('.swift','.md','.yml','.py','.json','.tsv','.csv','.sh','.txt') or b-a>100:continue
            if not a:
                if path.suffix!='.json' or path.stat().st_size>131072:continue
                a,b=1,20
                if kb.stamp(s)!=d['hashes'][s]:continue
            raw=path.read_bytes().splitlines(keepends=True)[a-1:b]
            if '#L' in s and kb.sha(b''.join(raw))!=d['hashes'][s]:continue
            lines=[]
            for n,line in enumerate(raw,a):
                txt=line.decode(errors='replace').strip()
                if 'ASC-' in s and '版本资料已保存' in txt:txt=txt.split('已保存')[0]+'已保存（仅标题）'
                if kb.SENSITIVE.search(txt) or re.search(r'(?i)token\s*[=:]|\.p12|https?://[^\s]+[?]|[\w.-]+@[\w.-]+\.\w+|[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}|1[3-9]\d{9}',txt):
                    txt='[受控内容未随包提供]'
                lines.append(str(n)+' '+txt[:700])
            evidence[s]='\n'.join(lines)
    if ids and ids!={x['id'] for x in docs}:raise ValueError('unresolved scope')
    packet={k:d[k] for k in ['generation','scope','date','missing']}
    packet['missing']=missing
    import receipts
    # Hand over the scope of the local custody register, never its artifacts.
    packet['receipts']=dict(source='receipts.py list',checked_at=kb.now(),
                  identity=['version / 版本','build / 构建号','receipt / 独立收件号'],
                  archive_layout='releases/<version>/<build>/<receipt>/',
                  fields=['channel','commit','inputs_sha256','handbook_sha256','artifacts','checks','references'],
                  count=len(receipts.inventory(kb.ROOT/'releases')))
    packet['items']=docs
    files={'catalog.json':encode(packet),'evidence.json':encode(evidence),'reader.py':Path(reader.__file__).read_bytes()}
    for f in files.values():
        if b'FAKE_PRIVATE_' in f:raise ValueError('restricted input')
    destination.mkdir(parents=True,exist_ok=False)
    for name,raw in files.items():(destination/name).write_bytes(raw)
    (destination/'manifest.json').write_bytes(encode({n:kb.sha(b) for n,b in files.items()}))
    reader.read_packet(destination)
    print(d['generation'],len(docs),'cards',len(evidence),'extracts')
if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('destination',type=Path)
    parser.add_argument('ids',nargs='*')
    args=parser.parse_args()
    make(args.destination,set(args.ids))

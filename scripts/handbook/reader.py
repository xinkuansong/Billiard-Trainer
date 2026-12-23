"""Offline, isolated snapshot reader. No network, original workspace or write access needed."""
import sys, json, re, unicodedata, hashlib, argparse
from pathlib import Path

def norm(text):
    return re.sub(r'\s+',' ',unicodedata.normalize('NFKC',text).casefold()).strip()
def tokens(text):
    out=set()
    for word in re.findall(r'[a-z0-9_.-]+|[\u3400-\u9fff]+',text):
        if len(word)>1:
            if word[0].isascii():out.add(word)
            else:out.update(word[i:i+2] for i in range(len(word)-1))
    return out
def rank(items,query):
    q=norm(query)
    parts=tokens(q)
    results=[]
    if not q:return []
    for i in items:
        title=norm(i['title'])
        names=[norm(s) for s in [i['id'],*i['aliases'],title]]
        lead=' '.join(names)
        a=i.get('assessment',{})
        paths=norm(' '.join(i['sources']+a.get('evidence',[])))
        short=norm(i['summary'])
        body=norm(' '.join([i['body']]+[a.get(k,'') for k in ('scope','finding','gap','owner')]))
        facts=norm(' '.join(' '.join((c['value'],c['conditions'],*c.get('exceptions',[])))
                            for c in i.get('claims',[])))
        score=0
        if q==names[0]:score+=2000
        if q in names:score+=900
        if q in lead:score+=260
        if q in paths:score+=230
        if q in short:score+=120
        if q in body:score+=60
        if q in facts:score+=90
        score+=max([min(len(s),12)*6 for s in names if 2<=len(s) and s in q]+[0])
        for t in parts:
            score+=22*(t in lead)+10*(t in short)+4*(t in body)+3*(t in paths)+17*(t in facts)
        if score:
            results.append((score+int(i.get('card') is not None or i.get('curated',False))*14,i))
    return [x for _,x in sorted(results,key=lambda p:(-p[0],p[1]['id']))]

def read_packet(root):
    manifest=json.loads((root/'manifest.json').read_text())
    for name in ['catalog.json','evidence.json','reader.py']:
        path=root/name
        if path.is_symlink() or hashlib.sha256(path.read_bytes()).hexdigest()!=manifest[name]:
            raise SystemExit('资料校验失败')
    return json.loads((root/'catalog.json').read_text()),json.loads((root/'evidence.json').read_text())
if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('command',choices=['list','find','show','source','impact'])
    parser.add_argument('query',nargs='?',default='')
    args=parser.parse_args()
    book,evidence=read_packet(Path(__file__).resolve().parent)
    items=book['items']; key=args.query
    print(book['scope'],book['generation'],book['date'],book['missing'])
    if args.command=='source':
        print(evidence.get(key,'未附原件片段'))
    elif args.command=='show':
        print(json.dumps(next((x for x in items if x['id']==key),None),ensure_ascii=False,indent=2))
    elif args.command=='impact':
        ids={key}; todo=[key]
        for node in todo:
            for i in items:
                if node in i['related'] and i['id'] not in ids:
                    ids.add(i['id']);todo.append(i['id'])
        print('关联线索，含延伸阅读。请复核原件。',todo)
    else:
        results=rank(items,key)[:3] if args.command=='find' else [i for i in items if not key or i['volume']==key]
        for i in results:print(i['id'],i['state'],i['title'],i['summary'][:190])

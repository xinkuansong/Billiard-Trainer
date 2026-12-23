"""Shared schema for locally derived handbook records. No product writes."""
import csv, hashlib, json, re, sys
from collections import defaultdict
from pathlib import Path

KINDS = {'depends_on','uses_asset','governed_by','verified_by','contains','see_also',
         'supersedes','first_released_in','unclassified'}
PROPAGATE = {'depends_on','uses_asset','governed_by','verified_by','unclassified'}
PROTECTED = re.compile(r'(^|/)(?:\.env|secrets?|private|certificates|credentials|\.git)(/|\.|$)|'
                       r'^tasks/product-handbook/|^docs/handbook/(?!cards/|changes/)|'
                       r'^scripts/handbook/|^docs/handbook/(?:cards|changes)/[^/]+/(?:ACCEPTANCE|QUESTIONS)', re.I)
ID = re.compile(r'[A-Za-z0-9][a-zA-Z0-9_.-]*')
def need(v, message):
    if not v:raise ValueError(message)
def digest(v):
    return hashlib.sha256(json.dumps(v,sort_keys=True,ensure_ascii=False,separators=(',',':')).encode()).hexdigest()
def ref_path(ref):
    return ref.split('#')[0]
def hash_lines(lines, i, count):
    return hashlib.sha256(b''.join(lines[i:i+count])).hexdigest()
def relocate(path, start, end, expected):
    if not path.is_file():return 'missing',None
    lines=path.read_bytes().splitlines(keepends=True)
    size=end-start+1
    if start>=1 and end<=len(lines) and hash_lines(lines,start-1,size)==expected:
        return 'stable',start
    hits=[i+1 for i in range(len(lines)-size+1) if hash_lines(lines,i,size)==expected]
    if len(hits)==1:return 'moved',hits[0]
    return ('ambiguous' if hits else 'changed'),None

def anchors(table, locate):
    groups=defaultdict(list); details={}
    with table.open() as f:
        for row in csv.DictReader(f,delimiter='\t'):
            name=row['path'].replace('../23.website/company-site/','website/')
            span=list(map(int,row['lines'].split('-')))
            start,end=span[0],span[-1]
            file=locate(name)[0]
            mode,at=relocate(file,start,end,row['line_sha256'])
            n=at or start
            ref=name+'#L'+str(n)+(('-L'+str(n+end-start)) if start!=end else '')
            groups[row['anchor']].append(ref)
            details[ref]=dict(mode=mode,expected=row['line_sha256'],prior=row['lines'],locator=row['locator'])
    return groups,details

def normalize(i, groups):
    x=dict(i)
    def expand(refs):
        out=[]
        for s in refs:
            if s.startswith('@'):
                need(s[1:] in groups,'unknown source group')
                out.extend(groups[s[1:]])
            else:out.append(s)
        return list(dict.fromkeys(out))
    x['sources']=expand(x['sources'])
    x.setdefault('scope','WORK')
    x.setdefault('visibility','internal')
    x.setdefault('schema',1)
    x.setdefault('owner',x['volume'])
    x.setdefault('kind','topic')
    x.setdefault('related',[])
    x.setdefault('relations',[])
    x.setdefault('aliases',[])
    for r in x['relations']:
        if r['to'] not in x['related']:x['related'].append(r['to'])
    for target in x['related']:
        if not any(r['to']==target for r in x['relations']):
            kind='see_also' if x['id']=='daily' and target=='fps' else 'unclassified'
            if target=='view.ProOffer' and x['id'].startswith('view.'):kind='depends_on'
            x['relations'].append(dict(type=kind,to=target,evidence=x['sources'][0]))
    if 'claims' not in x:
        # Old material is a navigation aid. A source group is not proof of a rule.
        x['claims']=[dict(key='overview',value=x['summary'],sources=x['sources'][:1],
                          conditions='按原件核对适用范围',kind='索引',exceptions=[])]
        if x['state']=='已核':x['state']='待核'
    for c in x['claims']:
        c['sources']=expand(c['sources'])
        c.setdefault('exceptions',[])
        c.setdefault('kind','实现')
        c.setdefault('conditions','WORK')
        x['sources']=list(dict.fromkeys(x['sources']+c['sources']))
    return x

def check(items, locate):
    ids={x['id'] for x in items}
    need(len(ids)==len(items),'duplicate id')
    replacements=defaultdict(set)
    for x in items:
        need(x.get('scope')=='WORK' and x['visibility']=='internal' and x['schema'] in (1,2),'scope/visibility/schema')
        need(x['sources'] and x['claims'],'empty evidence')
        for ref in x['sources']:
            need(not PROTECTED.search(ref_path(ref)),'excluded source')
            locate(ref)
        keys=set()
        for c in x['claims']:
            need(ID.fullmatch(c['key']) and c['key'] not in keys,'claim id')
            keys.add(c['key'])
            need(c['sources'] and c['value'] and c['conditions'] and isinstance(c['exceptions'],list),'unbound claim')
            need(c['kind'] in {'实现','原件','决定','实测','推断','索引','待核','冲突'},'claim kind')
            need(set(c['sources'])<=set(x['sources']),'unbound reference')
        for r in x['relations']:
            need(r['to'] in ids and r['to']!=x['id'],'dangling relation')
            need(r['type'] in KINDS and r.get('evidence') in x['sources'],'relation type / evidence')
            if r['type']=='supersedes':replacements[x['id']].add(r['to'])
    from graphlib import TopologicalSorter
    list(TopologicalSorter(replacements).static_order())

def approved(claim,review):
    return (review.get('decision')=='accept' and review.get('reviewer') and
            review.get('input')==claim['input'] and review.get('scope')=='WORK' and
            review.get('claim')==claim['id'] and set(review.get('sources',[]))==set(claim['sources']))

if __name__=='__main__':
    sys.path.insert(0,str(Path(__file__).resolve().parent))
    import kb
    try:
        source=json.loads(sys.stdin.read())
        result=[normalize(i,{}) for i in source]
        check(result,kb.locate)
        print(json.dumps([dict(id=i['id'],claims=len(i['claims'])) for i in result]))
    except (ValueError,KeyError,TypeError,IndexError) as e:raise SystemExit('rejected: '+type(e).__name__)

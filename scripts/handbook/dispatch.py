"""Read-only preview by default. v1 stays immutable. Single writer for v2."""
from pathlib import Path
from graphlib import TopologicalSorter
from datetime import datetime
import argparse, csv, io, hashlib, re, json, tempfile, os, fcntl
ROOT=Path(__file__).resolve().parents[2]/'tasks/product-handbook'
def sha(s):return hashlib.sha256(s).hexdigest()
def need(ok,msg):
    if not ok:raise ValueError(msg)
def rows(f):
    return list(csv.DictReader(io.StringIO(f.read_text()),delimiter='\t'))
def plan(p):
    data=(p/'PLAN-v2.md').read_bytes()
    tasks=[l.split('|')[1:4] for l in data.decode().splitlines() if re.match(r'^\| [A-Z]\d\d \|',l)]
    deps={k.strip():([] if a.strip()=='-' else a.strip().split(',')) for k,a,_ in tasks}
    legacy=rows(p/'QUEUE.tsv')
    need(len(legacy)==len(tasks)==len(deps)==36 and list(deps)==[r['id'] for r in legacy],'plan identity')
    need(set(TopologicalSorter(deps).static_order())==set(deps),'unknown dependency')
    return legacy, deps,sha(data)
def now():return datetime.now().astimezone().isoformat(timespec='seconds')
def render(rs):
    buf=io.StringIO()
    w=csv.DictWriter(buf,fieldnames=list(rs[0]),delimiter='\t',lineterminator='\n')
    w.writeheader();w.writerows(rs);return buf.getvalue().encode()
def change(p,op,k,actor,objects,output,gen,expect,reason):
    old,deps,version=plan(p)
    q=p/'QUEUE-v2.tsv'
    base=q.read_bytes() if q.exists() else b''
    before=sha(base)
    rs=rows(q) if base else []
    if not rs:
        for a in old:
            name=a['id']; accepted=a['status']=='已接收'
            folder='runs/'+name+'/1'
            filed=(p/folder/'RESULT.md').is_file()
            drafts=sorted(x.name for x in (p/folder).glob('*') if x.is_file())
            need(not accepted or filed,'missing result')
            rs.append(dict(id=name,plan=version,depends=','.join(deps[name]),status='承接待核' if accepted else '待排',
                        generation='2',owner='',objects='',output='',evidence='',updated=now(),
                        legacy=a['status']+'@1 '+','.join(drafts),note='保留第一代，旧认领不自动复用'))
    need([r['id'] for r in rs]==list(deps) and all(r['plan']==version for r in rs),'plan drift')
    by={r['id']:r for r in rs}
    if op=='status':
        need(base,'migration required')
        grouped={}
        for row in rs:
            grouped.setdefault(row['status'],[]).append(row['id'])
        ready=[name for name in deps if by[name]['status'] in ('待排','退回')
               and all(by[n]['status']=='已接收' for n in deps[name]) and name not in ('F02','F03')]
        print(json.dumps(dict(plan=version,paused=(p/'PAUSED').exists(),states=grouped,
                              ready=[] if (p/'PAUSED').exists() else ready,
                              external=[n for n in ('F02','F03') if by[n]['status']!='已接收'],
                              time=max(r['updated'] for r in rs)),ensure_ascii=False,indent=2))
        return
    if op=='preview':
        print(json.dumps(dict(previous=before,plan=version,rows=len(rs),legacy={r['id']:r['legacy'] for r in rs if r['legacy'].strip()!='待排@1'},paused=(p/'PAUSED').exists()),ensure_ascii=False))
        return
    need(not (p/'PAUSED').exists(),'paused')
    if op=='resume' and base:
        print('already migrated',before);return
    need(expect==before,'queue changed; preview first')
    if op!='resume':
        need(base and k in by,'missing batch')
        r=by[k]
        need(str(gen)==r['generation'],'late generation')
        if op=='claim':
            need(r['status'] in ('待排','承接待核','退回'),'already assigned')
            need(all(by[d]['status']=='已接收' for d in deps[k]),'dependency')
            dest=Path(output or 'runs/'+k+'/'+r['generation'])
            need(not dest.is_absolute() and '..' not in dest.parts and dest.parts[:1]==('runs',) and len(dest.parts)>=3 and dest.parts[2]!='1','invalid output')
            obj=set((objects or k).split(','))
            for other in rs:
                if not other['output']:continue
                prev=Path(other['output'])
                need(prev!=dest and prev not in dest.parents and dest not in prev.parents,'output overlap')
                if other['status']=='进行中':
                    need(not obj.intersection(other['objects'].split(',')),'object overlap')
            r.update(status='进行中',objects=','.join(sorted(obj)),owner=actor,output=str(dest))
        elif op=='accept':
            need(r['status']=='进行中','not assigned')
            result=Path(r['output'])/'RESULT.md'
            need((p/result).is_file() and (p/result).stat().st_size>0,'missing evidence')
            r.update(status='已接收',evidence=str(result))
        elif op=='return':
            need(r['status']=='进行中' and reason,'record reason')
            r.update(status='退回',generation=str(int(gen)+1),output='',owner='',objects='')
        r.update(updated=now(),note=reason or actor)
    raw=render(rs)
    with tempfile.NamedTemporaryFile(dir=p,delete=False) as f:
        f.write(raw);f.flush();os.fsync(f.fileno())
    os.replace(f.name,q)
    print(op,k,sha(raw))
def run():
    ap=argparse.ArgumentParser()
    ap.add_argument('op',choices=['preview','status','resume','claim','accept','return'])
    ap.add_argument('batch',nargs='?',default='')
    ap.add_argument('--root',type=Path,default=ROOT)
    for opt in ('actor','objects','output','gen','expect','reason'):ap.add_argument('--'+opt,default='')
    a=ap.parse_args()
    with (a.root/'QUEUE.tsv').open() as guard:
        fcntl.flock(guard,fcntl.LOCK_SH if a.op in ('preview','status') else fcntl.LOCK_EX)
        change(a.root,a.op,a.batch,a.actor,a.objects,a.output,a.gen,a.expect,a.reason)
if __name__=='__main__':
    try:run()
    except ValueError as exc:raise SystemExit(str(exc))

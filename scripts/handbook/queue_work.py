"""Single-writer dispatch log for handbook packets. No product writes."""
from pathlib import Path
from datetime import datetime
import hashlib, subprocess, csv, re, json, argparse, tempfile
ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'tasks/product-handbook'
FIELDS='id parent scope depends owner status generation input output handoff reviewer next time'.split()
def claim(rows, ident, scope, output):
    for r in rows:
        if r['id']==ident or r['scope']==scope or r['output']==output:
            raise ValueError('duplicate '+ident)
def start():
    d=BASE/'runs/B01/1'
    d.mkdir(parents=True,exist_ok=False)
    def git(*args):
        return subprocess.check_output(['git','--no-optional-locks',*args],cwd=ROOT)
    targets='CuePhys CuePhys.xcodeproj project.yml Config backend CuePhysTests CuePhysUITests CuePhysLiveActivity Packages'.split()
    status=git('status','--porcelain=v1','-uall','-z','--',*targets).split(b'\0')
    lines=['state\tpath\tsha256']
    for b in status:
        if not b: continue
        s=b.decode()
        p=ROOT/s[3:]
        if not re.match('^[ MARDC?U]{2} ',s): raise ValueError('check rename')
        if re.search('secret|token|credential|profiledata|\\.env|\\.pem|\\.key',s,re.I):
            lines.append('restricted\t'+hashlib.sha256(b).hexdigest()+'\twithheld')
            continue
        sig=hashlib.sha256(p.read_bytes()).hexdigest() if p.is_file() and not p.is_symlink() else 'absent'
        lines.append(s[:2]+'\t'+s[3:]+'\t'+sig)
    (d/'INPUT.tsv').write_text('\n'.join(lines)+'\n')
    now=datetime.now().astimezone().isoformat(timespec='seconds')
    head=git('rev-parse','HEAD').decode().strip()
    (d/'RESULT.md').write_text(f'# B01 · 工作区范围\n\n{now} · {head} · WORK\n\n'+'、'.join(targets)+f' 的在途差异 {len(lines)-1} 项，按原工作区保留。详见 [INPUT](INPUT.tsv)。含未跟踪文件，不代表提交可重建。责任人按发布 R01、R09 及各在途专项认领，实际未入库归属和取舍仍由发布方确认。资料见 [总控](../../../../launch-20261110/2027-01-01/README.md)。\n')
    (d/'CHANGES.tsv').write_text('event\tobject\tbefore\tafter\nstart\thandbook\tplan\tWORK\n')
    rows=[]
    for batch in re.findall(r'^\| ([A-Z]\d\d)\b',(BASE/'PLAN-v1.md').read_text(),re.M):
        owner={'I02':'content','F01':'custody','I01':'routes','I04':'assets','I05':'data','I06':'data','I07':'data','I03':'physics','I08':'physics'}.get(batch,'orchestrator')
        claim(rows,batch,batch,'runs/'+batch)
        rows.append(dict(zip(FIELDS,[batch,'v1',batch,'PLAN-v1.md#'+batch,owner,'已接收' if batch=='B01' else '已认领' if batch[0]=='I' or batch in ('F01','B02') else '待排','1','runs/B01/1/INPUT.tsv','runs/'+batch,'runs/'+batch+'/1/RESULT.md','总控','按前置逐项核对',now])))
    for key in ('scope','output','id'):
        try:claim(rows,'B01' if key=='id' else 'a','B01' if key=='scope' else 'b','runs/B01' if key=='output' else 'c')
        except ValueError: pass
        else:raise AssertionError(key)
    with (BASE/'QUEUE.tsv').open('x') as f:
        writer=csv.DictWriter(f,fieldnames=FIELDS,delimiter='\t',lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    print(now,head,len(rows),len(lines)-1,'3 duplicate checks rejected')
if __name__=='__main__':start()

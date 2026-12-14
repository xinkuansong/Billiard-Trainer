"""Read already-exported W41 tables. Keep strict W39 join failures separate from compositor correlation."""
from pathlib import Path
import sys, textwrap, json
from history import digest
home=Path(__file__).resolve().parent
out=home/'native'
stage=Path(sys.argv[1])
# Reuse W40's identical-POI stream selection. Load the W39 join without running the exporter or writing system.json.
reader=home.parent/'w40/read.py'
adapter=reader.read_text().split("if '--join-only'")[0]
adapter=adapter.replace('h=Path(__file__).resolve().parent','h=target').replace("prev=h.parent/'w39'","prev=reference")
adapter=adapter.replace("exec(compile(code,str(source),'exec'),dict(__file__=str(source),output_dir=h))","return code")
env=dict(__file__=str(reader),target=out,reference=home.parent/'w39')
exec(adapter,env)
code=env['run']('system.py')
ctx=dict(output_dir=out)
exec(code.split('answer=[]')[0],ctx)
block=textwrap.dedent(code.split('for f in frames[:4]:\n')[1].split('for f in answer:print(f)')[0])
direct=[]
for fr in ctx['frames'][:4]:
    case=dict(ctx,answer=[],f=fr)
    try:
        exec(block,case)
        result,=case['answer']
        direct.append(dict(seq=fr['seq'],status='PASS',data=result))
    except ValueError as e:
        # A missing match here is a failed direct join. Never replace it with a surface inference.
        assert 'd' in case and 'display' not in case
        direct.append(dict(seq=fr['seq'],status='FAIL',reason='no unique matching display block and timestamp',
                           block=ctx['val'](case['d'],'block-id'),at=ctx['time'](case['d'],'in-time'),error=str(e)))
print([(x['seq'],x['status']) for x in direct])
time,end,val,fmt,one,parse,span=[ctx[k]for k in ('time','end','val','fmt','one','parse','span')]
frames,pid,sub,presents,shown,swaps,queue,vsync=[ctx[k]for k in ('frames','pid','sub','presents','shown','swaps','queue','vsync')]
io=[r for r in parse('metal-io-surface-access') if 0<time(r,'timestamp')<360]
comps=[r for r in ctx['metal'] if fmt(r,'channel-name')=='Fragment' and fmt(r,'event-label').startswith('Read Surface: ') and ' -> Write Surface: ' in fmt(r,'event-label')]
pulses=sorted(set(time(v,'timestamp') for v in vsync if fmt(v,'display-name')=='Built-In Display 1' and time(v,'timestamp')>0))
def sources(r):return list(map(int,fmt(r,'event-label').split(' ->')[0].split()[2:]))
def target(r):return int(fmt(r,'event-label').split(' -> Write Surface: ')[1].split()[0])
def cmd(r):return val(r,'cmdbuffer-id')
def sid(r):return val(r,'surface-id')
def stamp(r):return time(r,'timestamp')
def writes(r):return val(r,'access-type')==1
aux=[]
for f in frames[:4]:
    label='Wake39-'+str(f['seq'])
    c=one(r for r in sub if '"'+label+'"' in fmt(r,'event-label'))
    req=one(r for r in presents if cmd(r)==cmd(c))
    w=one(r for r in io if cmd(r)==cmd(c) and writes(r))
    surf=sid(w)
    assert surf==sid(req) and val(w,'pid')==pid and (val(w,'width'),val(w,'height'))==(2360,1640)
    nxt=min(stamp(r)for r in io if sid(r)==surf and writes(r) and stamp(r)>stamp(w))
    item=dict(seq=f['seq'],cmd=hex(cmd(c)),surface=surf,write=stamp(w),nextWrite=nxt,appShown=f['shown'],consumers=[])
    for gpu in comps:
        if surf not in sources(gpu) or not f['gpu'][1]-.01<=time(gpu)<nxt:continue
        dest=target(gpu)
        ios=[r for r in io if cmd(r)==cmd(gpu) and val(r,'gpu-submission-id')==val(gpu,'gpu-submission-id')]
        read=one(r for r in ios if not writes(r) and sid(r)==surf)
        write=one(r for r in ios if writes(r) and sid(r)==dest)
        assert val(read,'segment-id')==val(write,'segment-id') and val(read,'pid')==val(write,'pid')!=pid
        assert stamp(w)<=stamp(read)<nxt and end(gpu)<nxt
        comp=dict(gpu=span(gpu),cmd=hex(cmd(gpu)),segment=val(read,'segment-id'),read=stamp(read),inputs=sources(gpu),dest=dest)
        candidates=[s for s in shown if fmt(s,'display-name')=='Built-In Display 1' and sid(s)==dest and end(gpu)<=time(s)<nxt]
        if candidates:
            s=min(candidates,key=time)
            swap=one(r for r in swaps if val(r,'timestamp')==val(s,'start') and sid(r)==dest)
            q=one(r for r in queue if val(r,'swap-id')==val(swap,'swap-id'))
            assert stamp(write)<=stamp(q)<time(s) and abs(stamp(swap)-stamp(q)-val(swap,'delay')/1e6)<.001
            assert not any(target(g)==dest and end(gpu)<time(g)<time(s) for g in comps)
            comp.update(block=val(s,'connection-UUID'),swap=hex(val(swap,'swap-id')),queue=stamp(q),at=time(s),pulse=pulses.index(time(s))+1)
        item['consumers'].append(comp)
    print(f['seq'],[(a['dest'],a.get('at')) for a in item['consumers']])
    aux.append(item)
result=dict(run=ctx['record']['run'],pid=pid,originBoundsMs=[ctx['lo'],ctx['hi']],markers=len(ctx['marks']),pulse=pulses,
    strict=direct,auxiliary=aux,xmlSHA256={k:digest(stage/(k+'.xml'))for k in set(ctx['schemas'])})
(out/'chain.json').write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')

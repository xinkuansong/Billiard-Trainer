#!/usr/bin/env python3
"""Project entry for development turns. No Git, network, prompts, model or build required."""
import argparse, json, re, sys, os, time
from pathlib import Path
from types import SimpleNamespace
sys.path.insert(0,str(Path(__file__).resolve().parent))
import kb, maintenance, lifecycle, followup

def path_ok(s):
    p=Path(s)
    allowed=kb.ALLOWED-{'website','tests'}
    rule=s.startswith('.cursor/rules/') or maintenance.control_path(s) or s in maintenance.CONFIG_METADATA
    return (p.parts and (p.parts[0] in allowed or rule) and s==p.as_posix() and
            not any(t in ('..','.git','output','build','private','secrets','credentials') for t in p.parts) and
            not maintenance.restricted_name(kb,s) and not maintenance.IDENTIFIER.search(s) and
            (not s.endswith('.xcconfig') or s in maintenance.CONFIG_METADATA)
            and (kb.ROOT/p).resolve()==kb.ROOT/p)

def note(task,reason,verification,paths,mode='finish'):
    kb.require(kb.contract.ID.fullmatch(task) and len(task)<=100,'invalid task id')
    kb.require(paths and all(path_ok(s) for s in paths),'unsupported paths')
    for s in [task,reason,verification]:
        kb.require(0<len(s.strip())<=340 and not kb.SENSITIVE.search(s) and not maintenance.IDENTIFIER.search(s)
                   and not re.search(r'[\x00-\x1f]|https?://',s,re.I),'unsafe note')
    return dict(task=task,reason=reason,verification=verification,paths=sorted(set(paths)),mode=mode)

def brief(x,stale,items):
    # Stale conclusions must not be served to a new developer as current facts.
    obj=x['id']
    outdated=obj in stale
    result=dict(id=obj,state='过期' if outdated else x['state'],
                consumers=sorted(set(kb.closure(items,[obj]))-{obj})[:6])
    if outdated:
        return dict(result,action='来源或依赖已变，先核原件和变更记录',sources=x['sources'][:3])
    assessment=x.get('assessment',{})
    refs=assessment.get('evidence',[])+x['sources']
    text=assessment.get('finding') or x['summary']
    result.update(summary=text if len(text)<=320 else text[:320]+'…',
                  scope=assessment.get('scope',x['claims'][0]['kind']),
                  sources=list(dict.fromkeys(refs))[:3])
    if assessment.get('gap'):
        result.update(gap=assessment['gap'],owner=assessment['owner'])
    if x['state']=='冲突':result['action']='并列查证，不能自行选定产品结论'
    return result

def start(query):
    kb.require(not kb.SENSITIVE.search(query),'unsafe query')
    d=kb.current()
    if not d:return dict(status='missing',error=True)
    stale,missing=kb.health(d)
    # The compact opening view should not spend all its slots on sizes of
    # the same question bank or rows of one market/chronicle table.
    hit=[];more=[];seen=set()
    selected=followup.select(d,stale,query)
    ranked=selected if selected is not None else (kb.rank(d['items'],query) if query else [])
    for x in ranked[:12]:
        name=x['id']
        family=(name.rsplit('.',1)[0] if name.startswith(('bank.','archive.','inventory.market.'))
                and name!='inventory.market.policy' else name)
        (more if family in seen else hit).append(x)
        seen.add(family)
    hit=(hit+more)[:4]
    stages=followup.current(d,stale)
    briefs=[brief(x,stale,d['items']) for x in hit]
    for row in briefs:
        if row['id'] in stages:row['stage']=stages[row['id']]
    return dict(status='paused' if (kb.TASK/'PAUSED').exists() else 'read-only',
                generation=d['generation'],stale=len(stale),missing=missing,
                briefs=briefs,**followup.summary(d,stale),
                matches=[[x['id'],'过期' if x['id'] in stale else x['state'],x['title']] for x in hit])

def finish(info):
    started=time.time_ns()
    if (kb.TASK/'PAUSED').exists():return dict(status='paused')
    args=SimpleNamespace(command='sync',preview=False,event=None,full=False,site=True,args=info['paths'],note=info)
    # An automatic run cannot sign off a changed source or review receipt.
    with lifecycle.writer(kb):
        kb.require(kb.pointer() is not None,'initialize handbook explicitly')
        r=maintenance.update(kb,args,True)
        if r.get('error'):return r
        d=kb.load_edition(r['generation'])
        kb.require(kb.pointer()['generation']==r['generation'] and d['inputs']==d['freshness']['search']==d['freshness']['page'],'mixed edition')
        audit=maintenance.ledger(kb,d)
        # A last-moment concurrent edit, including a newly created file, must not be
        # reported as synchronized. Retry on a stable workspace, without self-approval.
        checked=kb.fingerprint(d['hashes'],d)[0]
        late=kb.source_diff(audit['watch'],maintenance.inventory(kb,dict(hashes=checked)))
        late.update(kb.source_diff(checked,d['hashes']))
        late.update(kb.source_diff(kb.assess.tags(kb,*kb.assess.load(kb)),d['rulings']))
        for n in ('cards','changes'):
            prefix='docs/handbook/'+n+'/'
            late.update({str(f.relative_to(kb.ROOT)) for f in (kb.DOC/n).glob('*/*.md')}^
                        {x['card'] for x in d['items'] if x.get('card','').startswith(prefix)})
        if d['generator']!=kb.generator():late.add('generator')
        counts={k:len(v) for k,v in r['changes'].items() if v}
        findings=[x['id'] for x in d['items'] if x['state']=='待核' and x['id'] not in d['stale']]
        if not late and not d['missing'] and info['mode']=='finish':
            # Only retire patch markers for this session, while holding the writer lock.
            session=os.environ.get('CODEX_THREAD_ID')
            folder=kb.TASK/'session-markers'
            if session and folder.resolve()==folder:
                for ticket in folder.glob(kb.digest(session)+'-*.json'):
                    if ticket.resolve()==ticket and ticket.stat().st_mtime_ns<=started:
                        ticket.unlink()
        return dict(status='retry' if late else r['status'],generation=r['generation'],changes=counts,
                    task=info['task'],registration=r['registration'],untracked_paths=r['untracked_paths'],
                    affected=len(r['active']),targets=r['targets'][:24],unmapped=r['changes']['unmapped'][:12],
                    needs_review=sorted(set(r['targets'])&set(d['stale']))[:24],
                    stale=len(d['stale']),pending=len(findings),missing=d['missing'][:12],late=sorted(late)[:10],
                    error=bool(late or d['missing']),**followup.summary(d,set(d['stale'])))

def hook(event):
    # Only an explicit patch in THIS project and turn can arm Stop. Do not
    # persist tool input, prompts, responses, session ids or environment values.
    if (event.get('permission_mode')=='plan' or event.get('agent_id') or event.get('stop_hook_active')
        or (kb.TASK/'PAUSED').exists() or not event.get('turn_id') or not event.get('session_id')
        or not Path(event.get('cwd','/')).resolve().is_relative_to(kb.ROOT)):return {}
    name=kb.digest(event['session_id'])+'-'+kb.digest(event['turn_id'])
    p=kb.TASK/'session-markers'/(name+'.json')
    kb.require(p.resolve()==p,'unsafe marker')
    kind=event.get('hook_event_name')
    if kind=='PostToolUse' and event.get('tool_name')=='apply_patch':
        command=event.get('tool_input',{}).get('command','')
        if not isinstance(command,str):return {}
        paths=set()
        for value in re.findall(r'^\*\*\* (?:Add File|Update File|Delete File|Move to): (.+)$',command,re.M):
            f=Path(event['cwd'])/value
            if not f.is_relative_to(kb.ROOT):continue
            s=str(f.relative_to(kb.ROOT))
            if path_ok(s) and (maintenance.control_path(s) or not s.startswith(
                ('docs/handbook/','tasks/product-handbook/','scripts/handbook/','tasks/PROGRESS.md'))
                or s.startswith(('docs/handbook/cards/','docs/handbook/changes/'))):
                paths.add(s)
        if paths and kb.pointer():
            # Do not wait behind a long-running publisher in PostToolUse.
            target=p.with_name(name+'-'+kb.digest(sorted(paths))+'.json')
            kb.require(target.resolve()==target,'unsafe marker')
            kb.atomic(target,json.dumps({'paths':sorted(paths)}))
    elif kind=='Stop':
        tickets=list(p.parent.glob(name+'-*.json'))
        if p.exists():tickets.append(p)
        if not tickets:return {}
        paths=set()
        for ticket in tickets:
            data=json.loads(kb.read_bytes(ticket))
            paths.update(data.get('paths') or [data['path']])
        # Regular finish has priority. If a different writer published, check
        # for remaining work too; maintenance is idempotent when already current.
        result=finish(note('auto-stop','检测到开发改动，自动核差。变更原因以原任务记录为准。','本次仅更新知识索引',paths,'hook'))
        if result.get('error'):return {'systemMessage':'产品全书有未同步的输入，请在本项目按维护手册重试。'}
        for ticket in tickets:ticket.unlink(missing_ok=True)
    return {}

def main():
    p=argparse.ArgumentParser()
    p.add_argument('--root',type=Path,default=kb.ROOT)
    p.add_argument('--providers',default=','.join(kb.PROVIDERS))
    sub=p.add_subparsers(dest='command',required=True)
    a=sub.add_parser('start');a.add_argument('query',nargs='?',default='')
    a=sub.add_parser('finish')
    for arg in ('task','reason','verification'):a.add_argument('--'+arg,required=True)
    a.add_argument('--path',action='append',required=True)
    sub.add_parser('hook')
    args=p.parse_args()
    kb.setup(args.root)
    kb.SELECTED=list(filter(None,args.providers.split(',')))
    if args.command=='hook':
        try:report=hook(json.load(sys.stdin))
        except (ValueError,TypeError,KeyError,AttributeError,OSError,ImportError,IndexError):
            report={'systemMessage':'产品全书未完成自动核差，请查本项目维护手册。'}
    elif args.command=='start':report=start(args.query)
    else:report=finish(note(args.task,args.reason,args.verification,args.path))
    print(json.dumps(report,ensure_ascii=False))
    return 2 if report.get('error') else 0

if __name__=='__main__':
    try:sys.exit(main())
    except (ValueError,KeyError,OSError,TypeError,IndexError,ImportError) as e:
        print('产品全书维护未完成。检查输入、暂停标记与当前代，按维护手册重新核差。',type(e).__name__,file=sys.stderr)
        sys.exit(2)

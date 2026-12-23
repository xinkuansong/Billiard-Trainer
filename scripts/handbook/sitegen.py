"""Deterministic standalone reader for a single immutable edition."""
import json
from pathlib import Path
import kb, followup

def render(d):
    # Only projected fields. Never include file contents, full event payloads, or local paths.
    kb.validate(d['items'])
    items=[]
    stages=followup.current(d,set(d.get('stale',[])))
    for x in d['items']:
        row={name:x[name] for name in ['volume','title','id','aliases','summary','body','sources','related','state']}
        if x.get('assessment') and x['id'] not in d.get('stale',[]):row['assessment']=x['assessment']
        if x['id'] in stages:row['stage']=stages[x['id']]
        row.update(curated='card' in x,claims=[{k:c[k] for k in ('key','kind','conditions','sources','exceptions','value','review_state') if k in c}
                                                for c in x.get('claims',[])])
        items.append(row)
    fields=['volumes','date','scope','inputs','missing','stale','freshness','recent','comparison','fixture','released']
    model={key:d[key] for key in fields if key in d}
    model['items']=items
    model['stage_labels']=d.get('followup',{}).get('labels',[])
    if model.get('freshness',{}).get('page')!=model.get('freshness',{}).get('search'):
        model['missing']=[*model.get('missing',[]),'mixed.generations']
        model['stale']=[i['id'] for i in items]
    raw=json.dumps(model,ensure_ascii=False,separators=(',',':'),sort_keys=True)
    if kb.SENSITIVE.search(raw):raise ValueError('restricted display')
    raw=raw.replace('<',r'\u003c').replace('>',r'\u003e').replace('&',r'\u0026').replace('\u2028',r'\u2028').replace('\u2029',r'\u2029')
    return Path(__file__).with_name('reader.html').read_text().replace('@@MODEL@@',raw)

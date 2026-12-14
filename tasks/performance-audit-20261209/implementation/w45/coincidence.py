"""Measure whether removing more repeated notifications would remove observed independent root groups."""
from pathlib import Path
import json
h=Path(__file__).resolve().parent
result={}
for row in json.loads((h/'second.json').read_bytes())['details']:
    role=row['mode']
    impact=json.loads((h/role/'impact.json').read_bytes())
    m=json.loads((h/role/'metrics.json').read_bytes())
    assert m['motion']==impact['motion']==row['sha']
    groups=impact['roots']
    aim=[r for r in groups if r['aim']]
    busy=set(row['onlyRepeatedBusy'])
    same=[r for r in groups if set(r['pageTimes']) & busy]
    alone=[r for r in same if set(r['pageTimes'])<=busy]
    assert sum(len(busy.intersection(r['pageTimes']))for r in groups)==len(busy)
    assert len(aim)==m['input'] and all(r['aim']==1 for r in aim)
    def detail(group):
        total=sum(r['queue']for r in group)
        return dict(groups=len(group),queueMs=round(total,6),pctOfQueue=round(100*total/m['system']['all']['queueMs'],3))
    result[role]=dict(sha=row['sha'],all=detail(groups),withAim=detail(aim),repeatedBusyPageGroups=detail(same),
                        onlyRepeatedBusy=detail(alone),withoutAim=[r for r in groups if not r['aim']])
    print(role,{k:v for k,v in result[role].items() if k not in ('sha','withoutAim')})
(h/'coincidence.json').write_text(json.dumps(result,indent=1)+'\n')

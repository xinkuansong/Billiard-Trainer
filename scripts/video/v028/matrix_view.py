"""Build a fully offline 33,600-cell viewer, comparison tables and camera contact sheet."""
import json
import math as m
from collections import Counter
from pathlib import Path
import sys

from matrix import BLOCKS,ids,classify,read,D,angle,vector,require
from verify_matrix import projected,verify

def outcome(s):
    if s['direct']: return 0
    if s['scratch']: return 2
    if not s['contacts']: return 6
    return {'missed':1,'wrongPocket':3,'indirect':4,'success':5}[s['outcome']]


def numbers(r):
    ok,why = classify(r)
    if ok!='valid':
        return ('!' if ok=='unknown' else '-')+why
    a,b = r['A'],r['B']
    def props(s):
        if 'v' not in s: return None,None,None
        vx,vz = s['v']
        wx,wy,wz = s['w']
        speed = m.hypot(vx,vz)
        err = m.degrees(angle(vector(r['T'],r['P']),s['out']))
        return round(err,4),round(speed,4),round((wx*vz-wz*vx)/speed,3)
    ae,av,ar = props(a)
    be,bv,br = props(b)
    off = angle(a['shaft'],b['shaft'])
    return [outcome(a),outcome(b),round(m.degrees(off),5),ae,be,av,bv,ar,br,round(1000*m.dist(r['C'],r['G'])*m.tan(off),3)]


def build(data):
    cells,pos=[],[]
    valid=excluded=unknown=0
    for block in BLOCKS:
        rows=[data[i] for i in ids(block)]
        baseline=next((r for r in rows if 'G' in r),rows[0])
        for r in rows:
            require(all(r[k]==baseline[k] for k in 'CTP') and ('G' not in r or r['G']==baseline['G']),'changed layout')
        pos.append([baseline.get(k) for k in 'CTPG'])
        packet=[numbers(r) for r in rows]
        valid+=sum(isinstance(x,list) for x in packet)
        excluded+=sum(isinstance(x,str) and x[0]=='-' for x in packet)
        unknown+=sum(isinstance(x,str) and x[0]=='!' for x in packet)
        cells.append(packet)
    info=f'有效 {valid:,} 组，排除 {excluded:,} 组，待核 {unknown:,} 组。'
    model=dict(cells=cells,pos=pos,note=info)
    return Path(__file__).with_name('matrix.template.html').read_text().replace('__DATA__',json.dumps(model,ensure_ascii=False,separators=(',',':')))


def report(data,status,cases):
    labels=['11','01','10','00']
    def counts(items):
        bucket=Counter(k if k!='valid' else v for k,v in items)
        values=[bucket[k] for k in labels]
        return ' | '.join(str(n) for n in [sum(values),*values,bucket['excluded'],bucket['unknown']])
    print('# W3 · 输入对账和候选复放')
    print('\n每行以输入为单位。直进按同一完整终局规则判定，白球落袋不能计入直进。每组 A、B 任一项待核，整对移出有效列。')
    print('\n| 球心距 | 有效 | 都直进 | 仅 B 直进 | 仅 A 直进 | 均未直进 | 排除 | 待核 |\n|---|---|---|---|---|---|---|---|')
    for ct in (30,60,90,120):
        print(f'| {ct} cm | '+counts(v for k,v in status.items() if k.startswith(str(ct)+'_'))+' |')
    print('| 合计 | '+counts(status.values())+' |')
    print('\n距离组可摆球形数量不同。四档合计仅供核账，不能用总数推断距离的因果效应。')
    print('\n| 分类 | 原因代码 | 数量 |\n|---|---|---|')
    for (k,v),n in sorted(Counter(status.values()).items()):
        if k!='valid':
            print('| '+('排除' if k=='excluded' else '待核')+f' | {v} | {n} |')
    print('\n## 同杆向和自动修正\n\nID 依次为两球球心距 cm、切角 °、到有效瞄点距离 cm、杆速 dm/s、横塞与高低打点百分之一 R。第三项 0 表示 W1 固定黑八。负切角为另设的反切自测，均不并入矩阵。')
    print('\n| ID | A 几何 | B 自动 | A 碰前 m/s | 前滚 rad/s | A 离线 ° | B 离线 ° | 杆向差 ° | 截面差 mm |\n|---|---|---|---|---|---|---|---|---|')
    names=['直进','未进','母球落袋','错袋','间接进袋','多次碰球','未碰球']
    for r in cases:
        v=numbers(r)
        if isinstance(v,str):
            print('| '+r['id']+' | 待核 | 整对隔离 | — | — | — | — | — | — |')
        else:
            a,b,d,ae,be,av,bv,ar,br,mm=v
            be = 0.0 if abs(be)<.0005 else be
            print(f"| {r['id']} | {names[a]} | {names[b]} | {av:.3f} | {ar:+.2f} | {ae:+.3f} | {be:+.3f} | {d:+.3f} | {mm:+.2f} |")


def cameras(cases):
    views=[]
    for r in cases:
        if classify(r)[0]!='valid': continue
        for k in 'AB':
            views.append({'id':r['id'],'method':k,'eye':projected(r,k,True),'main':projected(r,k,False)})
    return views


if __name__=='__main__':
    folder=Path(sys.argv[1])
    data,status,cases=verify(folder)
    (folder/'review.html').write_text(build(data))
    (folder/'cameras.json').write_text(json.dumps(cameras(cases),indent=2)+'\n')
    report(data,status,cases)

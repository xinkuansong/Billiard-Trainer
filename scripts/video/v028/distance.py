"""Validate the native W2 attachments, make the standalone reader and report."""
import hashlib
import itertools
import json
import math as m
import sys
from collections import Counter
from pathlib import Path

from audit import angle, require, vector, signed, OUTCOMES

CT = [30, 60, 90, 120]
CUT = range(0, 76, 5)
TP = [30, 60, 100]
SPEED = [12, 16, 20, 25, 30]
X, Y = range(-45, 46, 15), [-40, -30, 0, 30, 40]
TIPS = {(0, 0):'中心', (0, 30):'高杆', (0, -30):'低杆', (30, 0):'左塞', (-30, 0):'右塞'}
D = .05715


def pilot():
    for ct in CT:
        for x, y in TIPS:
            yield ct, 30, 0, 20, x, y
        for tp in TP:
            yield ct, 30, tp, 20, 0, 0
    for speed in SPEED:
        if speed != 20:
            yield 60, 30, 0, speed, 0, 0
    for cut in CUT:
        if cut != 30:
            yield 60, cut, 60, 20, 0, 0
    for x, y in itertools.product(X, Y):
        if x or y:
            yield 60, 30, 60, 16, x, y
    yield from [(5,30,0,20,0,0),(120,75,100,20,0,0),(120,75,30,20,0,0),(60,30,60,16,0,0)]


def measure(row, s):
    key = row['id']
    cg, tp = vector(row['C'],row['G']), vector(row['T'],row['P'])
    require(s['settled'] and s['termination']=='settled' and s['outcome'] in OUTCOMES, key+' incomplete')
    require(s['access'] and abs(angle(cg,s['shaft'])-s['offset'])<2e-6,key+' shaft')
    hits = [e for e in s['events'] if e[0]=='hit']
    pots = {e[1]:e[2] for e in s['events'] if e[0]=='pot'}
    require(len(hits)==s['contacts'] and s.get('pocket')==pots.get('object'),key+' events')
    require(s['scratch']==('cueBall' in pots),key+' scratch')
    require(s['direct']==(s['outcome']=='success' and len(hits)==1),key+' verdict')
    if s['direct']:
        require(s.get('first')=='object' and pots.get('object')=='pocket_1' and not s['scratch']
                and s['events'][0][0]=='hit',key+' direct')
    result = dict(verdict='直进' if s['direct'] else OUTCOMES[s['outcome']], delta=m.degrees(angle(cg,s['shaft'])))
    if hits:
        require(s['first']=='object' and set(hits[0][1:])=={'cueBall','object'},key+' first')
        normal = vector(s['impact'],s['other'])
        gap = (m.hypot(*normal)-D)*1e6
        moved = m.dist(row['T'],s['other'])*1e6
        if key=='30_30_0_20_30_0' and s is row['A']:
            # Quarantine this exact first-contact anomaly, never use it in the figures.
            require(199<gap<199.2 and moved==0 and 'out' not in s,key+' recheck anomaly')
            return dict(verdict=result['verdict'],delta=result['delta'],unknown=True)
        require((abs(gap-10)<.11 and moved<.1) or
                (abs(gap-30)<.11 and abs(moved-15)<.2),key+' contact '+str((gap,moved)))
        vx,vz = s['v']
        wx,wy,wz = s['w']
        v = m.hypot(vx,vz)
        result.update(v=v, roll=(wx*vz-wz*vx)/v, side=wy, state=s['state'], time=s['time'],
                      impact=s['impact'], start=m.degrees(angle(s['shaft'],s['v0'])),
                      incoming=m.degrees(angle(s['v0'],s['v'])), normal=m.degrees(angle(tp,normal)))
        require('out' in s and abs(angle(s['out'],s['targetVelocity']))<1e-6,key+' departure')
        if 'out' in s:
            result.update(error=m.degrees(angle(tp,s['out'])),throw=m.degrees(angle(normal,s['out'])))
    return result


def check(data, edges, source):
    rows = data['rows']
    require(data['pocket']==1 and abs(data['diameter']-D)<1e-8,'setup')
    require([tuple(map(int,r['id'].split('_'))) for r in rows]==list(pilot()),'jobs')
    stats = data['stats']
    require(stats['wholeSHA']==stats['shardSHA'] and stats['source']==source,'shard or source')
    require([stats[k] for k in ('full','partial','resume','cache','repair','changed')]==
            [len(rows),30,len(rows)-30,0,10,10],'resume')
    grid = set(itertools.product(CT,CUT,TP,SPEED,X,Y))
    require(len(grid)==33600 and len(grid & set(pilot()))==64,'matrix')
    require(Counter(r.get('exclude') for r in rows)==Counter({None:76,'table':4,'overlap':1,'tip':8}),'accounting')
    groups, main = {name:[] for name in TIPS.values()}, {}
    for r in rows:
        key = r['id']
        ct,cut,tp,speed,x,y = map(int,key.split('_'))
        if 'exclude' in r:
            reason = 'overlap' if ct/100<=D else 'table' if any(abs(v)>lim-D/2 for name in 'CT' for v,lim in zip(r[name],(1.27,.635))) else 'tip' if x*x+y*y>2500 else None
            require(r['exclude']==reason and 'A' not in r and 'B' not in r,key+' exclusion')
            continue
        require(x*x+y*y<=2500 and r.get('replay') is True and r['A']['offset']==0,key+' input')
        c,g,t,p = (r[k] for k in 'CGTP')
        require(abs(m.dist(c,t)-ct/100)<1e-6 and (tp==0 or abs(m.dist(t,p)-tp/100)<1e-5),key+' CT/TP')
        require(abs(m.dist(g,t)-D)<1e-6 and abs(angle(vector(g,t),vector(t,p)))<2e-6,key+' G')
        require(abs(m.degrees(angle(vector(t,p),vector(c,g)))-cut)<.001 and abs(r['measured']-cut)<.05,key+' cut')
        a,b = [measure(r,r[k]) for k in 'AB']
        if tp==0 and speed==20:
            require(all(r[k]==rows[0][k] for k in 'TGP'),key+' fixed target')
            require(all('error' in s or s.get('unknown') for s in (a,b)),key+' no impact')
            require(main.setdefault(ct,r)['C']==c,key+' changed cue')
            groups[TIPS[x,y]].append(dict(ct=ct,cg=m.dist(c,g)*100,A=a,B=b,
                                         mm=m.dist(c,g)*1000*m.tan(m.radians(b['delta']))))
    require(all([r['ct'] for r in group]==CT for group in groups.values()),'distance coverage')
    geom = edges['geometry']
    require([(r['ct'],r['cut']) for r in geom]==list(itertools.product(CT,range(-75,76,5))),'geometry')
    for r in geom:
        a = m.radians(r['cut'])
        l = m.sqrt((r['ct']/100)**2-(D*m.sin(a))**2)-D*m.cos(a)
        delta = m.atan2(-D*m.sin(a),2*l+D*m.cos(a))
        require(abs(r['point'][0]-m.degrees(delta))<1e-5 and abs(r['point'][1]-1000*l*m.sin(delta))<1e-5,'contact line')
        require(abs(r['pipe']-D)<1e-7 and abs(r['overlap']-(1-abs(m.sin(a))))<1e-7,'pipe')
    require(len(edges['windows'])==5,'windows')
    for w in edges['windows']:
        require(w['edgeStates']==[False,False] and not w['isolatedDirections'],'open edges')
        require(len(w['intervals'])==len(w['fineIntervals'])==1,'intervals')
        for k in ['leftDegrees','rightDegrees']:
            require(abs(w['intervals'][0][k]-w['fineIntervals'][0][k])<.0001,'unstable window')
        if w['tp']:
            require(abs(m.dist(w['target'],w['P'])-w['tp']/100)<1e-5,'TP inverse')
    require(Counter(q['ct'] for q in edges['bounds'])==Counter({30:2,60:2,90:1,120:2}),'brackets')
    for q in edges['bounds']:
        r = main[q['ct']]
        if 'unknown' in q:
            require(q['ct']==90 and q['base']==r['B']['offset'],'unknown seed')
            grid = [round(m.degrees(s['offset']-q['base'])/.025) for s in q['unknown']]
            require(sorted(grid)==list(range(-40,41)) and all(s['settled'] and s['access'] and s['outcome'] in OUTCOMES for s in q['unknown']),'unknown grid')
            require(len(q['unknown'])==81 and all(not s['direct'] for s in q['unknown']),'unknown')
            continue
        require(q['trials'][-1]['direct'] and q['trials'][0]['offset']==q['base'],'seed')
        require(q['in']['direct'] and not q['out']['direct'] and q['base']==r['B']['offset'],'bracket')
        for k in ['in','out']:
            measure(r,q[k])
        require(0<abs(m.degrees(q['in']['offset']-q['out']['offset']))<.00005,'precision')
    return groups


def report(data, edges, groups):
    print('# W2 · 两球起始球心距对照')
    print('\nCuePhys 模拟，固定 30°、杆速 2 m/s、1 号袋、同一目标球与有效瞄点。A 按几何线打，B 用自动修正。')
    print('\n以下列出 A 碰前的状态、速度、沿前滚方向的角速度（负号为回旋）与绕 Y 轴角速度。离线角相对预定目标线，偏转角相对实际碰撞法线。杆向差和横移比较 B 与 A。单位为 cm、m/s、rad/s、°、mm。')
    print('\n| 打点 | CT | CG | 状态 | 球速 | 前滚 | 侧旋 | A 偏转 | A 离线 | B 杆向差 | 横移 | B 离线 | A → B |')
    print('|'+'---|'*13)
    for tip,rows in groups.items():
        for r in rows:
            a,b = r['A'],r['B']
            state = {'rolling':'滚动','sliding':'滑动'}.get(a.get('state'),'待核')
            part = ['—']*5 if a.get('unknown') else [f"{a['v']:.3f}"]+[signed(a[k],d) for k,d in [('roll',2),('side',2),('throw',3),('error',3)]]
            print('| '+' | '.join([tip,str(r['ct']),f"{r['cg']:.2f}",state,*part,signed(b['delta'],3),
                                    signed(r['mm'],2),signed(b['error'],3),a['verdict']+' → '+b['verdict']])+' |')
    print('\n左塞 30 cm 的 A 杆首碰间隙异常且缺少离开方向。只列引擎终局及 B 杆数据，整对不作入片证据。')
    print('\n## 两种角度范围\n\n以黑八为顶点，按目标球直线无碰库通过袋口的几何条件测量。左右界相对指向袋孔中心的方向。')
    print('\n| TP (cm) | 方向变化 | 左界 ° | 右界 ° | 总宽 ° |\n|---|---|---|---|---|')
    for w in edges['windows']:
        i = w['intervals'][0]
        print(f"| {m.dist(w['target'],w['P'])*100:.2f} | {w['turn']}° | {i['leftDegrees']:.4f} | {i['rightDegrees']:.4f} | {w['totalWidthDegrees']:.4f} |")
    print('\n以母球为顶点，固定中心打点与杆速，角度相对几何杆向。每行给出一对相邻的直进与非直进实测样本，允许正式判定认可的袋角接触。仅标局部切换，不能推为连续容错区间。')
    print('\n| CT (cm) | B 杆向 ° | 直进起点 ° | 直进样本 ° | 非直进样本 ° | 结果 |\n|---|---|---|---|---|---|')
    for q in edges['bounds']:
        if 'unknown' in q:
            print(f"| {q['ct']} | {m.degrees(q['base']):+.5f} | — | — | — | 81 次探测未找到直进起点，边界未知 |")
            continue
        offsets = [q['base'],q['trials'][-1]['offset'],q['in']['offset'],q['out']['offset']]
        print('| '+str(q['ct'])+' | '+' | '.join(f'{m.degrees(v):+.5f}' for v in offsets)+' | '+OUTCOMES[q['out']['outcome']]+' |')
    print('\n## 接触点误瞄\n\n固定 30°，每格依次为杆向差 ° 与假想球心到试瞄直线的有向垂距 mm。经验取点沿母球到同一有效瞄点的连线取母球面点。')
    print('\n| CT (cm) | 母球心直瞄接触点 | 经验取点后平移 |\n|---|---|---|')
    for r in edges['geometry']:
        if r['cut']==30:
            print('| '+str(r['ct'])+' | '+' | '.join(f'{r[k][0]:+.3f} / {r[k][1]:+.3f}' for k in ('point','parallel'))+' |')


if __name__=='__main__':
    folder = Path(sys.argv[1])
    data,edges = (json.loads((folder/name).read_text()) for name in ('W2.json','boundaries.json'))
    source = hashlib.sha256((folder/'sources.sha256').read_bytes()).hexdigest()
    groups = check(data,edges,source)
    if '--html' in sys.argv:
        print(Path(__file__).with_name('distance.template.html').read_text().replace('__GROUPS__',json.dumps(groups,ensure_ascii=False)))
    else:
        report(data,edges,groups)

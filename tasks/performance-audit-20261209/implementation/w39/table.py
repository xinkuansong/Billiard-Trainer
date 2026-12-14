"""W39 report tables, with no additional device work or re-analysis of legacy inputs."""
from pathlib import Path
import json,sys
h=Path(__file__).resolve().parent
load=lambda file:json.loads(file.read_text())
values={'B2':load(h.parent/'w36/summary.json')['results']['B2'],'E1':load(h.parent/'w38/E1.json')['result']}
for name in sys.argv[1:]:values[name]=load(h/(name+'.json'))['result']
def f(v):return '—' if v is None else f'{v:.2f}'
def row(*items):print('| '+' | '.join(map(str,items))+' |')
print('## 结果对照\n')
row('版本','人称','首帧请求','首个正值时间','首次匹配的输入序号','零回执','主线程排队中位 / P95','配对数','正值帧数','长间隔','松手后 Metal MiB')
row('---','---',*(['---:']*9))
for name,g in values.items():
 for n,m in enumerate(g['modes']):
    a=m['active'];q=m['stats']['mainQueue']
    fr=m.get('frames39',m.get('frames38'))
    row(name,'一三'[n],f(fr[0]['issued']) if fr else '—',f(a['firstOnMs']),a['firstMatchedInput'] or '—',a['nonpositive'],f(q['p50'])+' / '+f(q['p95']),m['samplesCaptured'],str(a['same1200'])+' / '+str(a['same200to1200']),a['gaps25'],f(m['after']['mem']/2**20))
print('''
单位为毫秒，位置配对数分母为每段 72 笔，首次匹配的输入序号从 1 起计。正值帧数为前 1200 ms / 第 200–1200 ms，长间隔按整个活动段计。B2 原生 SCNView 未记录相同口径的请求时间。各行来自同一台 iPad 的不同短片段，B2、F2 充电，E1、F1 未充电。比较不作跨设备推算。

## 前四帧的实际时序

以下时间均相对于各自首笔调瞄投递。显示时间为零时，显示回调列只代表回调到达时刻，不能作为画面已显示的依据。不同命令的 GPU 时段可以交叠。
''')
row('版本','人称','帧','绘制请求','纹理就绪','提交返回','调度回调','GPU 起止','完成回调','显示回调','App 呈现时间')
row('---','---',*(['---:']*9))
for name in sys.argv[1:]:
 for n,m in enumerate(values[name]['modes']):
    for r in m['frames39'][:4]:
        row(name,'一三'[n],r['wakeIndex'],f(r['issued']),f(r['ready']),f(r['commit']),f(r.get('scheduled')),f(r['gpuStart'])+'–'+f(r['gpuEnd']),f(r.get('completed')),f(r['callback']),f(r['on']) if r['on'] else '零回执')

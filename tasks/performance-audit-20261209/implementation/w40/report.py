"""Summarize joined evidence, one row per actually correlated item."""
from pathlib import Path
import json
h=Path(__file__).resolve().parent
load=lambda p:json.loads(p.read_text())
def stats(key):
    d=h.parent/'w39' if key=='T1' else h
    t=load(d/'system.json')
    a=load(d/'T1.json')
    m=load(h/(key+'-memory.json'))
    assert t['run']==m['run']==a['run']
    f=t['frames'][0]
    visible=next((z for z in t['frames'] if z['eye'] and z['eye']!=f['eye']),None)
    return [a['frames'][0]['issue'],f['appCommit'],f['driver'][1]-f['driver'][0],
        f['wireCount'],f['wireMs'],f['gpu'][0]-f['appCommit'],f['gpu'][0],f['gpu'][1],
        f['fragmentMs'],f['display'],visible['display'] if visible else None,
        m['wire120']['ms'],m['levels'][-1]['app']]
labels=['首个绘制请求','首次提交返回','首帧驱动处理','驱动内 Wire Memory 次数','驱动内 Wire Memory 总时长',
    '提交返回至 GPU 开始','GPU 开始','GPU 结束','首帧片元执行合计','首个系统交换','前四帧中首次不同机位的系统交换',
    '前 120 ms 进程 Wire Memory 总时长','1 秒时 App Metal 已分配量 MiB']
def fmt(v):
    if v is None:return '未见'
    return str(v) if isinstance(v,int) else f'{v:.2f}'
print('| 首笔投递起算，时间单位 ms | T1 | G1 |')
print('| --- | ---: | ---: |')
for name,t,g in zip(labels,stats('T1'),stats('G1')):
    print('|',name,'|',fmt(t),'|',fmt(g),'|')

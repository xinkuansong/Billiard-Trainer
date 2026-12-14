import json
from pathlib import Path
folder=Path(__file__).resolve().parent
def render(data):
    title={'I':'台呢全域直接光照','P':'台呢平面范围直接光照','S':'台呢其余区域直接光照','L':'平面排除遮挡后','V':'平面仍需查影','T':'完整台呢','B':'球','W':'木边和桌腿','U':'球杆','O':'球及其他桌体','F':'台呢加 O','X':'木饰面四角候选','N':'同版材质副本'}
    lines=['| 对照 | 第三人称降幅 | 第一人称降幅 | 第三 / 第一变化面积 |','|---|---:|---:|---:|']
    for tag,name in title.items():
        v=[name+' '+tag];areas=[]
        for k in ('third','first'):
            s=data[k]['timings'][tag]
            v.append(('%.2f%%'% (s['gain']*100))+(' ✓' if s['effect'] and s['speed'] else ''))
            areas.append('%.2f%%'%(data[k]['coverage'][tag]['share']*100))
        v.append(' / '.join(areas))
        lines.append('| '+' | '.join(v)+' |')
    return '\n'.join(lines)
if __name__=='__main__':print(render(json.loads((folder/'results.json').read_bytes())))

def candidate(data):
    labels={'C':'球杆 C','W':'木饰面及桌腿 W','J':'两者合并 J','Y':'合并再加四角判断 Y','N':'同版 N'}
    rows=['| 机位 | 本轮修改 | 降幅 | 更快 | 第 2–4 帧 | P95 原版 → 候选 ms | 改变像素 / 最大差 |',
          '|---|---|---:|---:|---:|---:|---:|']
    for pose,name in [('third','第三人称'),('first','第一人称')]:
        if pose not in data:continue
        for key,label in labels.items():
            q=data[pose]['timings'][key]
            c=data[pose]['coverage'][key]
            rows.append('| '+' | '.join([name,label,'%.2f%%'%(100*q['gain'])+(' ✓' if q['speed']and q['effect']else ''),str(q['win'])+'/8','%.2f%%'%(100*q['other']),'%.2f → %.2f'%(q['pcts'][0][1],q['pcts'][1][1]),'%d / %d'%(c['count'],c['peak'])])+' |')
    return '\n'.join(rows)

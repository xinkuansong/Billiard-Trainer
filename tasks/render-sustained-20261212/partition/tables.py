"""Compact comparison tables for the batch notes."""
import sys,json
from pathlib import Path
here=Path(__file__).resolve().parent
def read(k):return json.loads((here/(k+'.json')).read_bytes())
def sustained(s):
    return next((str(i+1) for i in range(len(s)) if min(s[i:])>0),'—')
def fixed(isMobile):
    rows=['| 机位 | 配对降幅 | 首帧 ms | P50 ms | P95 ms | P99 ms | 过筛 | 中位持续省时起点 | 最差组持续省时起点 |',
          '|---|---:|---:|---:|---:|---:|---|---:|---:|']
    for k in (['aligned'] if isMobile else ['W30','B3']):
        result=read(k)
        for label,view in [('third','第三'),('first','第一')]:
            z=result[label]
            for ref in ('AG' if isMobile else 'W'):
                s=z[ref+'D']if isMobile else z
                name=(('正式' if ref=='A' else '直算') if isMobile else k)+' '+view
                def stats(t):return [t['first'],*t['p50p95p99max'][:3]]
                a,b=[stats(z['timing'][t])for t in [ref,'D']]
                fields=[name,'%.2f%%'%(100*s['gain'])]+['%.3f → %.3f'%p for p in zip(a,b)]+['是' if s['speedPass']else '否',sustained(s['prefixMedian']),sustained(s['prefixWorst'])]
                rows.append('| '+' | '.join(fields)+' |')
    return '\n'.join(rows)
def motion():
    rows=['| 方案 | W30 五球 | W30 三球 | B3 五球 | B3 三球 |','|---|---:|---:|---:|---:|']
    for tag,name in [('Q','40 向'),('T','48 向'),('E','64 向转置')]:
        row=[name]
        for k in ['W30','B3']:
            arm=read(k+'-moving')['arms'][tag]
            for label in ['five','three']:
                s=arm[label]
                passed=s['gain']>s['threshold'] and min(s['direction'])>0 and s['gpu'][tag][1]<=s['gpu']['W'][1]
                row.append(('%.2f%%'%(s['gain']*100))+(' 通过' if passed else ''))
        rows.append('| '+' | '.join(row)+' |')
    return '\n'.join(rows)
if __name__=='__main__':
    for k in sys.argv[1:]:print(motion() if k=='motion' else fixed(k=='mobile'))

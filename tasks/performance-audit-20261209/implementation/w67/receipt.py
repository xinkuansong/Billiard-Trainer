"""Apply W66's app-only definitions unmodified, replacing only the PID source for xctrace launch."""
from pathlib import Path
import sys
h=Path(__file__).resolve().parent
src=h.parent/'w66/measure.py'
s0=src.read_text().split("results['sha256']=")[0]
old="assert s['pid']==read(p/'launch.json')['result']['process']['processIdentifier']"
assert s0.count(old)==1
exec(s0.replace(old,"assert s['pid']==read(p/'ready.json')['pid']==int((p/'record67.go').read_text())"))
raw=['state.json','ready.json','args.json','record.json','record67.go','block.json']
results['sha256']={k:sha(p/k) for k in raw}
results['w66MeasureSHA256']=sha(src)
ref=read(box.parent.parent/'performance-daily-wave66-20261214/device/shot/state.json')
results['w66']={k:diff(s[k],ref[k]) for k in ('solved','next')}
results['w66']['initialChanged']=[i for i,(u,v) in enumerate(zip(s['initial'],ref['initial'])) if u!=v]
results['w66']['ready']=diff(s['samples'][0],ref['samples'][0])
results['w66']['atSignal']=diff(s['samples'][1],ref['samples'][0])
results['w66']['setup']=[k for k in results['setup']if s[k]!=ref[k]]
print(audit,end,cost,results['w66'],results['conditions'])
for name,row in windows.items():
    print(name,row['shown'],row['fps'],row['within20Pct'],row['over20'])
(h/'receipt.json').write_text(json.dumps(results,indent=1,allow_nan=False)+'\n')
# Additional cross-run checks report drift, never classify by tolerance.
import struct
def decode(code,val):
    return struct.unpack('>'+code,struct.pack('>'+('I' if code=='f' else 'Q'),int(val)))[0]
x,y=[r['samples'][-1]['board']for r in [s,ref]]
cross=dict(keysEqual=x.keys()==y.keys(),boardDelta={k:[decode('d',a)-decode('d',b) for a,b in zip(x[k],y[k])]for k in x if x[k]!=y.get(k)},
  endChanged=diff(s['samples'][-1],ref['samples'][-1]),
  initialPositionChanges=[k for k,(i,j) in enumerate(zip(s['initial'],ref['initial'])) if i[12:15]!=j[12:15]],
  solvedByPhase={m:dict(durationChangeSec=decode('f',s[m]['time'])-decode('f',ref[m]['time']),
      events=[[a,b]for a,b in itertools.zip_longest(s[m]['events'],ref[m]['events'])if a!=b])for m in ['solved','next']},
  refSHA256=sha(box.parent.parent/'performance-daily-wave66-20261214/device/shot/state.json'))
(h/'drift.json').write_text(json.dumps(cross,indent=1)+'\n')

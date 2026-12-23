"""Aggregate complete samples and retain individual measurements for audit."""
import csv
import json
import statistics
import sys
from pathlib import Path
import runpy
OPTIONS = runpy.run_path(str(Path(__file__).with_name("sample.py")))["OPTIONS"]

def read(path):
    row=json.loads(path.read_text())
    route,key,token=path.parent.name.split('-')
    assert row['route']==route and row['id']==token and OPTIONS[key]==(row['mode'],row['duration'])
    t=row['events']
    def delta(end, start='app'):
        return round(t[end]-t[start],1)
    def wait(kind):
        if 'ui.'+kind+'Ask' not in t: return None
        return delta('ui.'+kind+'Lock','ui.'+kind+'Ask')
    def afterAction(event):
        return delta(event, 'action') if event in t else None
    assert row['pid']==json.loads((path.parent/'launch.json').read_text())['result']['process']['processIdentifier']
    return dict(route=route,variant=key,trial=token,mode=row['mode'],duration=row['duration'],
                welcome=delta('welcome'),dismiss=delta('dismiss'),home=delta('home'),
                warmStart=delta('warm'),modelDone=delta('bg.modelEnd'),meshDone=delta('bg.meshEnd'),
                warmDone=delta('warmEnd'),warmDuration=delta('warmEnd','warm'),
                remainingAtAction=delta('warmEnd','action'),action=delta('action'),
                modelWait=wait('model'),meshWait=wait('mesh'),
                homeToAction=delta('action','home'),homeToNextTick=delta('nextTick','home'),
                sampleTime=delta('drawEnd','drawStart') if 'drawEnd' in t else None,
                prepared=afterAction('entryPrepared'),hit='staged' in t,
                actionTick=afterAction('tickAfterAction'),felt=afterAction('feltDone'),
                feltRender=afterAction('feltRender'),feltNil='feltFail' in t,
                reflection=afterAction('reflected'),draw=delta('frame','configured'),
                setupStart=delta('setup','action'),setupTime=delta('configured','setup'),
                actionFrame=delta('frame','action'),actionReady=delta('ready','action'),
                total=delta('ready'),maxGap=round(row['maxGapMS'],1),ticks=row['ticks'],
                footprintMB=round(row['footprintMB'],1),thermal=row['thermal'],lowPower=row['lowPower'])

def main():
    root=Path(sys.argv[1])
    prefix=sys.argv[3] if len(sys.argv)>3 else 'series'
    rows=[read(path) for path in sorted(root.glob('*/*/valid.json'),key=lambda x:x.stat().st_mtime_ns)
          if path.parents[1].name.startswith(prefix)]
    assert rows and len(set(r['trial'] for r in rows))==len(rows)
    if len(sys.argv)>2:
        with Path(sys.argv[2]).open('w',newline='') as f:
            writer=csv.DictWriter(f,fieldnames=rows[0],lineterminator='\n')
            writer.writeheader()
            writer.writerows(rows)
    metrics='home sampleTime prepared hit actionTick setupStart setupTime draw felt reflection actionFrame actionReady total maxGap footprintMB'.split()
    print('route group n',*metrics)
    for route,key in sorted({(r['route'],r['variant']) for r in rows}):
        group=[r for r in rows if (r['route'],r['variant'])==(route,key)]
        print(route,key,len(group),*[round(statistics.median(r[m] for r in group),1)
              if all(r[m] is not None for r in group) else '-' for m in metrics])

if __name__=='__main__':
    main()

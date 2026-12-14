"""Read xctrace interval data. Never treat sentinel/empty channels as measured values."""
from pathlib import Path
import sys,xml.etree.ElementTree as ET,datetime,json,statistics as st,collections,math

def table(path):
    root=ET.parse(path)
    names=[c.findtext('mnemonic') for c in root.iter('col')]
    lut={e.get('id'):e for e in root.iter() if 'id' in e.attrib}
    for raw in root.iter('row'):
        assert len(names)==len(raw)
        row={}
        for name,e in zip(names,raw):
            if 'ref' in e.attrib:e=lut[e.get('ref')]
            if e.tag=='sentinel':continue
            if e.tag=='process':row['pid']=int(e.findtext('pid'))
            elif e.tag in ['start-time','duration']:row[name]=int(e.text)*1e-9
            elif e.tag in ['percent-per-hour','subsystem-power-impact','display-brightness','uint32','uint64','size-in-bytes']:row[name]=float(e.text)
            else:row[name]=e.text or e.get('fmt')
        yield row
def weighted(data,key,ranges):
    dur=sum(b-a for a,b in ranges)
    covered=0
    numerator=0
    count=0
    prev=-1
    for r in sorted((r for r in data if key in r),key=lambda r:r['start']):
        a=r['start'];b=a+r['duration']
        assert a>=prev-0.0001,(key,prev,a,b)
        prev=b
        t=sum(max(0,min(b,right)-max(a,left))for left,right in ranges)
        if t<=0:continue
        covered+=t
        count+=1
        numerator+=t*r[key]
    return dict(n=count,mean=round(numerator/covered,4) if covered else None,seconds=round(covered,4),coverage=round(covered/dur,5) if dur else 0,**({'batteryPercent':round(numerator/3600,5)} if key=='power-usage' else {}))
def analyze(d,s,windows):
    toc=ET.parse(d/'toc.xml')
    process=toc.find('.//target/process')
    pid=int(process.get('pid'))
    assert pid==s['pid'] and process.get('name')=='球迹 W63 能耗'
    assert toc.find('.//target/device').get('model')=='iPad (A16)'
    start=datetime.datetime.fromisoformat(toc.findtext('.//summary/start-date')).timestamp()
    stamps=[r['wall']-r['t'] for r in s['samples']]
    offset=st.median(stamps)-start
    system=list(table(d/'SystemPowerLevel.xml'))
    app=list(table(d/'ProcessSubsystemPowerImpact.xml'))
    thermal=list(table(d/'device-thermal-state-intervals.xml'))
    charging=list(table(d/'DeviceChargingState.xml'))
    brightness=list(table(d/'DisplayBrightnessLevel.xml'))
    assert set(r['pid']for r in app)=={pid}
    out=dict(pid=pid,start=start,offset=offset,driftMs=round((max(stamps)-min(stamps))*1000,3),
             wallDuration=toc.findtext('.//summary/duration'),thermal=thermal,charging=charging,brightness=brightness,
             systemIntervals=len(system),processIntervals=len(app),windows={})
    for group,segments in windows.items():
        if not segments:continue
        spans=sorted((l+offset,r+offset)for l,r in segments)
        assert all(l<r for l,r in spans) and all(a[1]<=b[0]for a,b in zip(spans,spans[1:]))
        r=dict(seconds=round(sum(b-a for a,b in spans),5),start=spans[0][0],end=spans[-1][1])
        r['system']=weighted(system,'power-usage',spans)
        for key in ('cpu','gpu','display','networking'):r[key]=weighted(app,key+'-impact',spans)
        out['windows'][group]=r
    return out
if __name__=='__main__':
    folder=Path(sys.argv[1]);state=json.loads((folder/'state.json').read_bytes())
    s=state['samples'];result=analyze(folder,state,{'window':[(s[0]['t'],s[-1]['t'])]})
    print(json.dumps(result,indent=1,ensure_ascii=False))

"""V028 W4. Local macOS scratch voice, 60 fps editorial timeline and review assets."""
from array import array
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import math
from pathlib import Path
import subprocess
import wave

ROOT = Path(__file__).resolve().parents[3]
BASE = ROOT / 'tasks/video-v028'
OUT = BASE / 'w4'
TMP = ROOT / 'output/v028-w4'
FPS, HZ, SPF = 60, 24000, 400
VOICE, RATE = 'Tingting', 195
STARTS = [0,25,85,160,275,345,435,525,610,670,700]


def check(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def score():
    chapters = []
    for row in (OUT/'score.txt').read_text().splitlines():
        if row.startswith('# '):
            _, start, title = row.split(' ', 2)
            i = len(chapters)
            check(int(start) == STARTS[i], title)
            shots = []
            chapters.append(dict(title=title, start=int(start)*FPS, end=STARTS[i+1]*FPS, shots=shots))
        elif row.strip():
            weight, cases, visual, words = row.split('|')
            timing, _, play = weight.partition('@')
            hold = timing.startswith('!')
            check(bool(words) != hold and (hold or not play), row)
            shots.append(dict(id=f'{i+1:02}.{len(shots)+1:02}', cases=cases.split(), visual=visual,
                              weight=int(timing.lstrip('!'))*FPS, hold=hold, play=play,
                              lines=[dict(text=t) for t in words.split('/') if t]))
    return chapters


def record(text):
    key = digest(f'{VOICE}/{RATE}/{HZ}/{text}'.encode())
    dest = TMP/'clips'/(key+'.pcm')
    if not dest.exists():
        ai = dest.with_suffix('.aiff')
        subprocess.run(['say','-v',VOICE,'-r',str(RATE),'-o',str(ai),text], check=True)
        pcm = subprocess.check_output(['ffmpeg','-v','error','-i',ai,'-ac','1','-ar',str(HZ),'-f','s16le','-'])
        samples = array('h', pcm)
        check(max(samples)>400 and len(samples)>HZ//5, text)
        a = next(i for i,x in enumerate(samples) if abs(x)>80)
        b = next(i for i,x in enumerate(reversed(samples)) if abs(x)>80)
        dest.write_bytes(samples[max(0,a-1200):len(samples)-max(0,b-1800)].tobytes())
    return dest.read_bytes()


def voices(chapters):
    (TMP/'clips').mkdir(parents=True,exist_ok=True)
    texts = list(dict.fromkeys(l['text'] for c in chapters for s in c['shots'] for l in s['lines']))
    with ThreadPoolExecutor(max_workers=3) as pool:
        clips = dict(zip(texts,pool.map(record,texts)))
    for c in chapters:
        for s in c['shots']:
            for line in s['lines']:
                line['frames'] = math.ceil(len(clips[line['text']])/(2*SPF))
            s['minimum'] = s['weight'] if s['hold'] else 30+sum(l['frames']+9 for l in s['lines'])
        print(c['title'], 'spare seconds', round((c['end']-c['start']-sum(s['minimum'] for s in c['shots']))/FPS,2))
    return clips


INPUTS = {
    'M':'60_30_100_20_0_0', 'Z':'60_0_100_20_0_0', 'NearPocket':'60_30_30_20_0_0',
    'H':'60_25_100_20_0_0', 'I':'60_35_100_20_0_0', 'N':'90_30_100_20_0_0',
    'Slow':'60_30_100_12_0_0', 'Fast':'60_30_100_30_0_0',
    'L':'60_30_100_20_30_0', 'Mirror':'60_-30_100_20_0_0',
    **{f'D{ct}':f'{ct}_30_100_20_0_-30' for ct in (30,60,90,120)},
    **{f'R{ct}':f'{ct}_30_100_20_-30_0' for ct in (30,60,90,120)}
}
SOURCES = {
    'w2/boundaries.json':'d6a986530b6a3c049fe1491f4f95515dac4ce03c8eea90a3231d66d13b7312d5',
    'w3/replay.json':'8c59f85b2c27c7b1f59cdbaeb5e1ecb9b8f0c583f2edb40d01b3ad294f445cc8'
}


def evidence():
    from matrix import angle, vector, D, classify
    from verify_matrix import projected
    for name, expected in SOURCES.items():
        check(digest((BASE/name).read_bytes())==expected, 'review changed evidence '+name)
    lookup = {r['id']:r for r in json.loads((BASE/'w3/replay.json').read_bytes())['cases']}
    windows = json.loads((BASE/'w2/boundaries.json').read_bytes())['windows']
    rows = {k:lookup[v] for k,v in INPUTS.items()}
    result = {}
    for alias,r in rows.items():
        check(classify(r)[0]=='valid',alias)
        ct,cut,tp,s,x,y = map(int,r['id'].split('_'))
        c,t,p,g = (r[k] for k in 'CTPG')
        n = [v/math.dist(t,p) for v in vector(t,p)]
        q = [z-u*D/2 for z,u in zip(t,n)]
        j = [z+u*D/2 for z,u in zip(c,n)]
        check(abs(math.dist(c,t)*100-ct)<.001 and abs(math.dist(t,p)*100-tp)<.001 and
              math.dist(vector(j,q),vector(c,g))<1e-6 and abs(r['measured']-abs(cut))<.001 and
              abs(math.degrees(angle(n,vector(c,g)))-cut)<.001,alias+' geometry')
        expected = ('missed','success') if alias in ('L','D90','Mirror') or alias.startswith('R') else (
            ('success','scratch') if alias=='N' else ('success','success'))
        for side,verdict in zip('AB',expected):
            check(r[side]['outcome']==verdict and r[side]['direct']==(verdict=='success'),alias+' verdict')
        turn = angle(r['A']['shaft'],r['B']['shaft'])
        delta = math.degrees(turn)
        mm = 1000*math.dist(c,g)*math.tan(turn)
        f = result[alias] = dict(id=r['id'],ctCm=ct,tpCm=tp,cutDeg=cut,speed=s/10,xR=x/100,yR=y/100,
                                Q=q,J=j,overlap=1-math.sin(math.radians(abs(cut))),
                                targetX=projected(r,'A',True)['T'][0],shaftDeltaDeg=delta,shiftAtGmm=mm)
        for key in 'AB':
            shot = r[key]
            vx,vz = shot['v']
            wx,_,wz = shot['w']
            v = math.hypot(vx,vz)
            w = (wx*vz-wz*vx)/v
            err = math.degrees(angle(n,shot['out']))
            normal = vector(shot['impact'],shot['other'])
            f[key] = dict(launchDeg=math.degrees(angle(shot['shaft'],shot['v0'])),
                          preImpactTurnDeg=math.degrees(angle(shot['v0'],shot['v'])),
                          fromNormalDeg=math.degrees(angle(normal,shot['out'])),
                          fromTPDeg=err,speed=v,forwardSpin=w,state=shot['state'],time=shot['time'],
                          duration=r['frames'+key]['duration'],outcome=shot['outcome'],
                          direct=shot['direct'],scratch=shot['scratch'])
        if alias=='M':
            # Intersect C -> Q with a circle about T of radius D. Only the near root is reachable.
            u = [v/math.dist(c,q) for v in vector(c,q)]
            t0 = sum(v*z for v,z in zip(vector(c,t),u))
            along = t0-math.sqrt(D*D-math.dist(c,t)**2+t0*t0)
            contactCenter = [a+along*b for a,b in zip(c,u)]
            check(0<along<math.dist(c,q) and abs(math.dist(contactCenter,t)-D)<1e-8,'wrong aim')
            blue = [a+D/2*b/math.dist(c,p) for a,b in zip(c,vector(c,p))]
            f.update(wrongCenter=contactCenter,wrongQ=[(a+b)/2 for a,b in zip(contactCenter,t)],
                     cpBlue=blue,blueErrorMm=math.dist(j,blue)*1000,
                     cpLineErrorDeg=math.degrees(angle(vector(c,g),vector(blue,q))))
        if alias in ('NearPocket','M','N'):
            i,win = next((i,h) for i,h in enumerate(windows) if h['tp']==tp and h['turn']==0)
            check(win['target']==t and win['P']==p and len(win['intervals'])==1,alias+' window')
            interval = win['intervals'][0]
            offset = math.degrees(math.atan2(n[1],n[0])-win['baseRadians'])
            check(interval['leftDegrees']<offset<interval['rightDegrees'],alias+' P')
            f.update(windowIndex=i,widthDeg=win['totalWidthDegrees'])
    check(result['M']['targetX']<960<result['Mirror']['targetX'],'edge')
    check(abs(result['R60']['A']['preImpactTurnDeg'])<.001,'curve')
    check([round(result[f'D{i}']['A']['forwardSpin'],1) for i in (30,60,90,120)]==
          [-51.9,-29.5,-4.1,26.] and result['D120']['A']['state']=='sliding','spin')
    return rows,result


FIELDS = {
    '02':'C T P', '03':'C T P G', '04':'C T P G measured', '05':'C T P G measured A.shaft',
    '06':'C T P G measured A.time A.impact A.other A.v A.w A.state A.out A.events A.direct',
    '07':'C G A.shaft A.v0 A.v A.impact A.other A.out framesA.cueBall T P',
    '08':'C G T P A.shaft B.shaft A.impact B.impact A.out B.out A.events B.events A.direct B.direct B.scratch',
    '09':'C T G P measured B.shaft B.events framesB.cueBall', '10':'C T G P measured A.shaft A.direct B.direct'
}


def references(s, facts):
    chapter = s['id'][:2]
    fields = ['id']+FIELDS.get(chapter,'C T P G').split()
    if s['id'] in ('06.05','06.06','06.07'):
        fields.append('framesA.cueBall')
    if s['id'] in ('06.08','06.09'):
        fields.extend(['B.shaft','B.direct'])
    for side in s['play']:
        fields.extend(['frames'+side+'.duration','frames'+side+'.eventTimes',side+'.events'])
    fields = list(dict.fromkeys(fields))
    if s['id']=='10.05':
        return [dict(id='aimPointScene2D', fields=['AngleHomeView.accuracyEntries','TrainingProject.aimPoint.title','AimPointSceneTrainingView','aimPointTraining.cameraMode=3D'])]
    refs = [dict(id=INPUTS[k],fields=fields) for k in s['cases']]
    if chapter=='02':
        for k in s['cases']:
            refs.append(dict(id=f"w2/boundaries.json#windows[{facts[k]['windowIndex']}]",
                             fields=['target','P','tp','turn','intervals','totalWidthDegrees']))
    return refs


def distribute(total, weights):
    acc = start = 0
    for w in weights:
        acc += w
        end = round(total*acc/sum(weights))
        yield end-start
        start = end


def schedule(chapters, rows, facts):
    check(len(chapters)==10 and set(INPUTS)=={k for c in chapters for s in c['shots'] for k in s['cases']},'coverage')
    frame = 0
    for c in chapters:
        check(c['start']==frame,c['title'])
        shots = c['shots']
        spare = c['end']-frame-sum(s['minimum'] for s in shots)
        check(spare>=0,c['title']+' overrun')
        weights = [0 if s['hold'] else max(30,s['weight']-s['minimum']) for s in shots]
        for s,extra in zip(shots,distribute(spare,weights)):
            start = frame
            frame += s.pop('minimum')+extra
            s.pop('weight')
            s.update(start=start,end=frame,refs=references(s,facts),playback=[])
            if s.pop('hold'):
                s.update(transition='切',transitionFrames=0)
            else:
                s.update(transition='收标记',transitionFrames=12)
                # Divide breathing room between lead-in, phrase boundaries and visual tail.
                spaces = list(distribute(extra,[2]+[3]*(len(s['lines'])-1)+[4]))
                cursor = start+12+spaces[0]
                for i,line in enumerate(s['lines']):
                    stop = cursor+line.pop('frames')
                    line.update(id=f"{s['id']}.{i+1}",start=cursor,end=stop,refs=s['refs'])
                    cursor = stop+9+spaces[i+1]
                check(cursor+18==frame,s['id']+' padding')
            play = s.pop('play')
            if play:
                check(len(s['cases'])==1 and play in ('A','B','AB'),s['id'])
                r = rows[s['cases'][0]]
                launch = start+(180 if s['id']=='09.05' else 18)
                for k in play:
                    data = r['frames'+k]
                    end = launch+math.ceil(FPS*data['duration'])
                    check(end<frame and data['settled'],s['id']+' truncated')
                    s['playback'].append(dict(id=r['id'],side=k,launch=launch,settled=end,
                        events=[dict(event=e,t=t,frame=launch+round(t*FPS)) for e,t in
                                zip(r[k]['events'],data['eventTimes'],strict=True)]))
            if s['id']=='08.05':
                s['freezeAt'] = {k:rows['R60'][k]['time'] for k in 'AB'}
        check(frame==c['end'],c['title']+' end')


def timecode(frame, srt=False):
    if srt:
        t = round(frame*1000/FPS)
        return f'00:{t//60000:02}:{t//1000%60:02},{t%1000:03}'
    return f'{frame//3600:02}:{frame//60%60:02}:{frame%60:02}'


def subtitle(text):
    if len(text)<=18:
        return text
    split = min(range(1,len(text)),key=lambda i:abs(len(text)/2-i)+(0 if text[i-1] in '，。' else 9))
    return text[:split]+'\n'+text[split:]


def mix(chapters, clips):
    shots = [s for c in chapters for s in c['shots']]
    lines = [l for s in shots for l in s['lines']]
    wav,output = TMP/'timing.wav',OUT/'readthrough.m4a'
    subs = []
    with wave.open(str(wav),'wb') as w:
        w.setparams((1,2,HZ,0,'NONE','NONE'))
        for i,l in enumerate(lines,1):
            start,stop = l['start'],l['end']
            check(start*SPF>=w.tell() and l['refs'],l['id'])
            w.writeframesraw(bytes((start*SPF-w.tell())*2))
            w.writeframesraw(clips[l['text']])
            check(w.tell()<=stop*SPF,l['id'])
            subs.append(f"{i}\n{timecode(start,True)} --> {timecode(stop,True)}\n{subtitle(l['text'])}\n")
        w.writeframesraw(bytes((STARTS[-1]*HZ-w.tell())*2))
    (OUT/'readthrough.srt').write_text('\n'.join(subs))
    subprocess.run(['ffmpeg','-y','-v','error','-i',wav,'-af','volume=-2dB','-c:a','aac','-b:a','64k',
                    '-movflags','+faststart',output],check=True)
    info = json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',output]))['streams'][0]
    check(float(info['duration'])==STARTS[-1] and int(info['sample_rate'])==HZ and info['channels']==1,info)
    raw = array('h',subprocess.check_output(['ffmpeg','-v','error','-xerror','-i',output,'-f','s16le','-']))
    check(STARTS[-1]*HZ<=len(raw)<STARTS[-1]*HZ+1024,'AAC padding')
    def peak(x):
        return max(max(x),-min(x))
    for l in lines:
        check(peak(raw[l['start']*SPF:l['end']*SPF])>300,'silent '+l['id'])
    holds = [s for s in shots if not s['lines']]
    for s in holds:
        check(peak(raw[s['start']*SPF:s['end']*SPF])==0,'hold '+s['id'])
    level = peak(raw)
    check(level<32767,'clipping')
    return dict(durationSec=float(info['duration']),frames=STARTS[-1]*FPS,chapters=len(chapters),
                cases=len(INPUTS),shots=len(shots),spokenLines=len(lines),silentWindows=len(holds),
                choiceSeconds=[(s['end']-s['start'])//FPS for s in holds if not s['playback']],
                fullSpeedPlays=sum(len(s['playback']) for s in holds),
                spokenWindowSec=round(sum(l['end']-l['start'] for l in lines)/FPS,3),
                peakDBFS=round(20*math.log10(level/32768),2),decodedSamples=len(raw),sampleRate=HZ,
                audioSHA256=digest(output.read_bytes()))


def script(model):
    doc = ['# V028 · 逐镜头执行稿','',
           '[同步试读](review.html) · [试读音轨](readthrough.m4a) · [字幕](readthrough.srt) · [取证说明](../W4.md)','',
           '时间码按分、秒、帧记录，60 帧每秒，出点不计入本镜。每个口播镜末 12 帧收标记，静默镜直切。A 沿几何线，B 自动修正。', '']
    for i,c in enumerate(model['chapters'],1):
        doc.extend([f"## {i:02}　{c['title']}　{timecode(c['start'])}","",
                    '| 镜号与时间 | 旁白 | 画面与声音 | 取证 |','|---|---|---|---|'])
        for s in c['shots']:
            talk = '<br>'.join(f"{timecode(l['start'])}　{l['text']}" for l in s['lines'])
            if not talk:
                talk = f"**击球留白 {(s['end']-s['start'])/FPS:g} 秒**" if s['playback'] else f"**静默 {(s['end']-s['start'])/FPS:g} 秒**"
            sync = '　'.join(f"{p['side']} 出杆 {timecode(p['launch'])}，停局 {timecode(p['settled'])}" for p in s['playback'])
            ref = ' '.join(s['cases']) if s['id']!='10.05' else 'App'
            doc.append(f"| {s['id']}<br>{timecode(s['start'])}–{timecode(s['end'])} | {talk} | {s['visual']}{sync} | {ref} |")
        doc.append('')
    doc.extend(['## 取证索引','','以下从 W3 实际输入及首碰记录导出。角度按 X–Z 记号，横移过 G 量取。状态与事件见 [timeline.json](timeline.json)。','',
                '| 代号 | 输入 ID | A 碰前球速 m/s | A 前转分量 rad/s | A 黑八离线角 | B 黑八离线角 | B 杆向差 | G 截面横移 mm |',
                '|---|---|---|---|---|---|---|---|'])
    for k,r in model['cases'].items():
        doc.append(f"| {k} | `{r['id']}` | {r['A']['speed']:.3f} | {r['A']['forwardSpin']:+.3f} | {r['A']['fromTPDeg']:+.4f}° | {r['B']['fromTPDeg']:+.4f}° | {r['shaftDeltaDeg']:+.5f}° | {r['shiftAtGmm']:+.3f} |")
    (OUT/'SCRIPT.md').write_text('\n'.join(doc)+'\n')


def main():
    rows,facts = evidence()
    chapters = score()
    clips = voices(chapters)
    schedule(chapters,rows,facts)
    model = dict(fps=FPS,voice=VOICE,rate=RATE,sources=SOURCES,cases=facts,chapters=chapters)
    data = json.dumps(model,ensure_ascii=False,separators=(',',':'))
    (OUT/'timeline.json').write_text(data+'\n')
    script(model)
    stats = mix(chapters,clips)
    page = Path(__file__).with_name('readthrough.template.html').read_text()
    (OUT/'review.html').write_text(page.replace('__DATA__',data.replace('</','<\\/')))
    stats['timelineSHA256'] = digest((OUT/'timeline.json').read_bytes())
    print(stats)
    (OUT/'validation.json').write_text(json.dumps(stats,indent=2)+'\n')


if __name__=='__main__':
    main()

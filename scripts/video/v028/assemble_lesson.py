"""Rebuild V028's perspective cut and independently audit native scene telemetry."""
from array import array
from pathlib import Path
from tempfile import TemporaryDirectory
import json, math, subprocess, sys
from readthrough import BASE, ROOT, OUT, SOURCES, check, digest, timecode
from verify_capture import load, project, normalize, diff, tag

KEYS = ['M-B', 'R60-A', 'R60-B']
RATE = 48000
SPF = RATE//60
DEST = BASE/'w6'


def media(*args):
    return subprocess.check_output(['ffmpeg','-loglevel','error','-y','-xerror',*args])


def audio(path):
    return array('h',media('-i',path,'-ar',str(RATE),'-ac','1','-f','s16le','-'))


def check_camera(f,axis,c):
    check(f['ortho'] is False and 0 < f['fov'] < 90,'perspective')
    eye = f['eye']
    delta = diff(f['focus'],eye)
    check(delta[1]<0 and math.hypot(*delta[::2])>.05,'nonvertical')
    if f['rig'] in ('third','descent'):
        check(math.dist(normalize(delta[::2]),axis)<1e-5 and
              math.dist(normalize(diff(c,eye[::2])),axis)<1e-5,'off-axis')
    cam = dict(f,up=[0,1,0])
    # Offscreen objects behind a macro camera cross its projection singularity.
    # Check every subject in front of the camera and inside the image.
    errors=[]
    for k in ('cue','target'):
        rel=diff(f[k],eye)
        if sum(u*v for u,v in zip(rel,normalize(delta)))<.005:
            continue
        x,y=project(cam,f[k])
        if 0<=x<=1920 and 0<=y<=1080:
            errors.append(math.dist((x,y),f[k+'Px'][:2]))
    check(errors or f['rig']=='detail','no subject '+str(f['frame']))
    err=max(errors,default=0)
    check(err<.1,'projection '+str(f['frame']))
    return err


def audit(folder,key,m,raw,edit):
    a,b = key.split('-')
    check(m['id']==raw['id']==edit['cases'][a]['id'] and m['side']==b,'ID')
    axis = normalize(diff(raw['G'],raw['C'])) if a=='M' else normalize(raw[b]['shaft'])
    check(math.dist(axis,m['shaft'])<1e-6,'wrong axis')
    old = load(BASE/'w5'/key/'capture.json')
    record = {x['frame']:x for x in old['frames']}
    check(abs(m['event']-raw[b]['time'])<1e-6 and m['launch']==old['launch'],'event')
    seq = [i for s,e in m['spans'] for i in range(s,e)]
    check(seq==[r['frame'] for r in m['frames']],'missing frame')
    if a=='R60':
        check(set(record)<=set(seq),'missing replay')
    peak=0
    visible=0
    for row in m['frames']:
        f=row['frame']
        peak=max(peak,check_camera(row,axis,raw['C']))
        if a=='M':
            if 8040<=f<8700:
                check(math.dist(row['cue'],row['target'])>=.05715-1e-6,'overlap')
                if f>=8400:
                    check(abs(math.dist(row['cue'],row['target'])-.05715)<1e-6,'wrong first tangent')
            else:
                check(math.dist(row['cue'][::2],raw['C'])<1e-6,'moved cue')
            if row['rig']=='descent':
                for label in ('cuePx','targetPx'):
                    x,y,_=row[label]
                    check(90<x<1830 and 180<y<880,'descent margin')
                if f in (16500,17099):
                    cam=old['views']['third' if f==16500 else 'eye']
                    check(abs(row['eye'][1]-cam['eye'][1])<1e-6 and
                          abs(math.dist(row['eye'][::2],raw['C'])-math.dist(cam['eye'][::2],raw['C']))<1e-6
                          and abs(row['fov']-cam['fov'])<1e-5,'rig endpoint')
        elif f in record:
            ref=record[f]
            check(abs(row['time']-ref['time'])<1e-6,'playback')
            for k,oldk in [('cue','cue'),('target','object')]:
                check(math.dist(row[k],ref[oldk])<1e-6,'replay divergence '+str(f))
                if row['rig']=='third' and row[k][1]>.8:
                    x,y,_=row[k+'Px']
                    check(55<x<1865 and 55<y<1025,'offscreen '+str(f))
                    visible+=1
    return dict(frames=len(seq),renderSeconds=m['seconds'],maxErrorPx=peak,visibleBallChecks=visible)


def sound_and_text(edit,spans):
    source=audio(OUT/'readthrough.m4a')
    mix=array('h')
    cuts=[]
    subs=[]
    effects=[]
    cursor=0
    for start,end in spans:
        chunk=source[start*SPF:end*SPF]
        check(len(chunk)==(end-start)*SPF,'short audio')
        mix.extend(chunk)
        cuts.append(dict(first=cursor,source=[start,end]))
        for c in edit['chapters']:
            for s in c['shots']:
                for l in s['lines']:
                    if start<l['end'] and l['start']<end:
                        check(start<=l['start'] and l['end']<=end,'cut mid-sentence')
                        i=cursor+l['start']-start
                        j=cursor+l['end']-start
                        subs.append(f"{len(subs)+1}\n{timecode(i,True)} --> {timecode(j,True)}\n{l['text']}\n")
                for play in s['playback']:
                    if start<=play['launch']<end:
                        launch=cursor+play['launch']-start
                        effects.append((launch*SPF,'cue_strike'))
                        for event in play['events']:
                            kind={'hit':'ball_hit','rail':'cushion','pot':'pocket'}[event['event'][0]]
                            effects.append((launch*SPF+round(RATE*event['t']),kind))
        cursor+=end-start
    for start,name in effects:
        sample=audio(ROOT/'CuePhys/Resources/Audio'/('sfx_'+name+'.caf'))
        gain={'cue_strike':.41,'ball_hit':.35,'cushion':.20,'pocket':.32}[name]/max(map(abs,sample))
        for i,x in enumerate(sample,start):
            check(i<len(mix),'truncated sound')
            mix[i]+=round(x*gain*32767)
    expected = [p for c in edit['chapters'] for s in c['shots'] if s['id'] in ('08.02','08.04')
                for p in s['playback']]
    check([p['side'] for p in expected]==['A','B'] and 3600<=cursor<=5400,'selected plays or duration')
    check(len(effects)==sum(1+len(p['events']) for p in expected),'missing or extra sound')
    (DEST/'lesson.srt').write_text('\n'.join(subs))
    return mix,dict(cuts=cuts,effects=effects,rate=RATE,captions=len(subs),frames=cursor)


def main(folder):
    DEST.mkdir(exist_ok=True)
    check(load(folder/'summary.json')['passedTests']==1,'native')
    check(digest((folder/'replay.json').read_bytes())==SOURCES['w3/replay.json'],'W3')
    edit=load(folder/'timeline.json')
    if edit!=load(OUT/'timeline.json'):
        # The first proof predates the new final exercise. Its footage ends before chapter 9.
        check(digest((folder/'timeline.json').read_bytes())=='aa2fd636e88eedb41609a7d1ed8cbdd224f9e6417f4075d625968ebf63131c7e',
              'unknown timeline')
        current=load(OUT/'timeline.json')
        last=current['chapters'][-1]['shots'][-1]
        check(last['id']=='10.05' and last['start']>33148,'outro outside preview')
        current['chapters'][-1]['shots'][-1]=edit['chapters'][-1]['shots'][-1]
        check(current==edit,'W4 source drift')
    raw={r['id']:r for r in load(folder/'replay.json')['cases']}
    stats={}
    spans=[]
    with TemporaryDirectory() as work:
        tmp=Path(work)
        for i,key in enumerate(KEYS):
            path=folder/key
            m=load(path/'lesson.json')
            stats[key]=audit(path,key,m,raw[m['id']],edit)
            spans+=m['spans']
            print(key,stats[key],flush=True)
        mix,report=sound_and_text(edit,spans)
        (tmp/'audio.raw').write_bytes(mix.tobytes())
        seq=tmp/'list.txt'
        seq.write_text(''.join("file '"+str((folder/key/'perspective.mp4').resolve())+"'\n" for key in KEYS))
        media('-f','concat','-safe','0','-i',seq,'-c:v','copy',tmp/'native.mp4')
        report['videoHash']=tag(tmp/'native.mp4',tmp/'tagged.mp4')
        film=DEST/'lesson.mp4'
        media('-i',tmp/'tagged.mp4','-f','s16le','-ar',str(RATE),'-ac','1','-i',tmp/'audio.raw',
              '-c:v','copy','-c:a','aac','-b:a','144k','-movflags','+faststart+write_colr',film)
    probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',film]))
    v,a=probe['streams']
    check((v['width'],v['height'],v['nb_frames'],v['avg_frame_rate'],v['color_space'],v['color_transfer'])==
          (1920,1080,str(report['frames']),'60/1','bt709','iec61966-2-1'),'video')
    check(a['codec_name']=='aac' and abs(float(a['duration'])-report['frames']/60)<.01,'audio')
    decoded=audio(film)
    check(max(map(abs,decoded))<32767,'audio clipping')
    stamps=subprocess.check_output(['ffprobe','-v','error','-select_streams','v','-show_entries','frame=pts_time',
                                     '-of','json',film])
    pts=json.loads(stamps)['frames']
    check(len(pts)==report['frames'] and all(abs(float(p['pts_time'])-i/60)<1e-5 for i,p in enumerate(pts)),'PTS')
    report.update(stats=stats,source=str(folder.relative_to(ROOT)),bps=int(v['bit_rate']),bytes=film.stat().st_size,
                  duration=float(v['duration']),audioPeakDB=20*math.log10(max(map(abs,decoded))/32768),
                  sha256=digest(film.read_bytes()))
    print(report)
    (DEST/'validation.json').write_text(json.dumps(report,indent=2)+'\n')

if __name__=='__main__':
    main(Path(sys.argv[1]).resolve())

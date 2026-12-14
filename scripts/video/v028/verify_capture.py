"""Verify saved SceneKit projections, W4 edit timing, and actual encoded frames."""
from pathlib import Path
import sys, json, math, subprocess, tempfile
from readthrough import OUT, BASE, check, digest, SOURCES

SELECTION={'M-B':'09.05','R60-A':'08.02','R60-B':'08.04','N-B':'08.10'}
load=lambda p:json.loads(p.read_bytes())

def normalize(v):
    return [x/math.hypot(*v) for x in v]

def diff(a,b):
    return [x-y for x,y in zip(a,b,strict=True)]

def cross(a,b):
    x,y,z=a
    i,j,k=b
    return [y*k-z*j,z*i-x*k,x*j-y*i]

def dot(a,b):
    return sum(x*y for x,y in zip(a,b,strict=True))

def project(camera,point):
    fwd=normalize(diff(camera['focus'],camera['eye']))
    right=normalize(cross(fwd,camera['up']))
    up=cross(right,fwd)
    v=diff(point,camera['eye'])
    pixels=540/(camera['scale'] if camera['ortho'] else
                math.tan(math.radians(camera['fov']/2))*dot(fwd,v))
    return [960+pixels*dot(right,v),540-pixels*dot(up,v)]

def verify_geometry(m,r,side,shot):
    s=r[side]
    u=normalize(s['shaft'])
    check(math.dist(m['shaft'],s['shaft'])<1e-6 and
          math.dist(normalize(diff(m['direction'],r['C'])),u)<1e-6,'shaft')
    check(math.dist(m['impact'][::2],s['impact'])<1e-6 and abs(m['time']-s['time'])<1e-7,'impact')
    check(abs(m['duration']-r['frames'+side]['duration'])<1e-6,'duration')
    for name in ('eye','third'):
        rig=m['views'][name]
        h,d,fov=(.18,.90,26) if name=='eye' else (1.1,1.65,44)
        expected=[r['C'][0]-d*u[0],m['bed']+h,r['C'][1]-d*u[1]]
        check(math.dist(rig['eye'],expected)<1e-6 and rig['fov']==fov and not rig['ortho'],name+' eye')
        check(math.dist(normalize(diff(rig['focus'],rig['eye'])[::2]),u)<1e-6,name+' yaw')
    errors=[]
    stills=m['stills']
    for k,frame in stills.items():
        rig=m['views'][frame['rig']]
        for key,pt in frame['world'].items():
            px=frame['pixels'][key]
            expected=project(rig,pt)
            errors.append(math.dist(px[:2],expected))
            if k in ('start','eye','third','contact','layout') and key in ('cue','object','impact','G') or (
                    k=='tip' and key in ('contact','tip','cue')):
                check(0<px[0]<1920 and 0<px[1]<1080 and 0<px[2]<1,k+' '+key+' clipped')
    check(max(errors)<.1,f'projection error {max(errors)}')
    check(stills['before']['t']<m['time']==stills['contact']['t']<stills['after']['t'],'order')
    check(abs(stills['middle']['t']*2-m['duration'])<1e-6 and stills['end']['t']==m['duration'],'endpoints')
    for name in ('impact','contact'):
        check(math.dist(stills[name]['world']['cue'],m['impact'])<1e-6,'impact position')
    c=stills['tip']['world']['cue']
    check(abs(math.dist(c,m['strike'])-.028575)<1e-6,'contact radius')
    sideOffset=dot(diff(m['strike'],c)[::2],[-u[1],u[0]])
    spin=int(r['id'].split('_')[4])/100
    check(abs(sideOffset+.028575*spin)<1e-6,'signed contact')
    check(math.dist(normalize(m['initial']),normalize(s['v0']))<1e-6,'launch')
    selected=next(q for q in shot['playback'] if q['side']==side)
    check(m['launch']==selected['launch'] and m['shot']==shot['id'],'W4 sync')
    frames=m['frames']
    check((frames[0]['frame'],frames[-1]['frame']+1) in
          [(shot['start'],shot['end']),(m['launch']-18,m['launch']+42)],'frame range')
    for i,f in enumerate(frames):
        check(f['frame']==frames[0]['frame']+i and abs(f['time']-(f['frame']-m['launch'])/60)<1e-6,'time')
        if f['time']<=0:
            check(math.dist(f['cue'],c)<1e-6,'early motion')
    check(math.dist(frames[m['launch']+1-frames[0]['frame']]['cue'],c)>.01,'no launch')
    return dict(maxProjectionErrorPx=max(errors),lateralContactMm=1000*sideOffset,stillCount=len(stills))

def tag(source,dest):
    # This simulator's VideoWriter yields untagged limited-range AVC from sRGB snapshots.
    # Set VUI and container descriptions without touching slice data. Verify every YUV frame.
    subprocess.run(['ffmpeg','-v','error','-y','-i',source,'-c','copy','-bsf:v',
        'h264_metadata=colour_primaries=1:transfer_characteristics=13:matrix_coefficients=1:video_full_range_flag=0',
        '-movflags','+faststart+write_colr','-colorspace','bt709','-color_trc','iec61966-2-1',
        '-color_primaries','bt709',dest],check=True)
    def hashes(path):
        return subprocess.check_output(['ffmpeg','-xerror','-v','error','-i',path,'-map','0:v',
            '-pix_fmt','yuv420p','-f','framehash','-hash','sha256','-'])
    before,after=hashes(source),hashes(dest)
    check(before==after,'decoded frame data or timestamps changed')
    return digest(after)

def decode(folder,m,movie):
    raw=subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',movie])
    tracks=json.loads(raw)['streams']
    check(len(tracks)==1,'unexpected tracks')
    stream=tracks[0]
    check([stream[k] for k in ('color_range','color_space','color_transfer','color_primaries')]==
          ['tv','bt709','iec61966-2-1','bt709'],'color metadata')
    n=len(m['frames'])
    check([stream[k] for k in ('width','height','codec_name','avg_frame_rate','nb_frames')]==
          [1920,1080,'h264','60/1',str(n)],'movie')
    check(abs(float(stream['duration'])-n/60)<.001,'movie duration')
    cmd=['ffmpeg','-v','error','-xerror','-i',movie]
    subprocess.run(cmd+['-f','null','-'],check=True)
    stats=[]
    for path in sorted(folder.glob('frame-*.png')):
        idx=int(path.stem.split('-')[-1])-m['frames'][0]['frame']
        sel='select=eq(n\\,'+str(idx)+')'
        pix=['-frames:v','1','-pix_fmt','gray','-f','rawvideo','-']
        a=subprocess.check_output(cmd+['-vf',sel+',format=rgb24,scale=320:180']+pix)
        b=subprocess.check_output(['ffmpeg','-v','error','-i',path,'-vf','format=rgb24,scale=320:180']+pix)
        check(len(a)==len(b)==320*180 and max(a)-min(a)>100,'screen')
        err=[abs(x-y) for x,y in zip(a,b)]
        mae=sum(err)/len(err)
        bg=[v for i,v in enumerate(err) if i%320<20 or i%320>=300]
        check(mae<5 and sum(bg)/len(bg)<5,'encoder mismatch')
        stats.append([idx,mae,sum(bg)/len(bg)])
    check(len(stats)==3,'encoded controls')
    return dict(frames=n,bps=int(stream['bit_rate']),sha256=digest(movie.read_bytes()),mae=stats)

def verify(e,export=None):
    check(digest((e/'replay.json').read_bytes())==SOURCES['w3/replay.json'],'W3 identity')
    edit=load(e/'timeline.json')
    if (e/'timeline.json').read_bytes()!=(OUT/'timeline.json').read_bytes():
        # Only the archived pre-v1.7 W5 calibration may reference the prior storyboard.
        check(e.parent.name=='3eac4caa039a47db86734cf27e343c26' and
              digest((e/'timeline.json').read_bytes())=='bd883e1f437d8290fe5dac3feba81ccff1d2657a2a1a3970265f9e2c387f248c',
              'W4 identity')
        def physical_inputs(path):
            model=load(path)
            for chapter in model['chapters']:
                for shot in chapter['shots']:
                    del shot['visual']
                    if shot['id']=='10.05':
                        # The 3D exercise replaced the 2D exercise in the outro only.
                        del shot['refs']
                        for line in shot['lines']:
                            del line['refs'],line['text']
            return model
        check(physical_inputs(e/'timeline.json')==physical_inputs(OUT/'timeline.json'),'W4 replay drift')
    shots={s['id']:s for c in edit['chapters'] for s in c['shots']}
    rows={r['id']:r for r in load(e/'replay.json')['cases']}
    stats={}
    for key,code in SELECTION.items():
        alias,side=key.split('-')
        folder=e/key
        m=load(folder/'capture.json')
        check(m['id']==edit['cases'][alias]['id'] and m['side']==side,key+' ID')
        r=rows[m['id']]
        stats[key]=verify_geometry(m,r,side,shots[code])
        check(all((folder/(k+'.png')).stat().st_size>0 for k in m['stills']),'missing still')
        if alias=='R60':
            try:
                verify_geometry(dict(m,shaft=normalize(m['initial'])),r,side,shots[code])
            except ValueError as err:
                check(str(err)=='shaft','wrong failure')
                stats[key]['pathAsShaftRejected']=True
            else:
                raise ValueError('accepted squirted launch as cue direction')
        with tempfile.TemporaryDirectory() as scratch:
            target=(export/key) if export else Path(scratch)
            target.mkdir(exist_ok=True,parents=True)
            movie=target/'motion.mp4'
            stats[key]['frameHashesSHA256']=tag(folder/'motion.mp4',movie)
            stats[key].update(decode(folder,m,movie))
    print(json.dumps(stats,indent=2))
    return stats

if __name__=='__main__':
    print('checked',len(verify(Path(sys.argv[1]))),'native clips')

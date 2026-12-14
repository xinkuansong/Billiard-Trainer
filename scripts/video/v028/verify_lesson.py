"""Check final encoded frames against native captures, and reject top-down camera substitutions."""
import json
import math
from assemble_lesson import (DEST, ROOT, KEYS, audit, load, check, check_camera, digest,
                             OUT, media, audio, sound_and_text)

def main():
    report=load(DEST/'validation.json')
    movie=DEST/'lesson.mp4'
    check(digest(movie.read_bytes())==report['sha256'],'movie digest')
    src=ROOT/report['source']
    edit=load(src/'timeline.json')
    latest=load(OUT/'timeline.json')
    check(edit['chapters'][:8]==latest['chapters'][:8],'sampled chapters')
    raw={r['id']:r for r in load(src/'replay.json')['cases']}
    frames=[]
    samples={}
    spans=[]
    for key in KEYS:
        m=load(src/key/'lesson.json')
        check(audit(src,key,m,raw[m['id']],edit)==report['stats'][key],key)
        spans+=m['spans']
        for f in m['frames']:
            png=src/key/("still-%d.png"%f['frame'])
            if png.is_file():
                samples[len(frames)]=png
            frames.append(f)
    check(len(samples)==36 and len(frames)==report['frames'],'sample count')
    start=next(f for f in frames if f['rig']=='descent')
    for bad,reason in [(dict(start,ortho=True),'perspective'),
                       (dict(start,focus=[start['eye'][0],.8,start['eye'][2]]),'nonvertical'),
                       (dict(start,eye=[start['eye'][0],start['eye'][1],start['eye'][2]+.1]),'off-axis')]:
        try:
            check_camera(bad,raw[m['id']]['A']['shaft'],start['cue'][::2])
        except ValueError as err:
            check(str(err)==reason,'unexpected guard')
        else:
            raise AssertionError('unsafe camera accepted')
    path=[f for f in frames if f['rig']=='descent']
    check(len(path)==600 and all(0<=a['eye'][1]-b['eye'][1]<.006 for a,b in zip(path,path[1:])),'descent')
    sel='+'.join(f'eq(n\\,{i})' for i in samples)
    opts=['-pix_fmt','gray','-f','rawvideo','-']
    rgb='format=rgb24,scale=320:180'
    compressed=media('-i',movie,'-vf','select='+sel+','+rgb,'-fps_mode','passthrough',*opts)
    n=320*180
    check(len(compressed)==n*len(samples),'decode')
    errors=[]
    for i,png in enumerate(samples.values()):
        orig=media('-i',png,'-vf',rgb,*opts)
        mae=sum(abs(a-b) for a,b in zip(orig,compressed[n*i:n*(i+1)],strict=True))/n
        check(mae<5,'frame mismatch '+str(png))
        errors.append(mae)
    waveform=audio(movie)
    original,mix=sound_and_text(latest,spans)
    check(mix['frames']==report['frames'] and mix['captions']==report['captions'],'edit')
    corr=sum(a*b for a,b in zip(waveform,original))/math.sqrt(sum(a*a for a in waveform)*sum(b*b for b in original))
    check(corr>.97,'audio sync')
    summary=dict(keyframes=list(samples),maxMAE=max(errors),audioCorrelation=corr,negativeControls=3,
                 descentFrames=len(path),sha256=report['sha256'])
    print(summary)
    (DEST/'check.json').write_text(json.dumps(summary,indent=2)+'\n')

if __name__=='__main__':
    main()

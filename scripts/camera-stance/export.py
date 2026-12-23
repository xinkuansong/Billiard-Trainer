"""Label raw iPhone recordings at normal speed. Run after Titles.swift."""
import json, subprocess, sys
from pathlib import Path
out = Path(sys.argv[1]).resolve()
def run(*args):
    subprocess.run(['ffmpeg','-loglevel','error','-y',*args],check=True,cwd=out)

def info(name):
    return json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries',
        'stream=width,height,avg_frame_rate,nb_frames,duration,bit_rate:stream_tags=rotate:stream_side_data=rotation',
        '-of','json',name],cwd=out))['streams'][0]

codec = ['-c:v','libx264','-preset','fast','-crf','15','-pix_fmt','yuv420p','-movflags','+faststart','-an']
report = {}
for key in 'OABC':
    report[key+'.mov'] = info(key+'.mov')
    # Native timestamps are the clock. fps duplicates static frames in VFR simctl output.
    graph = ('[0:v]scale=1920:-2:flags=lanczos,setsar=1,fps=60,tpad=stop_mode=clone:stop_duration=0.6[phone];'
             '[1:v]scale=968:120,pad=1920:120:(ow-iw)/2:0:color=0x0b1c1f,setsar=1[bar];'
             '[bar][phone]vstack=shortest=1,format=yuv420p[v]')
    run('-i',key+'.mov','-loop','1','-framerate','60','-i',key+'.png',
        '-filter_complex',graph,'-map','[v]',*codec,key+'.mp4')
    report[key+'.mp4'] = info(key+'.mp4')

(out/'clips.txt').write_text(''.join("file '"+k+".mp4'\n" for k in 'OABC'))
run('-f','concat','-safe','0','-i','clips.txt','-c','copy','-movflags','+faststart','compare.mp4')
report['compare.mp4'] = info('compare.mp4')
(out/'probe.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))

# Parallel view, retaining the full duration of the slowest take.
inputs = [x for k in 'OABC' for x in ['-i', k+'.mp4']]
filters = ''.join(f'[{i}:v]scale=960:502[v{i}];' for i in range(4))
filters += '[v0][v1][v2][v3]xstack=inputs=4:layout=0_0|w0_0|0_h0|w0_h0[grid]'
run(*inputs,'-filter_complex',filters,'-map','[grid]',*codec,'grid.mp4')
report['grid.mp4'] = info('grid.mp4')
(out/'probe.json').write_text(json.dumps(report,indent=2))

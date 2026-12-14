#!/bin/bash
# W5 inspection only: first-impact stills for two seconds, then launch-aligned real time.
set -euo pipefail
p=tasks/video-v028/w5
tmp=$(mktemp -d)
read -r delta speed < <(python3 - <<'PYBLOCK'
import json,math
from pathlib import Path
base=Path("tasks/video-v028/w5")
a,b=[json.loads((base/("R60-"+k)/"capture.json").read_bytes()) for k in "AB"]
if a['id']!=b['id'] or a["id"]!="60_30_100_20_-30_0" or [len(r['frames']) for r in (a,b)]!=[480,300] or any(r['launch']-r['frames'][0]['frame']!=18 for r in (a,b)):
    raise ValueError("Expected complete W4 right-spin inspection clips with matching launch")
angle=lambda r:math.atan2(*r['shaft'][::-1])
print(f"{math.degrees(angle(b)-angle(a)):.2f}",int(a['id'].split('_')[3])//10)
PYBLOCK
)
swift scripts/video/v028/comparison.swift "$tmp" "$delta" "$speed"
for tag in freeze live; do
    if [[ $tag == freeze ]]; then
        a=(-loop 1 -framerate 60 -i "$p/R60-A/contact.png" -loop 1 -framerate 60 -i "$p/R60-B/contact.png")
    else
        a=(-i "$p/R60-A/motion.mp4" -i "$p/R60-B/motion.mp4")
    fi
    frames=480
    if [[ $tag == freeze ]]; then frames=120; fi
    ffmpeg -loglevel error -y -loop 1 -framerate 60 -i "$tmp/$tag.png" "${a[@]}" \
        -filter_complex "[0:v]scale=1080:1920:out_color_matrix=bt709,format=yuv420p[bg];[1:v]scale=992:558:flags=lanczos:out_color_matrix=bt709[top];[2:v]scale=992:558:flags=lanczos:out_color_matrix=bt709[low];[bg][top]overlay=44:280[first];[first][low]overlay=44:984:repeatlast=1" \
        -an -frames:v "$frames" -pix_fmt yuv420p -c:v libx264 -preset fast -crf 15 -colorspace bt709 -color_primaries bt709 -color_trc iec61966-2-1 "$tmp/$tag.mp4"
done
printf "file 'freeze.mp4'\nfile 'live.mp4'\n" > "$tmp/sequence.txt"
ffmpeg -v error -y -f concat -i "$tmp/sequence.txt" -c copy -movflags +faststart "$p/right-comparison.mp4"
python3 - "$p/right-comparison.mp4" <<'PY'
import json,subprocess,sys
probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-count_frames','-show_streams','-of','json',sys.argv[1]]))
track,=probe['streams']
if (track['width'],track['height'],track['avg_frame_rate'],track['nb_read_frames'],float(track['duration']))!=(1080,1920,'60/1','600',10.0):
    sys.exit('Invalid comparison render')
print('Comparison verified, 600 frames at',track['bit_rate'],'bps')
PY
rm "$tmp"/{freeze,live}.{mp4,png} "$tmp/sequence.txt"
rmdir "$tmp"

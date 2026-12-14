"""Archive a verified local W5 run as an offline gallery."""
import json
from pathlib import Path
from shutil import copyfile
import sys, subprocess
from verify_capture import BASE, SELECTION, load, verify, check, digest

def write(e,dest):
    summary=load(e/'summary.json')
    check(summary['result']=='Passed' and summary['totalTestCount']==summary['passedTests']==1,'native test')
    stats=verify(e,dest)
    gallery={}
    dest.mkdir(exist_ok=True,parents=True)
    for key in SELECTION:
        out=dest/key
        out.mkdir(exist_ok=True)
        info=load(e/key/'capture.json')
        result=next(r[info['side']] for r in load(e/'replay.json')['cases'] if r['id']==info['id'])
        caption='白球落袋' if result['scratch'] else '直进' if result['direct'] else '未进'
        gallery[key]=dict(times={k:v['t'] for k,v in info['stills'].items()},result=caption,frames=len(info['frames']))
        for name in ['capture.json']+[k+'.png' for k in info['stills']]:
            copyfile(e/key/name,out/name)
            check((e/key/name).read_bytes()==(out/name).read_bytes(),name)
    for name in ('sources.sha256','summary.json','toolchain.txt','revision.txt','device.txt'):
        copyfile(e/name,dest/name)
    template=Path(__file__).with_name('capture.template.html').read_text()
    (dest/'review.html').write_text(template.replace('__CAPTURE__',json.dumps(gallery,ensure_ascii=False)))
    subprocess.run(['bash','scripts/video/v028/compare-w5.sh'],check=True)
    record=dict(run=e.parent.name,clips=stats,
                hashes={str(p.relative_to(dest)):digest(p.read_bytes()) for p in sorted(dest.rglob('*'))
                        if p.is_file() and p.name!='validation.json'})
    (dest/'validation.json').write_text(json.dumps(record,indent=2)+'\n')

if __name__=='__main__':
    write(Path(sys.argv[1]),BASE/'w5')

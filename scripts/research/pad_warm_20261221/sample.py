"""Run one or more fresh processes against the side-by-side PadWarm test build."""
import argparse
import json
from pathlib import Path
import subprocess
import time
import uuid

BUNDLE = 'com.youbilliards.cuephys.padwarm'
OPTIONS = {'A':('base',2000),'B':('fast',2000),'C':('fast',2500),'D':('fast',3000),
           'E':('base',2500),'F':('base',3000)}

def trial(device, folder, route, key):
    mode, duration = OPTIONS[key]
    token = uuid.uuid4().hex[:12]
    dest = folder / f'{route}-{key}-{token}'
    dest.mkdir(parents=True)
    config = dict(PAD_MODE=mode, PAD_DURATION=str(duration), PAD_ROUTE=route, PAD_ID=token)
    def run(*args):
        with (dest/'device.log').open('a') as log:
            return subprocess.run(['xcrun','devicectl','device',*args,'--device',device,'--timeout','25'],
                                  stdout=log, stderr=subprocess.STDOUT,timeout=40)
    # Options must precede the app for launch, which forwards remaining args.
    with (dest/'device.log').open('w') as log:
        subprocess.run(['xcrun','devicectl','device','process','launch','--device',device,
                        '--terminate-existing','--timeout','25','--json-output',str(dest/'launch.json'),
                        '--environment-variables',json.dumps(config),BUNDLE,'--',
                        '-firstRun.profileFlow.v1','completed','-v50.inMemoryStore','-freeLayout.ephemeral'],
                       stdout=log,stderr=subprocess.STDOUT,check=True,timeout=40)
    process=json.loads((dest/'launch.json').read_text())['result']['process']
    for delay in (6, 2, 3):
        time.sleep(delay)
        output=dest/f'read-{delay}.json'
        result=run('copy','from','--domain-type','appDataContainer','--domain-identifier',BUNDLE,
                   '--source','Documents/PadWarm.json','--destination',str(output))
        if result.returncode: continue
        row=json.loads(output.read_text())
        if row['id']!=token: continue
        assert (row['mode'],row['duration'],row['route'],row['pid'])==(mode,duration,route,process['processIdentifier']),row
        print(route,key,token,json.dumps(row),flush=True)
        t=row['events']
        assert t['welcome'] <= t['dismiss'] <= t['home'] <= t['action'] <= t['setup'] <= t['configured'] <= t['frame'] <= t['ready']
        assert t['dismiss']-t['welcome'] >= duration-1
        assert t['warm'] < t['action'] and 'warmEnd' in t
        (dest/'valid.json').write_text(json.dumps(row,indent=2))
        if row['thermal']>=2: raise RuntimeError('Elevated thermal state; stop sampling')
        return
    raise RuntimeError(f'Missing matching sample at {dest}')

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('device')
    p.add_argument('output',type=Path)
    p.add_argument('route',choices=['daily','composer'])
    p.add_argument('order')
    args=p.parse_args()
    for variant in args.order:
        trial(args.device,args.output,args.route,variant)

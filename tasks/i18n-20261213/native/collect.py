"""Check exported xcresult attachments, labeling copies by test and role."""
from pathlib import Path
import json,sys,subprocess,shutil
base=Path(__file__).resolve().parent
output=base.parents[2]/'output'
dest=output/'i18n-20261213/native'
expected=dict(testProgress='home-cn choose-cn home-en set-en shot4-en readout-en shot4-tw set-tw set-cn review-cn history-en',
              testReading='home-tw warm-en large-en',testTablet='portrait-tw landscape-en portrait-cn')
for arg in sys.argv[1:]:
    run,role=arg.split('/')
    e=output/'local-test-runs'/run/'evidence'/role
    d=dest/run/role
    d.mkdir(parents=True,exist_ok=True)
    summary=json.loads((e/'summary.json').read_text())
    tests=['testTablet'] if 'pad' in role else ['testReading','testProgress'] if 'compact' in role else ['testReading']
    assert summary['passedTests']==len(tests) and summary['failedTests']==0 and summary['totalTestCount']==len(tests),summary
    files={}
    for group in json.loads((e/'shots/manifest.json').read_text()):
        for item in group['attachments']:
            name=item['suggestedHumanReadableName']
            for test in tests:
                if test+'()' not in group['testIdentifier']: continue
                for key in expected[test].split():
                    if name.startswith(key+'_') or name==key+'.png':
                        assert key not in files
                        files[key]=e/'shots'/item['exportedFileName']
    assert set(files)==set(' '.join(expected[t] for t in tests).split()),list(files)
    originals=[]
    for key,f in files.items():
        img=d/(key+'.png')
        assert f.read_bytes().startswith(b'\x89PNG')
        shutil.copyfile(f,img)
        originals.append(img)
        subprocess.run(['sips','-Z','680',img,'--out',d/(key+'.small.png')],check=True,stdout=subprocess.DEVNULL)
    result=subprocess.check_output(['xcrun','swift',base/'inspect.swift',*originals],text=True)
    (d/'shots.txt').write_text(result)
    print(d,result)

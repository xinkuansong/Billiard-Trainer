from pathlib import Path
import json,shutil,subprocess,sys,hashlib,struct
root=Path(__file__).resolve().parent
name=sys.argv[1];raw=root/(name+'-raw'); work=root/(name+'-work.xcresult'); images=root/(name+'-images'); review=root/(name+'-review')
if work.exists() or images.exists() or review.exists(): raise RuntimeError('Refusing to overwrite evidence analysis')
shutil.copytree(raw/'evidence/tests.xcresult',work)
with (root/(name+'-summary.json')).open('w') as out: subprocess.run(['xcrun','xcresulttool','get','test-results','summary','--path',str(work)],stdout=out,check=True)
with (root/(name+'-export.log')).open('w') as out: subprocess.run(['xcrun','xcresulttool','export','attachments','--path',str(work),'--output-path',str(images)],stdout=out,stderr=subprocess.STDOUT,check=True)
review.mkdir(); audit=[]; geometry=[]
for group in json.loads((images/'manifest.json').read_text()):
    for a in group['attachments']:
        stem=a['suggestedHumanReadableName'].split('_0_')[0]
        src=images/a['exportedFileName']
        if not stem.startswith(('separation-','twoBall-','threeBall-','multiBall-','accuracy-','kBall-','kick-','bank-','defense-','angleTraining-','aimPointTraining-')): continue
        if 'Portrait' in group['testIdentifier']: stem='portrait-'+stem
        dest=review/(stem+src.suffix);shutil.copy2(src,dest)
        if src.suffix=='.png':
            data=src.read_bytes();assert data[:8]==b'\x89PNG\r\n\x1a\n';w,h=struct.unpack('>II',data[16:24]);assert w>100 and h>100
            audit.append({'file':str(dest.relative_to(root)),'test':group['testIdentifier'],'bytes':len(data),'width':w,'height':h,'sha256':hashlib.sha256(data).hexdigest()})
        if src.suffix=='.json':
            d=json.loads(src.read_text());geometry.append({'file':str(dest.relative_to(root)),'viewport':d.get('displayedViewport'),'readable':d.get('readableViewport'),'zoom':d.get('topDownZoom'),'rendererID':d.get('rendererID'),'cameraMode':d.get('cameraMode')})
for state in ['fit','zoom','reset','3d','returned']:
    paths=sorted(review.glob('*-'+state+'.png'))
    if not paths: continue
    contact=root/(name+'-'+state+'.png'); subprocess.run(['swift',str(root/'contact.swift'),str(contact),*map(str,paths)],check=True)
    subprocess.run(['sips','-Z','1680',str(contact),'--out',str(root/(name+'-'+state+'-small.png'))],stdout=subprocess.DEVNULL,check=True)
(root/(name+'-image-audit.json')).write_text(json.dumps(audit,indent=2));(root/(name+'-geometry.json')).write_text(json.dumps(geometry,indent=2))
summary=json.loads((root/(name+'-summary.json')).read_text());print({k:summary.get(k) for k in ['totalTestCount','passedTests','failedTests','skippedTests']});print('screenshots',len(audit),'geometry',len(geometry))

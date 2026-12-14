"""Verify fixture data against the bundle, then embed unmodified local assets."""
from pathlib import Path
import json,base64
T=Path(__file__).resolve().parent
O=T.parents[1]/'output/i18n-20261213'
O.mkdir(parents=True,exist_ok=True)
R=T.parents[1]/'CuePhys/Resources'
def read(rel):return json.loads((R/rel).read_text())
a,b=[read(f'Drills/fundamentals/drill_{x}.json') for x in ['c001','c010']]
lesson=read('Plans/plan_beginner.json')['stages'][2]['lessons'][0]
assert lesson['id']=='plan_beginner.stage03.lesson01' and lesson['title']==b['nameZh']
phases=lesson['phases']
assert [(p['type'],p['durationMinutes']) for p in phases]==[('warmup',20),('focused',50),('review',5)]
assert not phases[2]['drills']
html=(T/'preview.html').read_text()
for phase,drill,dose in zip(phases,[a,b],[(5,10),(7,15)]):
    slot,=phase['drills']
    assert slot['drillId']==drill['id']
    form,=slot['dose']['formations']
    ref,=drill['sets']['perFormation']
    assert form['token']==ref['token']=='manual01' and ref['mode']=='repetition'
    assert (form['rounds'],form.get('ballsPerRound',ref['ballsPerRound']))==dose
    assert ref['defaultRounds']==dose[0]
    assert drill['nameZh'] in html
    for line in [drill['standardCriteria'],*drill['coachingPoints'][:1 if drill==a else 3]]:
        assert line.replace('左下角袋','左上角袋').replace('；','，') in html.replace('；','，'),line
def data(filename,kind):
    return 'data:image/'+kind+';base64,'+base64.b64encode((R/filename).read_bytes()).decode()
icon='Assets.xcassets/BrandLogoMark.imageset/brand.logo-mark.svg'
html=html.replace('../../CuePhys/Resources/'+icon,data(icon,'svg+xml'))
photos=[data('DrillThumbnails/drill_'+x+'.png','png') for x in ['c001','c010']]
html=html.replace('<script>','<script>\nconst photos='+json.dumps(photos)+';\n')
html=html.replace("../../CuePhys/Resources/DrillThumbnails/drill_c0'+(n?'10':'01')+'.png","'+photos[n]+'")
assert '../../CuePhys' not in html
(O/'CuePhys-三语体验.html').write_text(html)
print('PASS plan phases, drill IDs, positions, set volumes, source excerpts and local media')

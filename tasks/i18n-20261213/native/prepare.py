"""Stage the lab outside the product tree. Never modify the production bundle."""
from pathlib import Path
import sys, shutil, json, re, ast, hashlib, subprocess
src=Path(__file__).resolve().parent
root=src.parents[2]
r=root/'CuePhys/Resources'
out=Path(sys.argv[1]).resolve()
out.mkdir(parents=True,exist_ok=False)
for name in ['App','Tests']:shutil.copytree(src/name,out/name)
shutil.copy2(src/'project.yml',out)
assets=out/'Resources'
colors=assets/'Colors.xcassets'
colors.mkdir(parents=True)
colors.joinpath('Contents.json').write_text('{"info":{"author":"xcode","version":1}}')
shutil.copytree(r/'Assets.xcassets/AppIcon.appiconset',colors/'AppIcon.appiconset')
for key in ['btBG','btBGSecondary','btPrimary','btPrimaryMuted','btText','btTextSecondary','btAccent']:
    shutil.copytree(r/'Assets.xcassets'/(key+'.colorset'),colors/(key+'.colorset'))
shutil.copy2(root/'CuePhys/Core/DesignSystem/Spacing.swift',out/'App')
def load(p):return json.loads(p.read_text())
base=r/'Drills/fundamentals'
a,b=[load(base/(s+'.json')) for s in ['drill_c001','drill_c010']]
lesson=load(r/'Plans/plan_beginner.json')['stages'][2]['lessons'][0]
assert lesson['id']=='plan_beginner.stage03.lesson01'
assert [p['durationMinutes'] for p in lesson['phases']]==[20,50,5]
for phase,d,expected in zip(lesson['phases'],[a,b],[(5,10),(7,15)]):
    slot,=phase['drills']
    form,=slot['dose']['formations']
    item,=d['sets']['perFormation']
    assert d['id']==slot['drillId'] and item['token']==form['token']=='manual01'
    assert (form['rounds'],form.get('ballsPerRound',item['ballsPerRound']))==expected
    shutil.copy2(r/'DrillThumbnails'/(d['id']+'.png'),assets)
boards,=(r/'DrillBoards').glob('drill_c010__manual01*.json')
assert boards.read_bytes()==(root/'content/position_play/sequences'/boards.name).read_bytes()
sections=b['tutorial']['sections']
steps=load(boards)['steps']
assert len(steps)==7 and len(sections)==11
for i,s in enumerate(steps):
    part=sections[2+i]
    assert s['shot']['pocket']=='topLeft' and s['shot']['targetKey']=='_8'
    assert part['image']==f'drill_c010_s{i+1:02}' and all(v==s['shot'][k] for k,v in part['params'].items())
    assert f"{s['analysis']['aim']['aimAngleDegrees']:.1f}°" in part['caption']
for section in sections:
    if 'image' not in section:continue
    source=r/'TutorialFigures'/(section['image']+'.heic')
    size=subprocess.check_output(['sips','-g','pixelWidth','-g','pixelHeight',source],text=True)
    dims=dict(re.findall(r'(pixelWidth|pixelHeight): (\d+)',size))
    assert dims=={'pixelWidth':'1440','pixelHeight':'2720' if section.get('params') else '2560'},source
    shutil.copy2(source,assets)
shutil.copy2(base/'drill_c010.json',assets)
shutil.copy2(src/'Guide.json',assets)
words={}
for k,v in re.findall(r"(\w+):(\['[^\]]+'\])",(src.parent/'preview.html').read_text().split('const text={')[1].split('const qs=')[0]):
    words[k]=ast.literal_eval(v)
assert words['lesson'][0]==b['nameZh'] and words['warm'][0]==a['nameZh']
assert words['goal1'][0]==b['standardCriteria'].replace('左下角袋','左上角袋')
words.update(load(src/'UI.json'))
assert all(len(v)==3 and all(v) for v in words.values())
catalog={'sourceLanguage':'zh-Hans','version':'1.0','strings':{k:{'extractionState':'manual','localizations':{lang:{'stringUnit':{'state':'translated','value':value}} for lang,value in zip(['zh-Hans','zh-Hant','en'],vals)}} for k,vals in words.items()}}
(assets/'Localizable.xcstrings').write_text(json.dumps(catalog,ensure_ascii=False,indent=2))
print('UI keys',len(words),'guide sections',len(sections))
for p in sorted(out.rglob('*')):
    if p.is_file():print(hashlib.sha256(p.read_bytes()).hexdigest(),p.relative_to(out))
subprocess.run(['xcodegen','generate'],cwd=out,check=True)

from pathlib import Path
import json,sys,subprocess,shutil,re
n=Path(__file__).resolve().parent
o=n.parents[2]/'output/i18n-20261213/real'
e=Path((o/'paths').read_text().splitlines()[1])
tag,lang=sys.argv[1:3]
src=e/tag/'shots'
out=o/lang
out.mkdir(parents=True,exist_ok=True)
for group in json.loads((src/'manifest.json').read_text()):
    for item in group['attachments']:
        m=re.match(r'(page|tree)-([a-z]+)[_.]',item['suggestedHumanReadableName'])
        if not m:continue
        key=m[2]
        if len(sys.argv)>3 and key not in sys.argv[3:]:continue
        ext='.png' if m[1]=='page' else '.txt'
        f=out/(key+ext)
        shutil.copyfile(src/item['exportedFileName'],f)
        if ext=='.png':
            print(key,end=' ')
            (out/(key+'.source')).write_text(tag+' '+group['testIdentifier']+' '+item['exportedFileName']+'\n')
            subprocess.run(['sips','-Z','480',f,'--out',out/(key+'.small.png')],check=True,stdout=subprocess.DEVNULL)
print()

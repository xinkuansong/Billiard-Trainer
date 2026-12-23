"""Check selected-title screen bounds against the captured tab bar. Does not replace visual review."""
from hashlib import sha256
import json
from pathlib import Path
import re
import sys

labels = {'zh-Hans':'球台角度练习 · 旧版 · 辅助状态未知',
          'zh-Hant':'球檯角度練習 · 舊版 · 未記錄是否使用輔助',
          'en':'Table angle practice · Legacy scoring · Assistance unknown'}

def bounds(lines, expr):
    row, = [line.strip() for line in lines if re.match(expr,line.strip())]
    match = re.search(r'\{\{([-\d.]+), ([-\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}',row)
    assert match, row
    x,y,w,h=map(float,match.groups())
    return x,y,x+w,y+h

def read_frame(folder, frames, name):
    frame, = [a for a in frames if a['name']==name]
    raw = (folder/'all'/frame['fn']).read_bytes()
    assert sha256(raw).hexdigest()==frame['sha']
    return raw

def measure(folder):
    frames = json.loads((folder/'frames.json').read_text())
    result = {}
    for lang,title in labels.items():
        name='language-cohort-selected-'+lang
        assert read_frame(folder,frames,name).startswith(b'\x89PNG')
        tree=read_frame(folder,frames,name+'-tree').decode().splitlines()
        left,top,right,bottom=bounds(tree,r"Button, .*identifier: 'history.trainingCohort'")
        x1,y1,x2,y2=bounds(tree,r'TabBar, ')
        assert any(title in l for l in tree)
        assert x1<=left<right<=x2
        result[lang] = max(0,min(bottom,y2)-max(top,y1))
        print(folder.name,lang,'selected',top,bottom,'tab bar',y1,y2,'overlap',result[lang])
    return result

base=Path('output/product-handbook/resolution/w572')
assert set(measure(base/'review-zdiv').values())=={36.0}
if len(sys.argv)>1:
    assert set(measure(Path(sys.argv[1])).values())=={0.0}
    print('No overlap at capture time. Check the rendered titles manually.')

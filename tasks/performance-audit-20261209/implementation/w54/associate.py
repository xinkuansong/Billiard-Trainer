"""Run the W51 matching logic with the physical gesture bounds. Retain app receipts and unresolved cases."""
from pathlib import Path
import sys
h=Path(__file__).resolve().parent
p=h.parent/'w51'
def edit(s,x,y):
    assert s.count(x)==1,x
    return s.replace(x,y)
a=(p/'link.py').read_text()
a=edit(a,"sample['inputs'][0]['planned']-.04","raw['received']-.10")
a=edit(a,"sample['release']+.28","sample['release']+.5")
exec(compile(a,str(p/'link.py'),'exec'),{'__file__':str(p/'link.py')})
exec(compile((p/'display.py').read_text(),str(p/'display.py'),'exec'),{'__file__':str(p/'display.py')})

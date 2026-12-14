"""Rebuild original phone fixture with the hands-on recorder solely in the managed copy."""
from pathlib import Path
here=Path(__file__).resolve().parent
h=here.parent
base=(h/'build.py').read_text()
pre,post=base.split('fixed=dict(target=',1)
pre=pre.replace('h=Path(__file__).resolve().parent','h=here.parent').replace('performance-w69-phone-20261214','performance-phone-hands-20261214').replace('>=9*','>=8*').replace('*h.iterdir()','*here.iterdir()')
exec(pre)
exec((ev/'overlay.py').read_text())
exec('fixed=dict(target='+post)

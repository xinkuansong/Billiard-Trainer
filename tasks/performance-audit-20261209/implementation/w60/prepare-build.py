"""Single targeted resource hypothesis. Only the isolated application preparation changes from W60."""
from pathlib import Path
import sys
home=Path(__file__).resolve().parent
data=Path(sys.argv[1]).resolve()
assert data.name=='prepare' and (data.parent/'attach/request.jsonl').exists()
body=(home/'build.py').read_text()
at='exec(bootstrap[bootstrap.index("with (src/s).open(\'a\')")'
assert body.count(at)==1
delta="""assert swift.count('        meta["end3D"] = CACurrentMediaTime()')==1
swift=swift.replace('        meta["end3D"] = CACurrentMediaTime()', '        meta["end3D"] = CACurrentMediaTime()'+'\\n'+(here/'Prepare.swift.in').read_text())
"""
body=body.replace(at,delta+at)
exec(compile(body,str(home/'build.py'),'exec'))

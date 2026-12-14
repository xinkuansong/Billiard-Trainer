"""Same as center.py but require visibility in the same ball geometry before use."""
from pathlib import Path
from stage import matrix, c, w
source = Path(__file__).with_name('center.py').read_text()
assert source.count("s=probe.prepare()")==1
source = source.replace("s=probe.prepare()",'''s=once(probe.prepare(),"try place(producer,false)", "try place(producer,true)")''')
source=source.replace("'CENTER.md')","'CENTER.md','covered.py','COVERED.md')")
assert source.count("yield 'holdout',offset,frame(later)")==1
source=source.replace("yield 'holdout',offset,frame(later)", """yield 'holdout',offset,frame(later)
    third=origin.copy()
    third[:3,3]+=[-.098,.066,.114]
    yield 'third',third,frame(min(w,key=lambda r:abs(r['start']-c-.27)))""")
exec(compile(source, "center-covered", "exec"))

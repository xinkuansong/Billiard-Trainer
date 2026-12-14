"""One low-only follow-up for the noisy sampler trial. Use identical validated MSL."""
from pathlib import Path
from variants import once
here=Path(__file__).resolve().parent
packfile=here/'pack.py'
s=packfile.read_text()
s=once(s,"'pack.py','PACK.md'","'pack.py','PACK.md','low.py'")
s=once(s,'    exec(t)','''    t=once(t,"(ev/'main.swift').write_text(prepare(s))","(ev/'main.swift').write_text(once(prepare(s),cases,onlyLow))")
    t=once(t,"for stage in ['validate','time']:","for stage in ['time']:")
    t=once(t,'v<450','v<600')
    t=once(t,'range(50)','range(90)')
    t=once(t,'time.sleep(3)','time.sleep(1)')
    t=once(t,"['base','turn','low','high','rack']","['low']")
    exec(t)''')
cases='["base","turn","low","high","rack"]'
onlyLow='["low"]'
s=once(s,'range(8)','range(16)')
exec(s)

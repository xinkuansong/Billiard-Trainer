from pathlib import Path
from cubic import shader,fragment
driverSource=Path(__file__).with_name('run.py').read_text()
exec(driverSource.split("for name in ('run.py'")[0])
prior=Path('output/local-test-runs/245f9574011f4135bcb7f4ea96fc4b7d')
for k in ['cubic.py','third.py','run.py','make.py','PLAN.md']:shutil.copyfile(here/k,ev/k)
old=frozen('build.metal')
(ev/'build.metal').write_text(old)
(ev/'cubic.metal').write_text(shader(old))
arms={k:frozen(k+'.metal') for k in ['W','P2','U','V']}
arms['C']=arms['E']=fragment(arms['U'])
arms['D']=fragment(arms['V'])
arms['F']=once(arms['C'],'n.y>=.99f && abs(rough-.8f)<=.04f','n.y>=.985f && abs(rough-.8f)<=.05f')
names=list(arms)
for k,x in arms.items():(ev/(k+'.metal')).write_text(x)
rng=random.Random(373213)
orders=[]
for i in range(6):
    rest=names[1:];rng.shuffle(rest)
    order=['W','W']+rest[:4]+['W']+rest[4:]+['W']
    orders.extend([order,order[::-1]])
(ev/'orders.json').write_text(json.dumps(orders))
s=once(frozen('main.swift'),'for name in ["W", "P2", "T", "U", "V", "J", "K", "L"] {','for name in '+json.dumps(names)+' {')
s=once(s,'["T","U","V","J","K","L"]','["U","V","C","D","E","F"]')
s=once(s,'name=="K"','name=="E"')
s=once(s,'td.arrayLength=6','td.arrayLength=(name=="U" || name=="V") ? 6:10')
s=once(s,'var grids=[String:MTLTexture]()','''let cubicLib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("cubic.metal"),encoding:.utf8),options:nil)
let cubicPipe=try d.makeComputePipelineState(function:cubicLib.makeFunction(name:"coefficients")!)
var grids=[String:MTLTexture]()''')
s=once(s,'c.setComputePipelineState(buildPipe)','c.setComputePipelineState(grid.arrayLength==10 ? cubicPipe:buildPipe)')
exec(driverSource[driverSource.index("(ev/'main.swift').write_text"):])

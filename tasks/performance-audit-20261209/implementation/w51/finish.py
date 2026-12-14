from pathlib import Path
import sys,subprocess,json
src=Path(sys.argv[1])
device=sys.argv[2]
before=(src/'before.txt').read_text()
def call(args,limit=24):
    return subprocess.check_output(['xcrun','devicectl','device',*args,'--device',device,'--timeout',str(limit)],text=True)
def inventory():return call(['info','apps','--search','com.youbilliards'])
passed=json.loads((src/'summary.json').read_bytes())
assert passed['passedTests']==1 and passed['failedTests']==passed['skippedTests']==0
for kind in ('native','direct'):
    assert json.loads((src/(kind+'.json')).read_bytes())['status']=='gesture'
installed=(src/'installed.txt').read_text().split()
for ident in ('com.youbilliards.w51checks.uitests.xctrunner','com.youbilliards.w51checks'):
    assert ident not in before.split() and ident in installed
    if ident in inventory().split():
        (src/('remove-'+ident+'.txt')).write_text(call(['uninstall','app',ident],50))
after=inventory()
(src/'after.txt').write_text(after)
assert before==after
print('App inventory restored')

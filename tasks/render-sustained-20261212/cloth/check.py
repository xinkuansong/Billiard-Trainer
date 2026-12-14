from play import *
job='73c2cde6faca4563b9e75304fb88cb70'
def checkSource():
    s=sealed('main.swift',job).decode()
    assert s==program()
    return s[:s.index('    let check17=')]+(here/'check.swift').read_text()+s[s.index('do {try experiment()}'):]
if __name__=='__main__':
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
    for f in ['check.swift','check.py','PLAN.md']:shutil.copyfile(here/f,ev/f)
    pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
    assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
    for f in ['camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin','slots.bin','poses.bin']:(ev/f).write_bytes(sealed(f,job))
    (ev/'main.swift').write_text(checkSource())
    build(ev,work)
    for route in ['W30','B3']:
        for k in ['W','D','pre']:
            f=route+'-'+k+'.surface'
            (ev/f).write_bytes(sealed(f,job))
        with (ev/(route+'.log')).open('w') as log:
            subprocess.run([work/'main',pkg,ev,'2360','180','check',work,route],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='1'))
        x=json.loads((ev/(route+'-remaining.json')).read_bytes())
        print(route,x['hashes'],[a for a in x['rows'] if a['mode']=='stale'],flush=True)

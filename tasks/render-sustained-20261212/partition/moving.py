"""Transpose the 64-ray uncovered near integral. Only change Z after the original coverage decision."""
from stage import *
from setup16 import table,old
import itertools
def variants(route):
    g=sealed(route+'-G.surface',table).decode()
    a=g.index('} else {\n',g.index('unoccludedE=float3(1.f);'))
    mask='!diagnosticGlobalQuality' if route=='W30' else 'all(nearLampMasks==uint2(0)) && !clothLTCCloseView'
    guard='shadowPossible && n.y>=.94f && v.y>=0.f && nv>.001f && _surface.roughness>=.75f && abs(p.x)<=1.4f && abs(p.z)<=.78f && abs(p.y-.8f)<=.1f'
    rules=json.loads((here/'discrete.json').read_bytes())['rules']
    rules['8']=[np.arange(-7,8,2)*.6349999904632568/4,np.ones(8)]
    result={'W':g}
    for k,n in zip('QTE','568'):
        z,w=rules[n]
        part=g[g.index('float4 zz15='):a].replace('zz15','xx18').replace('dz215','dx218').replace('dx15','dz18')
        part=once(part,'float4(-.9525f,-.3175f,.3175f,.9525f)-p.z','float4(-2.2225f,-1.5875f,-.9525f,-.3175f)+float(block18)*2.54f-p.x')
        part=part.replace('xx18*n.z','xx18*n.x').replace('xx18*v.z','xx18*v.x').replace('dz18*n.x','dz18*n.z').replace('dz18*v.x','dz18*v.z')
        part=once(part,'float4 sum15=0;', '')
        part=once(part,'col15<2','col15<'+n)
        part=once(part,'(col15==0 ? -1.27f : 1.27f)-p.x','z18[col15]-p.z')
        part=once(part,'sum15+=nl15','sum15+=w18[col15]*nl15')
        part=once(part,'float const15=', '}\nfloat dy15=3.f-p.y;\nfloat const15=').replace('6.45159980621338f/4.f','6.45159980621338f/32.f')
        array=lambda k,v:'const float '+k+'18['+n+']={'+','.join('%.10ff'%u for u in v)+'};\n'
        body=array('z',z)+array('w',w)+'float4 sum15=0;\nfor(int block18=0;block18<2;block18++){\n'+part
        assert 'float dz18=z18[col15]-p.z;' in body and '2.54f-p.x;' in body
        assert abs(sum(w)-8)<1e-12 and len(z)==int(n)
        result[k]=g[:a]+'} else if('+guard+' && '+mask+'){\n'+body+g[a:]
    return result
def folders(files):
    ev,work=map(lambda k:Path(os.environ['QIUJI_TEST_'+k]),['EVIDENCE','WORK'])
    for f in ['moving.py','discrete.json','discrete.py','PLAN.md']:shutil.copyfile(here/f,ev/f)
    return ev,work
if __name__=='__main__' and sys.argv[1:] :
    s=(old/'report.py').read_text()
    exec('def read(p):'+s.split('def read(p):')[1].split('if __name__')[0].replace("route+'.json')).write_text","route+'-moving.json')).write_text"))
    for route in ('W30','B3'):
        analyze(sys.argv[1],route)
        meta=read(here/(route+'-moving.json'))
        last=json.loads(sealed(route+'.json',table))
        print('same G',sum(h==last['hashes']['G'+str(i)]for i,h in enumerate(meta['reference'])))
elif __name__=='__main__':
    s=(here.parent/'deficit/native16.py').read_text()
    exec("if True:\n"+s.split("if __name__=='__main__':\n")[1].replace('HLV','QTE').replace('HLX','QTX').replace('HXL','QXT').replace('LHX','TQX').replace('LXH','TXQ').replace('XHL','XQT').replace('XLH','XTQ').replace('"H","L"','"Q","T"').replace('other="V"','other="E"'))

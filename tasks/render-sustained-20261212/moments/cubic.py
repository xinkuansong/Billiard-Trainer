"""Emit MSL for a degree-three truncated power series, including all mixed terms."""
from itertools import combinations_with_replacement
from make import once
keys=[''.join(k) for i in range(4) for k in combinations_with_replacement('xyz',i)]
assert len(keys)==20
def pairs(k):
    for a in keys:
        if len(a)>len(k):break
        if all(k.count(s)>=a.count(s) for s in 'xyz'):
            yield a,''.join(s*(k.count(s)-a.count(s)) for s in 'xyz')
def shader(base):
    code=[]
    def gen(label,func):
        out={}
        for k in keys:
            expr=func(k,out)
            if not expr:continue
            out[k]='cf_'+label+'_'+k
            code.append('float '+out[k]+'='+expr+';')
        return out
    def mul(p,q,label):
        return gen(label,lambda k,_:'+'.join(p[a]+'*'+q[b] for a,b in pairs(k) if a in p and b in q))
    def add(p,q,label):
        return gen(label,lambda k,_:'+'.join(r[k] for r in (p,q) if k in r))
    def sqrtc(y):
        def term(k,s):
            if not k:return 'sqrt('+y[k]+')'
            rest=''.join('-'+s[a]+'*'+s[b] for a,b in pairs(k) if a and b)
            return '('+y.get(k,'0.f')+rest+')/(2.f*'+s['']+')'
        return gen('s',term)
    def divide(y,x):
        def term(k,out):
            rest=''.join('-'+x[a]+'*'+out[b] for a,b in pairs(k) if a and a in x)
            return '('+y.get(k,'0.f')+rest+')/'+x['']
        return gen('value',term)
    def normal(x):return {'':x+'.y','x':x+'.x','y':x+'.z','xx':'(-.5f*'+x+'.y)','yy':'(-.5f*'+x+'.y)'}
    m=normal('l');b=normal('h')
    A={'':'.4096f','z':'2.048f','zz':'3.84f','zzz':'3.2f'}
    B={'':'.5904f','z':'(-2.048f)','zz':'(-3.84f)','zzz':'(-3.2f)'}
    s=sqrtc(add(A,mul(B,mul(m,m,'mm'),'Bmm'),'rad'))
    t=add(m,s,'T')
    w=mul(B,mul(b,b,'bb'),'Bbb')
    d=gen('D',lambda k,_:'1.f-'+w[k] if not k else '-'+w[k])
    val=divide(mul(A,m,'num'),mul(t,mul(d,d,'dd'),'den'))
    init=base[:base.index('    const float R=')]
    loop=base[base.index('    for(int i=0;'):base.index('        float m=')]
    weight='''float scale=(12.96944123374527f*6.45159980621338f*2.f/(3.14159265f*3.14159265f))/(nx*nz)
        *l.y/dot(u,u)*(.012f+.988f*pow(1.f-clamp(dot(h,v),0.f,1.f),5.f));'''
    acc=[];writes=[]
    for j in range(5):
        init+=f'    float4 v{j}=0;\n'
        acc.append(f'v{j}+=scale*float4('+','.join(val[k] for k in keys[4*j:4*j+4])+');')
        writes.append(f'table.write(v{j},pt.xy,uint(close)*5+{j});')
    return init+loop+'\n'.join([weight]+code+acc+['}']+writes+['}'])+'\n'
def fragment(s):
    a=s.index('    uint row=shadowPossible?')
    b=s.index('    E=v62PanelDiffuse',a)
    lines=['    uint row=shadowPossible?5u:0u;','    float3 z=float3(n.xz,rough-.8f);','    float value=0;']
    for i in range(5):
        terms=[('z.'+k if k else '1.f') for k in keys[i*4:i*4+4]]
        products=[('1.f' if not k else '*'.join('z.'+t for t in k)) for k in keys[i*4:i*4+4]]
        lines.append(f'    value+=dot(table.sample(linearField,st,row+{i},level(0)),float4('+','.join(products)+'));')
    lines.append('    float red=value/(nv+sqrt(a2+(1-a2)*nv*nv));')
    return s[:a]+'\n'.join(lines)+'\n'+s[b:]

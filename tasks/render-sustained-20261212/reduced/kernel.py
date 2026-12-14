from support import *
sys.path.insert(0,str(old.parent/'cost'))
import pack
def improve(src,formula):
    # Keep the exact five fetches. Group homogeneous terms after interpolation.
    a=src.index('    float value=0;');b=src.index('    float red=',a)
    shader='''
    float4 u0=table.sample(linearField,st,row,level(0));
    float4 u1=table.sample(linearField,st,row+1,level(0));
    float4 u2=table.sample(linearField,st,row+2,level(0));
    float4 u3=table.sample(linearField,st,row+3,level(0));
    float4 u4=table.sample(linearField,st,row+4,level(0));
    float3 zz=z*z;
    float first=dot(u0.yzw,z);
    float second=dot(u1,float4(zz.x,z.x*z.y,z.x*z.z,zz.y))+dot(u2.xy,z.yz*z.z);
    float third=dot(u2.zw,zz.x*z.xy)+dot(u3,float4(zz.x*z.z,z.x*zz.y,z.x*z.y*z.z,z.x*zz.z))
             +dot(u4,float4(zz.y*z.yz,zz.z*z.yz));
    float ib=1.f/u0.x;
    float B=first*ib,C=second*ib,D=third*ib;
    float correction=FORMULA;
    float value=u0.x+first+second+third+u0.x*correction;
'''
    return src[:a]+shader.replace('FORMULA',formula)+src[b:]
poly='D*(1.75f*B+1.625f*C-.25f*B*B)+C*C*(.5f-1.25f*B)+B*B*(.75f*B*B-2.2f*C)'
bounds='''
        float2 ext=float2(1.27f,.635f);
        float2 bot=-ext-ORIGIN,top=ext-ORIGIN;
        bot/=1.f+abs(bot);top/=1.f+abs(top);
'''
def warp(src):
    decl='float2 st=((p.xz/float2(2.54f,1.27f)+.5f)*(wh-1)+.5f)/wh;'
    return once(src,decl,decl+'''
    if(eye.y<1.15f) {
        '''+bounds.replace('ORIGIN','eye.xz')+'''
        float2 delta=p.xz-eye.xz;
        float2 uv=(delta/(1.f+abs(delta))-bot)/(top-bot);
        st=(uv*(wh-1)+.5f)/wh;
    }''')
def build(src):
    mark='float3 v=normalize(camera.xyz-p);'
    return once(src,mark,'''if(camera.y<1.15f){'''+bounds.replace('ORIGIN','camera.xz')+'''
        float2 uv=mix(bot,top,st+.5f);
        p.xz=camera.xz+uv/(1.f-abs(uv));
    }
    '''+mark)
def program(arms,warped,packed):
    names=list(arms)
    for k,x in arms.items():(ev/(k+'.metal')).write_text(x)
    s=host(names)
    (ev/'mapped.metal').write_text(build(frozen('cubic.metal')))
    s=once(s,'var grids=[String:MTLTexture]()','''let mappedLib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("mapped.metal"),encoding:.utf8),options:nil)
let mappedPipe=try d.makeComputePipelineState(function:mappedLib.makeFunction(name:"coefficients")!)
var grids=[String:MTLTexture]()''')
    grids=[k for k in names if 'table.sample(' in arms[k]]
    s=once(s,'["C","F","G","I","J","K"]',json.dumps(grids))
    s=once(s,'(name=="I" || name=="K") ? 64:32','32')
    s=once(s,'(name=="C" || name=="F") ? 10:18','name=="J" ? 18:10')
    s=once(s,'grid.arrayLength==10 ? cubicPipe:fourthPipe',json.dumps(warped)+'.contains(current) ? mappedPipe:(grid.arrayLength==10 ? cubicPipe:fourthPipe)')
    if packed:
        pack.resources(work,ev)
        s=once(s,'let textures=try [142,139,136]', 'let textures=try [142,139,136,143]')
        s=once(s,'for (i,t) in textures.enumerated(){e.setFragmentTexture(t,index:i)}','let merged='+json.dumps(packed)+'''.contains(current)
            e.setFragmentTexture(textures[merged ? 3:0],index:0)
            if !merged {e.setFragmentTexture(textures[1],index:1)}
            e.setFragmentTexture(textures[2],index:2)''')
    return s
def trial(arms,s,seed):
    names=list(arms);rng=random.Random(seed);orders=[]
    assert len(names)==8
    for _ in range(6):
        rest=names[1:];rng.shuffle(rest)
        seq=['W','W']+rest[:4]+['W']+rest[4:]+['W']
        orders.extend([seq,seq[::-1]])
    (ev/'orders.json').write_text(json.dumps(orders))
    exec(driverSource[driverSource.index("(ev/'main.swift').write_text"):],dict(globals(),s=s,names=names))
def variants():
    arms={k:frozen(k+'.metal') for k in ['W','P2','F','J']}
    arms['S']=improve(arms['F'],poly)
    arms['M']=warp(arms['S'])
    arms['P']=pack.packed(arms['P2'])
    arms['X']=pack.packed(arms['M'])
    return arms

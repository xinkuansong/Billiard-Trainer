from changes import sub
def anti(w):
    # Under a strict support test, four source pairs reduce to four directions.
    i=w.index('// Lanes correspond')
    j=w.index('// v64ClothNap:')
    core=w[w.index('      float2 r2=planar',i):w.index('      clearSum+=weight;',i)]
    core=core[:core.index('      float2 vis=')]+core[core.index('      float2 raw='):]
    core=core.replace('float2','float4')
    return w[:i]+'''float4 lightZ=float4(-.952499985695f,-.317499995232f,.317499995232f,.952499985695f);
    float4 a=1.27f*n.x+n.z*lightZ;
    float b=n.y*(3.f-p.y)-dot(n.xz,p.xz);
    if(!shadowPossible && all(b-abs(a)<-.0002f)){
      float4 direction=copysign(float4(1.f),a);
      float4 dx=1.27f*direction-p.x,dz=lightZ*direction-p.z;
      float height=3.f-p.y,cellArea=v62EmitterArea(0)/4.f;
      float4 planar=dx*dx+height*height;
'''+core+'''
      float3 spectrum=float3(1,.985f,.96f);
      float3 norm=dot(weight,float4(1))*spectrum;
      E=compressed(p,n)*(norm/max(norm,float3(.000001f)));
      S=spectrum*(dot(weight*D*F/lightDen,float4(1))/(nv+sqrt(a2+(1-a2)*nv*nv)));
    }else{
'''+w[i:j]+'}\n'+w[j:]
def omit(w,which):
    # Counterfactual timings only. Wrong lighting by construction.
    if which=='field':
        return sub(w,'if(!diagnosticGlobalQuality &&  abs(p.y','if(!diagnosticGlobalQuality &&  abs(p.y').replace(
            '    constexpr sampler linearField','    E=compressed(p,n);S=0.f;\n    /*').replace('}else{\n// Lanes','*/\n}else{\n// Lanes')
    return sub(w,'// Lanes correspond','if('+which+'){E=compressed(p,n);S=0;}else{\n// Lanes correspond').replace('// v64ClothNap:', '}\n// v64ClothNap:')

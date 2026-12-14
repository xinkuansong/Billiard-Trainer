from run13 import *
def vector(w,reduce):
    i=w.index('   for(int band=0;band<bands;++band) {')
    j=w.index('\n}\nfloat3 spectrum=',i)
    loop=w[i:j]
    head=loop[loop.index('      dz-=p.z;'):loop.index('      seen=seen')]
    head=head.replace('float2','float4')
    spec=loop[loop.index('      float2 x=lx'):loop.index('      float2 weight=')]
    new='''   if(domain) {
      for(int side=0;side<2;side++){
      float4 dz=side==0?float4(-1.111249923706f,-0.793749988079f,-0.476249992847f,-0.158749997616f):float4(0.158749997616f,0.476249992847f,0.793749988079f,1.111249923706f);
'''+head+'''
      seen=seen||any(vis>0.f);
      if(all(vis==1.f))continue;
      float4 m4=n.x*lx+n.y*ly+n.z*lz;
      float4 mass=(12.96944123374527f/3.14159265f)*max(float4(0.f),m4)*ly/r2*cellArea*(1.f-vis);
      float M=dot(mass,float4(1.f));
      liveSum.x+=M;
'''
    if reduce:
        new+='''
      float im=1.f/max(M,1.e-12f);
      float mu=dot(mass,float4(-3,-1,1,3))*im;
      float variance=max(0.f,1.f+8.f*(mass.x+mass.w)*im-mu*mu);
      float skew=dot(mass,float4(-27,-1,1,27))*im-mu*(mu*mu+3*variance);
      float k=clamp(skew/(2.f*max(variance,1.e-5f)),-3.f,3.f);
      float h=sqrt(variance+k*k);
      float2 tau=clamp(mu+k+float2(-h,h),-3.f,3.f);
      float2 dz2=(side==0?-.635f:.635f)-p.z+.15875f*tau;
      float2 inv2=rsqrt(planar+dz2*dz2);
      float2 wt=.5f*M*(1.f+float2(k,-k)/max(h,.000001f));
      {
      float2 lx=dx*inv2,ly=height*inv2,lz=dz2*inv2;
      float2 nl=max(.001f,n.x*lx+n.y*ly+n.z*lz);
'''+spec+'''
      specSum+=wt*D*F/lightDen;
      }'''
    else:
        new+='''
      float4 nl=max(.001f,m4);
'''+spec.replace('float2','float4')+'''
      specSum.x+=dot(mass,D*F/lightDen);'''
    new+='\n      }\n   }else{\n'+loop+'\n   }'
    return w[:i]+new+w[j:]
def cards():
    y=np.zeros((24,16,4),'<f4')
    for j in range(12):
        for i in range(16):
            x=-.85+.061*(i%4)+.003*j
            z=-.24+.061*(i//4)+.006*j
            y[12+j,i]=[x,z,.028575,.85]
            if i<4:y[j,i]=[x+.057,z+.081*(i%2),.028575,.85]
    return y
def load13(name):
    a=cards()
    (ev/'frames.bin').write_bytes(a.tobytes())
    return sha(a.tobytes())
if __name__=='__main__':
    play13(
           dict(W=parent,L=parent,R=R,B=vector(R,True),O=vector(R,False)),1302,modify,load13)

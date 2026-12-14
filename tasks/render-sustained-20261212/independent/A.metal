// Fixed, coplanar W30 area emitters only. XZ metre coordinates.
float3 v62PanelDiffuse(float3 p,float3 n){
 float h=3.0f-p.y;
 if(h<=0.0f)return float3(0.0f);
 const float X=2.54f,Z=1.27f;
 float4 b=float4(X+p.x,Z-p.z,X-p.x,Z+p.z);
 float4 d=float4(n.x,-n.z,-n.x,n.z);
 float4 m=float4(-p.z,-p.x,p.z,p.x),L=float4(Z,X,Z,X);
 float4 lo=m-L,hi=m+L;
 float c=h*n.y-n.x*p.x-n.z*p.z,ua=n.x*X,ub=n.z*Z;
 float4 s=float4(c-ua-ub,c-ua+ub,c+ua+ub,c+ua-ub);
 bool4 pos=s>=0.f;
 float horizon=0.f;
 if(!all(pos)){
  if(!any(pos))return float3(0.f);
  float4 t=s.yzwx;
  bool4 endp=pos.yzwx;
  float4 hit=lo+2.f*L*(s/select(float4(1.f),s-t,pos!=endp));
  float4 j=-b*float4(n.z,n.x,-n.z,-n.x)-hit*d;
  float k0=dot(select(float4(0.f),j,pos & (!endp)),float4(1.f));
  float k1=dot(select(float4(0.f),j,endp & (!pos)),float4(1.f));
  float nn=length(n),g=h*nn;
  horizon=nn*atan2(g*abs(k1-k0),g*g+k1*k0);
  lo=select(hit,lo,pos);hi=select(hit,hi,endp);
 }
 float4 r2=h*h+b*b,r=sqrt(r2);
 float sum=dot((h*d+n.y*b)/r,atan2((hi-lo)*r,r2+lo*hi));
 return float3(1.f,.985f,.96f)*(12.96944123374527f/3.14159265f)*(.5f*abs(sum+horizon));
}

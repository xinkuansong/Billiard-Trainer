// Lanes correspond to light positions, never neighbouring screen fragments.
const int columns=shadowPossible ? 8:2;
const int bands=shadowPossible ? (8/LANES):(4/LANES);
const float cellArea=v62EmitterArea(0)/(shadowPossible?32.f:4.f);
const float cellR=sqrt(cellArea/3.14159265f);
const float height=3.f-p.y;
const float viewDen=nv+sqrt(a2+(1.f-a2)*nv*nv);
Vec clearSum=0,liveSum=0,specSum=0;
for(int ix=0;ix<columns;++ix) {
   float dx=2.5399999618530273f*(2.f*(float(ix)+.5f)/float(columns)-1.f)-p.x;
   float planar=dx*dx+height*height;
   for(int band=0;band<bands;++band) {
      Vec dz=COORDS;
      dz-=p.z;
      Vec r2=planar+dz*dz;
      Vec inv=rsqrt(r2);
      Vec lx=dx*inv,ly=height*inv,lz=dz*inv;
      Vec vis=1.f;
      if(diagnosticGlobalQuality) {
         uint remaining=shadowMask;
         while(remaining!=0u) {
            uint index=ctz(remaining);
            remaining &= remaining-1u;
            float4 ball=contactUniforms.contactBalls[index];
            if(ball.w>0.f) {
               float3 c=float3(ball.x,.8f+ball.z,ball.y)-p;
               Vec t=c.x*lx+c.y*ly+c.z*lz;
               Vec t2=t*t;
               Vec width=max(Vec(.000001f),cellR*t/sqrt(r2));
               Vec dist=sqrt(max(Vec(0.f),dot(c,c)-t2));
               Vec block=1.f-smoothstep(.028575f-width,.028575f+width,dist);
               vis*=select(Vec(1.f),1.f-min(1.f,ball.w/.85f)*block,(t>0.f)&(t2<r2));
            }
         }
      }
      Vec raw=n.x*lx+n.y*ly+n.z*lz;
      Vec nl=max(Vec(.001f),raw);
      Vec x=lx+v.x, y=ly+v.y, z=lz+v.z;
      Vec hi=rsqrt(x*x+y*y+z*z);
      x*=hi; y*=hi; z*=hi;
      Vec nh=max(Vec(0.f),n.x*x+n.y*y+n.z*z);
      Vec vh=max(Vec(0.f),v.x*x+v.y*y+v.z*z);
      Vec denom=nh*nh*(a2-1.f)+1.f;
      Vec D=a2/(3.14159265f*denom*denom);
      Vec lightDen=nl+sqrt(a2+(1.f-a2)*nl*nl);
      Vec F=.012f+.988f*pow(1.f-vh,Vec(5.f));
      Vec weight=(12.96944123374527f/3.14159265f)*max(Vec(0.f),raw)*max(Vec(0.f),ly)/r2*cellArea;
      clearSum+=weight;
      liveSum+=weight*vis;
      specSum+=weight*vis*D*F/lightDen;
   }
}
float3 spectrum=float3(1.f,.985f,.96f);
float3 E=v62PanelDiffuse(p,n)*((dot(liveSum,Vec(1.f))*spectrum)/max(dot(clearSum,Vec(1.f))*spectrum,float3(.000001f)));
float3 S=spectrum*(dot(specSum,Vec(1.f))/viewDen);

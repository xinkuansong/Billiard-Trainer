bool axisEligible=diagnosticGlobalQuality && shadowPossible && abs(p.y-0.8)<0.00002 &&
                  abs(p.x)<=1.27 && abs(p.z)<=0.635 && n.y>=0.97;
uint4 ax0=uint4(shadowMask),ax1=ax0,az0=ax0,az1=ax0;
if(axisEligible) {
    uint2 cell=uint2(clamp((p.xz+float2(1.27,0.635))*125.0,float2(0.0),float2(317.0,158.0)));
    uint baseX=2u*cell.x,baseZ=2u*(318u+cell.y);
    ax0=uint4(axisTable.read(uint2(baseX,0))*65535.0+0.5);
    ax1=uint4(axisTable.read(uint2(baseX+1u,0))*65535.0+0.5);
    az0=uint4(axisTable.read(uint2(baseZ,0))*65535.0+0.5);
    az1=uint4(axisTable.read(uint2(baseZ+1u,0))*65535.0+0.5);
}

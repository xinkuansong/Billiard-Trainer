import Foundation

// Private W69 replay host only. A is the measured R21, B includes one more branch.
enum Surface69 {
    static let original = R21Cloth.candidate
    static let alternate = "896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7"
    static let sha = GuardComboContactArrayShader.sha256
    static let arm = request(Bundle.main.bundleIdentifier, ProcessInfo.processInfo.arguments)
    static func request(_ bundle: String?, _ args: [String]) -> String? {
        #if DEBUG
        let flags = args.filter { $0.hasPrefix("-w69Arm") }
        guard bundle == "com.youbilliards.r23native",
              flags.count == 1, ["-native66", "-dailyClearance.fixture=recommendationFullTable",
              "-v50.inMemoryStore", "-freeLayout.ephemeral", "-v53.authenticatedProfileFixture",
              "-dailyClearance.resetState"].allSatisfy(args.contains),
              !args.contains(where: { $0.hasPrefix("-daily.directRenderingTrial") ||
                  $0.hasPrefix("-r21.") || $0.hasPrefix("-r21quality") ||
                  $0.hasPrefix("-rendering.referenceCloth") || $0 == ClothShadowProgram.disableArgument })
        else { return nil }
        switch flags[0] {
        case "-w69Arm=A": return "A"
        case "-w69Arm=B": return "B"
        default: return nil
        }
        #else
        return nil
        #endif
    }
    static func owns(_ source: String) -> Bool {
        let h = sha(source)
        return h == original || h == alternate
    }
    static func resolve(_ source: String, _ context: R21Cloth.Context?, _ selection: String?) -> String {
        let hash = sha(source)
        if hash == alternate || hash == original {
            if let context, context.eligible,
               (hash == original && selection == "A") || (hash == alternate && selection == "B") {
                return source
            }
            // An existing table of another arm must be restored, never promoted.
            let base = hash == original ? source : edit(source, install: false)
            guard let base, sha(base) == original,
                  let w30 = R21Cloth.resolve(base, context: nil), sha(w30) == R21Cloth.original
            else { return source }
            return w30
        }
        guard hash == R21Cloth.original, selection == "A" || selection == "B",
              let context, context.eligible, context.origin == .streamedW30,
              let b = R21Cloth.resolve(source, context: context), sha(b) == original else { return source }
        if selection == "A" { return b }
        // Validate the inverse before exposing this variant even once.
        guard let c = edit(b, install: true), edit(c, install: false) == b,
              R21Cloth.resolve(b, context: nil) == source else { return source }
        return c
    }

    private static func edit(_ s: String, install: Bool) -> String? {
        let plain = "else {\nfor(int panel=0;panel<2;++panel) {\n // 64 samples"
        let wrapped = branch + "\n" + plain
        let (from,to) = install ? (plain,wrapped) : (wrapped,plain)
        guard let index = s.range(of: from, options: .literal),
              s.range(of: from, options: .literal, range: index.upperBound..<s.endIndex) == nil else { return nil }
        let output = s.replacingCharacters(in: index, with: to)
        return sha(output) == (install ? alternate : original) ? output : nil
    }
    private static let branch = """
else if(diagnosticGlobalQuality && shadowPossible && shadowMask!=0u && (shadowMask&(shadowMask-1u))==0u && abs(p.x)<=2.54f && abs(p.z)<=1.27f &&
    p.y>=0.f && p.y<=.9f && v.y>=0.f && vn21>=0.f && a2>=.0625f && a2<=1.f &&
    n.y*(3.f-p.y)-n.x*p.x-n.z*p.z-2.54f*abs(n.x)-1.27f*abs(n.z)>.05f) {
// Both panels face the entire receiver lobe. Use the same filtered visibility
// for the original 64 directions. The normalization stays inside this branch.
float Hc=3.f-p.y;
float vvc=dot(v,v);
float viewDc=nv+sqrt(a2+(1.f-a2)*nv*nv);
float fullC=0.f, litC=0.f, specC=0.f;
float cellArea=v62EmitterArea(0)/32.f;
float lightCellRadius=sqrt(cellArea/3.14159265);
float4 shadowBall=contactUniforms.contactBalls[ctz(shadowMask)];
float3 center=float3(shadowBall.x,0.8+shadowBall.z,shadowBall.y);
float3 toCenter=center-p;
for(int panel=0; panel<2; ++panel) {
    for(int ix=0; ix<8; ++ix) {
        float x=v62EmitterU(panel).x*(2.f*(float(ix)+.5f)/8.f-1.f)-p.x;
        float nxH=n.x*x+n.y*Hc, vxH=v.x*x+v.y*Hc;
        for(int iz=0; iz<4; ++iz) {
            float z=(v62EmitterCenter(panel).z+v62EmitterV(panel).z*(2.f*(float(iz)+.5f)/4.f-1.f))-p.z;
            float3 delta=float3(x,Hc,z);
            float r2=dot(delta,delta);float3 l=delta/sqrt(r2);
            float visibility=1.f;
            float t=dot(toCenter,l);
    float perpendicular2=dot(toCenter,toCenter)-t*t;
    if(t>0.0 && t*t<r2) {
        // Project the equal-area light-sample disk onto the blocker.
        // Deterministic footprint filtering replaces binary sample jumps.
        float filterRadius=max(0.000001,lightCellRadius*t/sqrt(r2));
        float distanceToRay=sqrt(max(0.0,perpendicular2));
        float blocked=1.0-smoothstep(0.028575-filterRadius,0.028575+filterRadius,distanceToRay);
        visibility *= 1.0-min(1.0,shadowBall.w/0.85)*blocked;
    }
            float inv=rsqrt(r2);
            float nl=(nxH+n.z*z)*inv;
            float vl=(vxH+v.z*z)*inv;
            float ih=rsqrt(1.f+vvc+2.f*vl);
            float nh=max(0.f,(nl+vn21)*ih),vh=max(0.f,(vl+vvc)*ih);
            float denom=1.f+(a2-1.f)*nh*nh;
            float lightD=nl+sqrt(a2+(1.f-a2)*nl*nl);
            float u=1.f-vh, u2=u*u;
            float F=.012f+.988f*u2*u2*u;
            float weight=nl*inv/r2;
            fullC+=weight;
            litC+=weight*visibility;
            specC+=weight*visibility*F/(denom*denom*lightD);
        }
    }
}
E=front21(p,n)*(litC/fullC);
float factorC=(12.96944123374527f/3.14159265f)*cellArea*Hc*a2/(3.14159265f*viewDc);
S=float3(1.f,.985f,.96f)*(factorC*specC);

}
"""
}

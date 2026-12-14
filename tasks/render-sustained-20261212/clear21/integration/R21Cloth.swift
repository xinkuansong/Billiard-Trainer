import Foundation

/// Apply only at TaiNi material preparation, after all other modifiers are final.
/// Never called by the renderer delegate or the physics solver.
enum R21Cloth {
    static let original = "8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6"
    static let candidate = "029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0"
    private static let hash = GuardComboContactArrayShader.sha256

    // All fields must be supplied by this preparation pass. In particular, a
    // missing static field alone does not imply that W30 was selected.
    enum Origin { case streamedW30, revalidateOwned, other }
    struct Context {
        var enabled: Bool
        var page: TablePreferencePage?
        var recipe: TableRenderRecipe?
        var supportsFloatFiltering: Bool?
        var origin: Origin
        var state: DailyClothSupportExperiment.State
        var generatedSlots: Int
        var boundSlots: Int?
        var uniformBytes: Int?
        var hasStaticField: Bool
        var hasLTC: Bool
        var prototype: Bool
        var hasOtherProgram: Bool
        var twoReferencePanels: Bool
        var geometrySHA: String?
        var fragmentSHA: String?

        var eligible: Bool {
            enabled && recipe == .liveReference && page == .dailyClearance &&
            supportsFloatFiltering == false &&
            StreamingClothIrradiance.isEnabled(for: page, supportsFloatFiltering: supportsFloatFiltering) &&
            origin != .other && StreamingClothIrradiance.outputSHA256 == original &&
            state.request == .guardCombo && state.requested && state.effective &&
            state.fallbackReason == nil && state.profile == "R" && state.sampling == "reference" &&
            state.variant == "legacy-cone-plus-safe-hoisted-finite-domain-guard-r1-20261113" &&
            state.capacity == 16 && generatedSlots == 16 && boundSlots == 16 && uniformBytes == 256 &&
            !hasStaticField && !hasLTC && !prototype && !hasOtherProgram && twoReferencePanels &&
            geometrySHA == "ce4f149a18fe91d8bb3c56319cedf79428fbf0d0016501d9ca71392c9b7f229b" &&
            fragmentSHA == "8449d0ddec2486902b2df5cb8be079ff03832aeec8235754b4ba834cfe0c9b4e"
        }
    }

    /// Preserve unknown input verbatim. Revoke only a verified, owned B.
    static func resolve(_ source: String?, context: Context?) -> String? {
        guard let source else { return nil }
        let digest = hash(source)
        if digest == candidate {
            if context?.eligible == true { return source }
            return rewrite(source, installing: false) ?? source
        }
        guard digest == original, context?.origin == .streamedW30, context?.eligible == true else { return source }
        return rewrite(source, installing: true) ?? source
    }

    // Wrap the original sampled loop as the fallback. Only these three edits
    // belong to R21. Their inverse reconstructs the original without caching it.
    private static func rewrite(_ source: String, installing: Bool) -> String? {
        let body = "#pragma body"
        let loop = "for(int panel=0;panel<2;++panel) {\n // 64 samples"
        let nap = "// v64ClothNap"
        let edits = [(body, functions + "\n\n" + body),
                     (loop, branch + "\n" + loop),
                     (nap, "}\n" + nap)]
        var result = source
        for (plain, wrapped) in edits {
            let (from, to) = installing ? (plain, wrapped) : (wrapped, plain)
            guard let match = result.range(of: from, options: .literal),
                  result.range(of: from, options: .literal, range: match.upperBound..<result.endIndex) == nil
            else { return nil }
            result.replaceSubrange(match, with: to)
        }
        return hash(result) == (installing ? candidate : original) ? result : nil
    }

    private static let branch = """
    float vn21=dot(n,v);
    bool clear21=!diagnosticGlobalQuality && abs(p.x)<=2.54f && abs(p.z)<=1.27f &&
        p.y>=0.f && p.y<=.9f && v.y>=0.f && vn21>=0.f && a2>=.0625f && a2<=1.f &&
        n.y*(3.f-p.y)-n.x*p.x-n.z*p.z-2.54f*abs(n.x)-1.27f*abs(n.z)>.05f;
    if(clear21){E=front21(p,n);S=lit21(p,n,v,nv,a2,shadowPossible);}
    else {
    """

    private static let functions = """
    // W30 only. All four outer corners in front, both panels clear.
    // Neither a material LUT nor a history buffer. Every operation uses this fragment.
    inline float3 front21(float3 p,float3 n) {
        float H=3.f-p.y;
        float4 b=float4(2.54f+p.x,1.27f-p.z,2.54f-p.x,1.27f+p.z);
        float4 m=float4(-p.z,-p.x,p.z,p.x);
        float4 L=float4(1.27f,2.54f,1.27f,2.54f);
        float4 r2=H*H+b*b, r=sqrt(r2);
        float4 arc=atan2((2.f*L)*r,r2+(m-L)*(m+L));
        float4 proj=H*float4(n.x,-n.z,-n.x,n.z)+n.y*b;
        float total=.5f*abs(dot(proj/r,arc));
        return float3(1.f,.985f,.96f)*(12.96944123374527f/3.14159265f)*total;
    }

    // X varies by column; each four-row packet shares its X/Y contractions.
    // Build the three scalar products directly. Preserve panel, X, Z order.
    inline float3 lit21(float3 p,float3 n,float3 v,float nv,float a2,bool near21) {
        float H=3.f-p.y;
        float vv=dot(v,v), vn=dot(n,v);
        float viewD=nv+sqrt(a2+(1.f-a2)*nv*nv);
        float sum=0.f;
        int nx=near21?8:2, nz=near21?4:2;
        float area=v62EmitterArea(0)/float(nx*nz);
        for(int panel=0;panel<2;++panel) {
            for(int ix=0;ix<nx;++ix) {
                float x=v62EmitterU(panel).x*(2.f*(float(ix)+.5f)/float(nx)-1.f)-p.x;
                float xxH=x*x+H*H, nxH=n.x*x+n.y*H, vxH=v.x*x+v.y*H;
                for(int iz=0;iz<nz;++iz) {
                    float z=(v62EmitterCenter(panel).z+v62EmitterV(panel).z*(2.f*(float(iz)+.5f)/float(nz)-1.f))-p.z;
                    float rr=xxH+z*z;
                    float inv=rsqrt(rr);
                    float nl=(nxH+n.z*z)*inv;
                    float vl=(vxH+v.z*z)*inv;
                    float ih=rsqrt(1.f+vv+2.f*vl);
                    float nh=max(0.f,(nl+vn)*ih),vh=max(0.f,(vl+vv)*ih);
                    float denom=1.f+(a2-1.f)*nh*nh;
                    float lightD=nl+sqrt(a2+(1.f-a2)*nl*nl);
                    float u=1.f-vh, u2=u*u;
                    float F=.012f+.988f*u2*u2*u;
                    sum+=nl*inv*F/(rr*denom*denom*lightD);
                }
            }
        }
        float factor=(12.96944123374527f/3.14159265f)*area*H*a2/(3.14159265f*viewD);
        return float3(1.f,.985f,.96f)*(factor*sum);
    }
    """
}

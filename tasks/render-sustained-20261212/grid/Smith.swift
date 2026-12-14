// Research-only transform, on the exact contour shader measured in the Mac run.
import Foundation
import CryptoKit

struct SmithShader {
    let original: String
    let candidate: String

    init?(source: String, contour: String) {
        guard let base = ContourShader(source: source, contour: contour) else { return nil }
        let changes = [
            ("float3 E=float3(0.0);float3 unoccludedE=float3(0.0);float3 S=float3(0.0);",
             "float clearFlux=0.0,liveFlux=0.0,specFlux=0.0;"),
            ("float a2=alpha*alpha;",
             "float a2=alpha*alpha;\nfloat viewDiv=nv+sqrt(a2+(1.0-a2)*nv*nv);"),
            ("float G=2.0*nv/(nv+sqrt(a2+(1.0-a2)*nv*nv))*2.0*nl/(nl+sqrt(a2+(1.0-a2)*nl*nl));",
             "float lightDiv=nl+sqrt(a2+(1.0-a2)*nl*nl);"),
            ("float3 weighted=float3(1,0.985,0.96)*","float weighted="),
            ("unoccludedE+=weighted; E+=weighted*visibility; S+=weighted*visibility*D*G*F/(4.0*nv*nl);",
             "clearFlux+=weighted; liveFlux+=weighted*visibility; specFlux+=weighted*visibility*D*F/lightDiv;"),
            ("E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));",
             "float3 spectrum=float3(1,0.985,0.96);\nfloat3 E=v62PanelDiffuse(p,n)*((liveFlux*spectrum)/max(clearFlux*spectrum,float3(0.000001)));\nfloat3 S=spectrum*(specFlux/viewDiv);")
        ]
        var text = base.candidate
        for (before, after) in changes {
            guard text.components(separatedBy: before).count == 2 else { return nil }
            text = text.replacingOccurrences(of: before, with: after)
        }
        let digest = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
        guard digest == "e48cff4cf339b5d341e5362a947cf5d6bd71cafac5fbf2ce556d72598bbae136" else { return nil }
        original = source
        candidate = text
    }

    func switchSource(_ current: String, enabled: Bool) -> String? {
        guard current.utf8.elementsEqual(original.utf8) || current.utf8.elementsEqual(candidate.utf8)
        else { return nil }
        return enabled ? candidate : original
    }
}

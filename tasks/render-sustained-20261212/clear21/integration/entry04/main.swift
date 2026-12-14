import SceneKit

let path = URL(fileURLWithPath: CommandLine.arguments[1])
func load(_ key: String) throws -> String {
    try String(contentsOf: path.appendingPathComponent(key), encoding: .utf8)
}
var passed = [String]()
func test(_ name: String, _ condition: Bool) {
    guard condition else { print("FAILED: " + name); exit(1) }
    passed.append(name)
}
let signal = "-r21.enabled", user = "com.youbilliards.r21user"
test("private debug", R21Entry.requested(bundle: user, arguments: [signal]))
test("no arguments", !R21Entry.requested(bundle: user, arguments: []))
test("foreign host", !R21Entry.requested(bundle: "com.youbilliards.cuephys", arguments: [signal]))
for flag in [signal, "-r21.off", "-rendering.referenceCloth", ClothShadowProgram.disableArgument] {
    test("conflict " + flag, !R21Entry.requested(bundle: user, arguments: [signal, flag]))
}

let root = SCNNode()
let nodes = MobileReferenceLighting.install(on: root)
func matched() -> Bool { R21Entry.matches(root, nodes) }
test("exact model", matched())
test("swapped", !R21Entry.matches(root, Array(nodes.reversed())))
test("duplicate", !R21Entry.matches(root, [nodes[0], nodes[0]]))
let third = SCNNode()
third.light = SCNLight()
third.light!.intensity = 0
nodes[0].addChildNode(third)
test("third dark child", !matched())
third.removeFromParentNode()
let panel = nodes[0], light = panel.light!
let pose = panel.transform, size = light.areaExtents, intensity = light.intensity
panel.simdPosition.x += 0.1
test("shift", !matched())
panel.transform = pose
light.areaExtents.x *= 0.5
test("area", !matched())
light.areaExtents = size
light.intensity = 0
test("off", !matched())
light.intensity = intensity
light.castsShadow = true
test("casts shadow", !matched())
light.castsShadow = false
test("restored rig", matched())

let guardSource = try load("guard")
let array = GuardComboContactArrayShader.replacingLocalBalls(in: guardSource)
let streamed = array.flatMap { StreamingClothIrradiance.replacingPolygon(in: $0) }
test("actual W30 predecessor", array == (try load("array")))
test("actual W30", streamed == (try load("N")))
let c1 = try load("field")
let h9 = ClothShadowProgram.replacingLocalBalls(in: c1)
test("actual C1 to H9", h9 == (try load("H9")))
test("H9 not W30", StreamingClothIrradiance.replacingPolygon(in: h9!) == nil)
let support = DailyClothSupportExperiment.State(request: .guardCombo, requested: true,
    effective: true, variant: DailyClothSupportExperiment.guardAlgorithmVersion, fallbackReason: nil,
    capacity: 16, profile: "R", sampling: "reference")
let context = R21Cloth.Context(enabled: true, page: .dailyClearance, recipe: .liveReference,
    supportsFloatFiltering: false, origin: .streamedW30, state: support, generatedSlots: 16,
    boundSlots: 16, uniformBytes: 256, hasStaticField: false, hasLTC: false, prototype: false,
    hasOtherProgram: false, twoReferencePanels: matched(),
    geometrySHA: "__G__", fragmentSHA: "__F__")
for (name,text) in [("guard",guardSource),("array",array!),("field",c1),("H9",h9!)] {
    test("preserve real " + name, R21Cloth.resolve(text, context: context) == text)
}
let b = R21Cloth.resolve(streamed, context: context)!
test("W71 surface", GuardComboContactArrayShader.sha256(b) == R21Cloth.candidate)
let cloth = SCNMaterial()
cloth.name = "TaiNi"
cloth.shaderModifiers = [.surface:b, .fragment:"keep"]
let payload = Data(count: 256)
cloth.setValue(payload as NSData, forKey:"contactUniforms")
let probe = cloth.copy() as! SCNMaterial
R21Entry.restore(probe)
test("probe N", probe.shaderModifiers?[.surface] == streamed)
test("live B", cloth.shaderModifiers?[.surface] == b)
test("fragment unchanged", probe.shaderModifiers?[.fragment] == "keep")
R21Entry.restore(cloth)
test("withdraw B", cloth.shaderModifiers?[.surface] == streamed)
test("binding unchanged", cloth.value(forKey:"contactUniforms") as? Data == payload)
for other in [array!, c1, h9!] {
    cloth.shaderModifiers = [.surface:other]
    R21Entry.restore(cloth)
    test("unowned " + String(GuardComboContactArrayShader.sha256(other).prefix(8)), cloth.shaderModifiers?[.surface] == other)
}
print(String(decoding: try JSONEncoder().encode(passed), as: UTF8.self))

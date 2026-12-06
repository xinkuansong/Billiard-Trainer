import XCTest
import SceneKit
import Metal
@testable import CuePhys

@MainActor
final class TableBrandingTests: XCTestCase {
    func testClothWordmarkStaysOnShortCushionInBothTopDownPaths() throws {
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        let table = try XCTUnwrap(scene.tableNode)
        let cloth = try XCTUnwrap(table.childNode(withName: TableBranding.clothNodeName, recursively: true))
        let bounds = cloth.boundingBox
        // Measured TaiNi top strip: x=-1.32281...-1.27925 m, local Z-up.
        XCTAssertGreaterThan(bounds.min.x, -1.32281)
        XCTAssertLessThan(bounds.max.x, -1.27925)
        XCTAssertEqual(bounds.min.y, -0.06, accuracy: 0.00001)
        XCTAssertEqual(bounds.max.y, 0.06, accuracy: 0.00001)
        XCTAssertEqual(bounds.min.z, 0.00015, accuracy: 0.00001)
        XCTAssertEqual(bounds.max.z, 0.00015, accuracy: 0.00001)
        for color in ClothColor.allCases {
            scene.applyClothColor(color)
            for mode in [AngleTrainingScene.CameraMode.topDown2D, .topDown2DRotated, .perspective3D] {
                scene.setCameraMode(mode, animated: false)
                XCTAssertFalse(cloth.isHidden)
                let copy = try XCTUnwrap(scene.makeTemporaryTopDownRenderScene().rootNode.childNode(withName: TableBranding.clothNodeName, recursively: true))
                XCTAssertFalse(copy.isHidden)
                XCTAssertFalse(copy.geometry === cloth.geometry)
                XCTAssertEqual(copy.geometry?.firstMaterial?.transparency, cloth.geometry?.firstMaterial?.transparency)
            }
        }
    }

    func testRenderClothWordmarkOnSixColorsAndCameraModes() throws {
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        scene.hideAllBalls(); XCTAssertTrue(scene.applyTableStyle(.charcoal))
        let table = try XCTUnwrap(scene.tableNode)
        let source = try XCTUnwrap(table.childNode(withName: "Plane_001", recursively: true))
        let cloth = try XCTUnwrap(table.childNode(withName: TableBranding.clothNodeName, recursively: true))
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode; renderer.delegate = scene.contactOcclusion
        func capture(_ name: String, size: CGSize = CGSize(width:1600,height:900)) {
            SCNTransaction.flush()
            _ = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
            let image = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
            let attachment = XCTAttachment(image:image); attachment.name=name; attachment.lifetime = .keepAlways; add(attachment)
        }
        for color in ClothColor.allCases {
            scene.applyClothColor(color)
            scene.setCameraMode(.topDown2D, animated:false)
            scene.cameraRig?.fitLandscapeTable(viewSize:CGSize(width:1600,height:900))
            capture("cloth-" + color.rawValue + "-top")
        }
        scene.applyClothColor(.green)
        cloth.isHidden = true; capture("cloth-green-before"); cloth.isHidden = false
        scene.setCameraMode(.topDown2DRotated, animated:false)
        scene.cameraRig?.fitRotatedTable(viewSize:CGSize(width:900,height:1600))
        capture("cloth-green-portrait",size:CGSize(width:900,height:1600))
        scene.setCameraMode(.perspective3D, animated:false)
        scene.cameraNode.camera?.usesOrthographicProjection = false
        scene.cameraNode.camera?.fieldOfView = 42
        scene.cameraNode.position = source.convertPosition(SCNVector3(-1.8,-0.25,0.5),to:nil)
        scene.cameraNode.look(at:source.convertPosition(SCNVector3(-1.30,0,0),to:nil))
        capture("cloth-green-closeup")
    }

    func testBrandingSurvivesThemesPocketExtractionAndCameraModes() throws {
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        let table = try XCTUnwrap(scene.tableNode)
        let root = try XCTUnwrap(table.childNode(withName: TableBranding.nodePrefix + "root", recursively: true))
        XCTAssertEqual(root.childNodes.count, 7)
        XCTAssertEqual(root.childNodes.reduce(0) { $0 + ($1.geometry?.elements.first?.primitiveCount ?? 0) }, 288)
        let markers = scene.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        XCTAssertEqual(markers.count, 6)
        for node in root.childNodes where TableBranding.pocketIndex(of: node) != nil {
            let index = try XCTUnwrap(PocketLeatherMarker.index(of: node))
            let bounds = node.boundingBox
            let center = SCNVector3((bounds.min.x+bounds.max.x)/2, (bounds.min.y+bounds.max.y)/2, (bounds.min.z+bounds.max.z)/2)
            let world = node.convertPosition(center, to: nil)
            let centers = AngleSceneCalculator.pocketPositions(surfaceY: scene.surfaceY)
            let nearest = centers.enumerated().min { a,b in
                hypot(a.element.x-world.x,a.element.z-world.z) < hypot(b.element.x-world.x,b.element.z-world.z)
            }!.offset
            XCTAssertEqual(index, nearest, "Branding must pick the same physical pocket")
        }
        for style in TableStyle.allCases + [.charcoal, .standard] {
            XCTAssertTrue(scene.applyTableStyle(style))
            scene.setCameraMode(.perspective3D, animated: false)
            XCTAssertFalse(root.isHidden)
            XCTAssertEqual(root.childNodes.count, 7, "No accumulation on repeated theme switches")
            scene.setPocketRoles(first: 0, second: 0)
            XCTAssertEqual(markers[0].style, .bothRoles)
            scene.setPocketRoles(first: nil, second: nil)
            XCTAssertEqual(markers[0].style, .original)
            scene.setCameraMode(.topDown2D, animated: false)
            XCTAssertTrue(root.isHidden)
            scene.setCameraMode(.perspective3D, animated: false)
            XCTAssertNil(scene.makeTemporaryTopDownRenderScene().rootNode.childNode(withName: TableBranding.nodePrefix + "root", recursively: true))
        }
    }

    func testPocketInkTracksRolesAndRestoresThemeWithoutChangingRailInk() throws {
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        let markers = scene.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        let table = try XCTUnwrap(scene.tableNode)
        let root = try XCTUnwrap(table.childNode(withName: TableBranding.nodePrefix + "root", recursively: true))
        let pocket = try XCTUnwrap(root.childNode(withName: TableBranding.nodePrefix + "pocket_0", recursively: false))
        let rail = try XCTUnwrap(root.childNode(withName: TableBranding.nodePrefix + "rail", recursively: false))
        let railInk = try XCTUnwrap(rail.geometry?.firstMaterial?.diffuse.contents as? UIColor)
        let dark = UIColor(red: 0.25, green: 0.22, blue: 0.18, alpha: 1)
        let green = UIColor(red: 26.0/255, green: 107.0/255, blue: 60.0/255, alpha: 1)
        let pale = UIColor(red: 0.88, green: 0.84, blue: 0.74, alpha: 1)
        for (style, expected) in [(TableStyle.charcoal, green), (.ivory, pale), (.walnut, dark), (.blossom, green), (.standard, pale)] {
            XCTAssertTrue(scene.applyTableStyle(style))
            scene.clearPocketHighlights()
            XCTAssertEqual(pocket.geometry?.firstMaterial?.diffuse.contents as? UIColor, expected)
            for role in PocketLeatherMarker.Style.allCases {
                markers[0].show(role, confirmsSelection: false)
                let ink = role == .original || role == .target ? expected : dark
                XCTAssertEqual(pocket.geometry?.firstMaterial?.diffuse.contents as? UIColor, ink, "\(style) / \(role)")
                XCTAssertEqual(rail.geometry?.firstMaterial?.diffuse.contents as? UIColor, railInk)
            }
            scene.setPracticePocketRoles(current: 0, next: 0)
            XCTAssertTrue(scene.applyTableStyle(.ivory))
            XCTAssertEqual(pocket.geometry?.firstMaterial?.diffuse.contents as? UIColor, dark)
            scene.clearPocketHighlights()
            XCTAssertEqual(pocket.geometry?.firstMaterial?.diffuse.contents as? UIColor, pale)
        }
    }

    func testRenderApprovedBrandingAcrossAllTableStyles() throws {
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        scene.setCameraMode(.perspective3D, animated: false)
        _ = scene.addPocketMarkers()
        let table = try XCTUnwrap(scene.tableNode)
        let source = try XCTUnwrap(table.childNode(withName: "Plane_001", recursively: true))
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode; renderer.delegate = scene.contactOcclusion
        scene.cameraNode.camera?.usesOrthographicProjection = false
        scene.cameraNode.camera?.fieldOfView = 42
        let poses: [(String,SCNVector3,SCNVector3)] = [
            ("whole",SCNVector3(3.6,-2.7,1.05),SCNVector3(0,0,-0.19)),
            ("rail",SCNVector3(-0.65,-1.9,0.40),SCNVector3(-0.65,-0.74,-0.07)),
            ("pocket",SCNVector3(1.80,-1.14,0.23),SCNVector3(1.368,-0.733,-0.060)),
            ("middle",SCNVector3(0.10,-1.40,0.20),SCNVector3(0,-0.77,-0.060))]
        func capture(_ name: String) throws {
            SCNTransaction.flush()
            let size=CGSize(width:1600,height:1000)
            _ = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
            let im=renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
            XCTAssertEqual(im.cgImage?.width,1600)
            let attachment=XCTAttachment(image:im);attachment.name=name;attachment.lifetime = .keepAlways;add(attachment)
        }
        for style in TableStyle.allCases {
            scene.clearPocketHighlights()
            XCTAssertTrue(scene.applyTableStyle(style))
            for (name,eye,target) in poses {
                scene.cameraNode.position=source.convertPosition(eye,to:nil)
                scene.cameraNode.look(at:source.convertPosition(target,to:nil))
                try capture("branding-\(style.rawValue)-\(name)")
            }
            // The last camera frames middle pocket 5 and its actual role backgrounds.
            scene.setPocketRoles(first:5,second:nil,confirmsSelection:false)
            try capture("branding-\(style.rawValue)-single-role")
            scene.setPocketRoles(first:5,second:5,confirmsSelection:false)
            try capture("branding-\(style.rawValue)-both-roles")
            scene.clearPocketHighlights()
            try capture("branding-\(style.rawValue)-cleared")
        }
    }
}

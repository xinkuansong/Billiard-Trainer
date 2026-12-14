"""Single Swift unit with real iOS framework headers. No app build, output binary or device."""
import subprocess, tempfile, pathlib
from prepare20 import generate,here
stubs="""
import SceneKit
import UIKit
enum View20 { case thirdPerson, firstPerson }
enum Recipe20:String {case liveReference}
final class Rig20 {var playerView=View20.thirdPerson}
final class Stick20 {let rootNode=SCNNode()}
final class Contact20:NSObject,SCNSceneRendererDelegate {func updateClonedPositions(){}}
final class AngleTrainingScene:SCNScene {
    var declaredRenderRecipe:Recipe20?
    var renderingProfile=Recipe20.liveReference
    var closeupViewport:SCNView?
    var cameraRig:Rig20?
    var tableNode:SCNNode?
    var cameraNode:SCNNode!
    var allBallNodes=[String:SCNNode]()
    var contactOcclusion:Contact20?
    var cueStick:Stick20?
}
@MainActor final class PositionPlayViewModel {
    var scene=AngleTrainingScene()
    func requestPlayerView(_ mode:View20)->Bool {true}
    func freezeR20(){}
}
"""
if __name__=='__main__':
    sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
    unit=stubs.encode()+generate()['LampBench.swift']
    with tempfile.TemporaryDirectory(dir=here) as cache:
        subprocess.run(['xcrun','swiftc','-frontend','-typecheck','-D','DEBUG','-swift-version','5',
            '-target','arm64-apple-ios17.0','-sdk',sdk,'-module-cache-path',cache,
            '-suppress-warnings','-'],input=unit,check=True)

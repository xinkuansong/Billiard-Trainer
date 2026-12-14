import Combine

enum Draw45 {
    static let isolated = ProcessInfo.processInfo.arguments.contains("-w45Hidden")
    @MainActor static var observers = Set<AnyCancellable>()
    @MainActor static func listen(_ vm: PositionPlayViewModel) {
        vm.objectWillChange.sink { _ in note("publish") }.store(in:&observers)
        vm.$freeAimDir.dropFirst().sink { _ in note("aim") }.store(in:&observers)
        vm.$isComputing.dropFirst().sink { v in note(v ? "busy" : "ready") }.store(in:&observers)
        vm.$isFeasible.dropFirst().sink { v in note(v ? "valid" : "invalid") }.store(in:&observers)
    }
    static func note(_ name:String){
        let m=Mark36()
        guard m.started>0 else{return}
        LampMotion.shared.log(["k":"ui44","name":name,"t":m.started,"main":Thread.isMainThread])
    }
    @MainActor static func state(_ vm:PositionPlayViewModel,_ kind:String) {
        let s=vm.scene
        let m=Mark36()
        guard m.started>0 else{return}
        LampMotion.shared.log(["k":"state45","t":m.started,"where":kind,
            "daily":s.tablePreferencePage == .dailyClearance, "view3D":vm.cameraMode == .perspective3D,
            "configured":s.tablePreferences != nil, "enabled":s.tablePreferences?.enabled(.closeup) ?? UserPreferences.shared.showAimCloseup,
            "observers":s.closeupRenderUpdates.observerCount,"assist":vm.showsShotAssists,
            "present":vm.closeupSnapshot != nil,"solid":vm.closeupSnapshot?.cueSolidPath.count ?? -1,
            "dashed":vm.closeupSnapshot?.cueDashedPath.count ?? -1,"hasGhost":vm.closeupSnapshot?.ghost != nil])
    }
    @MainActor static func overlay(_ enabled:Bool,_ visible:Bool,_ present:Bool) {
        let m=Mark36()
        guard m.started>0 else{return}
        LampMotion.shared.log(["k":"hud45","t":m.started,"enabled":enabled,"visible":visible,"present":present])
    }
    @MainActor static func done() {
        observers.removeAll()
        LampMotion.shared.write("probe45",["isolated":isolated])
    }
}

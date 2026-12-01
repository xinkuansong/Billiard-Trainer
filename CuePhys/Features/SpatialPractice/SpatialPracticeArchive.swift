import Foundation
import CryptoKit

/// Small synchronous drafts, immutable background-written shot files, one current
/// writer per owner/namespace. No legacy page or cloud store consumes this format.
@MainActor
final class SpatialPracticeArchive {
    typealias Record = SpatialPracticeRecord
    private struct Draft:Codable {
        var version=2
        let owner:String
        var record:Record // lastShot is always nil here
        let historyID:UUID?
    }
    private static var writers:[String:UUID]=[:]
    private struct SettledHandoff {
        let id: UUID
        let record: Record
    }
    // One accepted, settled shot per owner/namespace while its async file write
    // drains after leaving the page. Removed on durable commit or next entry.
    private static var settledHandoffs: [String: SettledHandoff] = [:]
    private let token=UUID()
    private let defaults:UserDefaults
    private let root:URL
    private let namespace:String
    private var owner=""
    private var active=false
    private var committedID:UUID?
    private var readyID:UUID?
    private var pendingID:UUID?
    private var generation=UUID()
    private var latest:Record?
    private var migratingHistory=false
    private var operation:Task<Result<Void,Error>,Never>?
    private var completion:Task<Void,Never>?
    private var cleanup:Task<Void,Never>?
    private var cleanupGeneration=UUID()
    private var validDraft = false
    var onError:((String?)->Void)?
    var isActiveWriter:Bool { ownsWriter }
    #if DEBUG
    private(set) var historyEncodeCount=0
    var pendingHistory:Bool { pendingID != nil }
    var committedHistoryID:UUID? { committedID }
    var pendingCleanup:Bool { cleanup != nil }
    private static var diagnosticEvents:[String]=[]
    var diagnosticTrace:[String] { Self.diagnosticEvents }
    #endif
    private func trace(_ event:String) {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-masseJump.probe") else {return}
        Self.diagnosticEvents.append(String(format:"%.3f",ProcessInfo.processInfo.systemUptime)+" "+String(token.uuidString.prefix(8))+" "+event)
        if Self.diagnosticEvents.count>80 {Self.diagnosticEvents.removeFirst(Self.diagnosticEvents.count-80)}
        #endif
    }
    init(defaults:UserDefaults,root:URL? = nil) {
        self.defaults=defaults
        let key="spatialPractice.archiveNamespace"
        if let value=defaults.string(forKey:key),UUID(uuidString:value) != nil { namespace=value }
        else { let value=UUID().uuidString;namespace=value;defaults.set(value,forKey:key) }
        self.root=(root ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("CuePhys/SpatialPractice")).appendingPathComponent(namespace)
    }
    private var writerKey:String { root.path+"/"+owner }
    private var ownsWriter:Bool { active && Self.writers[writerKey]==token }
    var draftKey:String { "spatialPractice.v2."+owner }
    private var legacyKey:String { "spatialPractice.v1."+owner }
    private var directory:URL {
        let hash=SHA256.hash(data:Data(owner.utf8)).map { String(format:"%02x",$0) }.joined()
        return root.appendingPathComponent(hash)
    }
    func historyURL(_ id:UUID)->URL { directory.appendingPathComponent(id.uuidString+".plist") }
    private func preserve(_ data:Data,key:String) {
        let backup=key+".unreadable"
        if let old=defaults.data(forKey:backup),old != data { defaults.set(data,forKey:backup+"."+UUID().uuidString) }
        else { defaults.set(data,forKey:backup) }
    }
    func begin(owner:String)->Record? {
        end();self.owner=owner;active=true;Self.writers[writerKey]=token
        trace("begin")
        committedID=nil;readyID=nil;latest=nil;migratingHistory=false;validDraft=false;onError?(nil)
        if let handoff = Self.settledHandoffs.removeValue(forKey: writerKey),
           handoff.record.valid, let shot = handoff.record.lastShot {
            latest = handoff.record; migratingHistory = true
            prepare(shot)
            return handoff.record
        }
        if let data=defaults.data(forKey:draftKey) {
            do {
                let draft=try PropertyListDecoder().decode(Draft.self,from:data)
                guard draft.version==2,draft.owner==owner,draft.record.lastShot == nil,draft.record.valid else {
                    throw CocoaError(.coderReadCorrupt)
                }
                var record=draft.record
                if let id=draft.historyID {
                    do {
                        let shot=try PropertyListDecoder().decode(Record.Shot.self,from:Data(contentsOf:historyURL(id)))
                        guard shot.id==id,Record.validShot(shot) else { throw CocoaError(.coderReadCorrupt) }
                        record.lastShot=shot;committedID=id;readyID=id;validDraft=true
                    } catch {
                        preserve(data,key:draftKey)
                        onError?("上一杆轨迹无法读取，已保留原记录；当前球形仍可练习")
                    }
                }
                if draft.historyID == nil { validDraft=true }
                latest=record
                if validDraft { retireMigratedLegacy(); scheduleCleanup() }
                return record
            } catch {
                preserve(data,key:draftKey)
                onError?("练习记录无法读取，已保留备份并载入示例")
                return nil
            }
        }
        if let data=defaults.data(forKey:legacyKey) {
            do {
                var record=try PropertyListDecoder().decode(Record.self,from:data)
                guard record.valid else { throw CocoaError(.coderReadCorrupt) }
                // Preserve v1 until the v2 draft and its original shot are durable.
                if defaults.data(forKey:legacyKey+".preserved") == nil { defaults.set(data,forKey:legacyKey+".preserved") }
                record.migrateRecoveredBoard();latest=record
                // Publish the v2 pointer only after its shot file is durable.
                if let shot=record.lastShot { migratingHistory=true;prepare(shot) } else { save(record) }
                return record
            } catch {
                preserve(data,key:legacyKey)
                onError?("旧练习记录无法读取，已保留备份并载入示例")
            }
        }
        return nil
    }
    func save(_ record:Record) {
        trace("save owns=\(ownsWriter) desired=\(record.lastShot?.id.uuidString ?? "nil") ready=\(readyID?.uuidString ?? "nil")")
        guard ownsWriter else { return }
        latest=record
        let desired=record.lastShot?.id
        let reference:UUID?
        if desired == nil { reference=nil }
        else if desired==readyID || desired==committedID { reference=desired }
        else { reference=committedID }
        if migratingHistory,let shot=record.lastShot,desired != reference { prepare(shot);return }
        migratingHistory=false
        var small=record;small.lastShot=nil;small.version=2
        guard small.valid else { onError?("球形记忆保存失败，请检查输入后重试");return }
        do {
            let encoder=PropertyListEncoder();encoder.outputFormat = .binary
            let data=try encoder.encode(Draft(owner:owner,record:small,historyID:reference))
            defaults.set(data,forKey:draftKey)
            let previous=committedID,wasValid=validDraft;committedID=reference
            validDraft=true
            retireMigratedLegacy()
            if desired == nil {
                // A reset/replaced board has no consumer for a prepared replay.
                // A late detached write is reclaimed by its completion below.
                cancelPending()
                if let readyID, readyID != reference { removeHistory(readyID) }
                readyID=nil
            }
            // A cleared durable pointer no longer needs its old prepared copy.
            // A different ready shot may still be playing and remains protected.
            if let previous, previous != reference, readyID == previous { readyID=nil }
            if let previous,previous != reference,previous != readyID { removeHistory(previous) }
            if !wasValid || previous != reference { scheduleCleanup() }
        } catch { onError?("球形记忆保存失败，将在下次操作时重试") }
        if let shot=record.lastShot,desired != reference { prepare(shot) }
    }
    /// Called when the immutable shot is accepted for playback, so encoding can
    /// finish during motion. The history pointer remains unchanged until settlement.
    func prepare(_ shot:Record.Shot) {
        trace("prepare owns=\(ownsWriter) id=\(shot.id)")
        guard ownsWriter,shot.id != readyID,shot.id != committedID,shot.id != pendingID else { return }
        cancelPending()
        let id=shot.id,request=UUID(),file=historyURL(shot.id)
        generation=request;pendingID=id
        #if DEBUG
        historyEncodeCount += 1
        #endif
        let work=Task.detached(priority:.utility) { ()->Result<Void,Error> in
            do {
                try Task.checkCancellation()
                guard Record.validShot(shot) else { throw CocoaError(.coderInvalidValue) }
                let encoder=PropertyListEncoder();encoder.outputFormat = .binary
                let data=try encoder.encode(shot)
                try Task.checkCancellation()
                try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
                try data.write(to:file,options:.atomic)
                return .success(())
            } catch { return .failure(error) }
        }
        operation=work
        completion=Task { [weak self] in
            let result=await work.value
            self?.trace("completion owns=\(self?.ownsWriter ?? false) current=\(self?.generation==request) result=\(result)")
            guard let self,self.ownsWriter else { return }
            guard self.generation==request else {
                self.scheduleCleanup()
                return
            }
            self.pendingID=nil;self.operation=nil;self.completion=nil
            switch result {
            case .success:
                self.onError?(nil)
                let previous=self.readyID;self.readyID=id
                if let latest=self.latest,latest.lastShot?.id==id { self.save(latest) }
                if let previous,previous != id,previous != self.committedID { self.removeHistory(previous) }
            case .failure(let error):
                if !(error is CancellationError) { self.onError?("上一杆保存失败，将在下次操作时重试") }
            }
        }
    }
    private func removeHistory(_ id:UUID) {
        let file=historyURL(id)
        guard FileManager.default.fileExists(atPath:file.path) else { return }
        do { try FileManager.default.removeItem(at:file) }
        catch { NSLog("SpatialPractice archive cleanup failed: %@",String(describing:error)) }
    }
    private func retireMigratedLegacy() {
        guard ownsWriter, validDraft else { return }
        // These are obsolete copies of a playground working state, not training
        // results. Unknown/corrupt diagnostic backups remain untouched.
        for key in [legacyKey, legacyKey + ".preserved"] {
            guard let data = defaults.data(forKey: key) else { continue }
            do {
                let record = try PropertyListDecoder().decode(Record.self, from: data)
                guard record.valid else { continue }
                defaults.removeObject(forKey: key)
            } catch { PracticeRecoveryDiagnostics.record(error, stage: "spatial.legacyRetention") }
        }
    }
    private func cancelPending() {
        generation=UUID();operation?.cancel();completion?.cancel();operation=nil;completion=nil;pendingID=nil
    }
    func end(preservingSettledShot: Bool = false) {
        guard active else { return }
        trace("end pending=\(pendingID?.uuidString ?? "nil") committed=\(committedID?.uuidString ?? "nil")")
        cleanupGeneration=UUID();cleanup?.cancel();cleanup=nil
        if preservingSettledShot, ownsWriter, let record = latest,
           let id = record.lastShot?.id, id == pendingID, let work = operation {
            let key = writerKey, draft = draftKey, owner = self.owner, token = self.token, defaults = self.defaults
            let oldFile = committedID.flatMap { $0 == id ? nil : historyURL($0) }
            if let readyID, readyID != id, readyID != committedID { removeHistory(readyID) }
            let request = UUID()
            Self.settledHandoffs[key] = .init(id: request, record: record)
            generation = UUID(); completion?.cancel(); completion = nil
            operation = nil; pendingID = nil; active = false
            Task {
                let result = await work.value
                // A reopened page adopts the handoff and removes this request;
                // it alone may publish any subsequent board or replay pointer.
                guard Self.writers[key] == token, Self.settledHandoffs[key]?.id == request else { return }
                defer { if Self.writers[key] == token { Self.writers.removeValue(forKey: key) } }
                do {
                    try result.get()
                    var small = record; small.lastShot = nil; small.version = 2
                    guard small.valid else { throw CocoaError(.coderInvalidValue) }
                    let encoder = PropertyListEncoder(); encoder.outputFormat = .binary
                    defaults.set(try encoder.encode(Draft(owner: owner, record: small, historyID: id)), forKey: draft)
                    Self.settledHandoffs.removeValue(forKey: key)
                    if let oldFile, FileManager.default.fileExists(atPath: oldFile.path) {
                        try FileManager.default.removeItem(at: oldFile)
                    }
                } catch { PracticeRecoveryDiagnostics.record(error, stage: "spatial.settledExit") }
            }
            return
        }
        if ownsWriter,let readyID,readyID != committedID { removeHistory(readyID) }
        cancelPending()
        if Self.writers[writerKey]==token { Self.writers.removeValue(forKey:writerKey) }
        active=false
    }
    /// Reclaims recognizable orphan recordings after a crash/interrupted write.
    /// Directory enumeration and payload validation stay off the main actor;
    /// final reference checks and one unlink are serialized with pointer changes.
    private func scheduleCleanup() {
        guard cleanup == nil, ownsWriter, validDraft else { return }
        let folder=directory,request=UUID();cleanupGeneration=request
        cleanup=Task { [weak self] in
            let files=await Task.detached(priority:.utility) { ()->[URL] in
                guard FileManager.default.fileExists(atPath:folder.path) else { return [] }
                do { return try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.isRegularFileKey],options:[.skipsHiddenFiles]) }
                catch { NSLog("SpatialPractice cleanup enumeration failed: %@",String(describing:error));return [] }
            }.value
            defer { if self?.cleanupGeneration == request { self?.cleanup=nil } }
            for file in files {
                guard !Task.isCancelled,let self,self.ownsWriter,self.validDraft else { return }
                guard file.pathExtension == "plist",let id=UUID(uuidString:file.deletingPathExtension().lastPathComponent),
                      ![self.committedID,self.readyID,self.pendingID,self.latest?.lastShot?.id].contains(id) else { continue }
                let recognized=await Task.detached(priority:.utility) { ()->Bool in
                    do {
                        guard try file.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile == true else { return false }
                        let shot=try PropertyListDecoder().decode(Record.Shot.self,from:Data(contentsOf:file))
                        return shot.id == id && Record.validShot(shot)
                    } catch { return false } // Unknown/corrupt files are preserved.
                }.value
                guard !Task.isCancelled,self.ownsWriter,self.validDraft else { return }
                if recognized && ![self.committedID,self.readyID,self.pendingID,self.latest?.lastShot?.id].contains(id) {
                    self.removeHistory(id)
                }
                await Task.yield()
            }
        }
    }
    deinit { operation?.cancel();completion?.cancel();cleanup?.cancel() }
}

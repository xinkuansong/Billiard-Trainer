import Foundation
import SQLite3
import CryptoKit
enum ReplayScaleSQL {
    static func require(_ value: Bool, _ detail: String) throws {
        guard value else { throw NSError(domain: "V78.replay." + detail, code: 1) }
    }
    static func read(_ db: OpaquePointer, _ sql: String, body: (OpaquePointer) throws -> Void) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw NSError(domain: "V78.replay.SQL", code: 1, userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db)), "sql": sql])
        }
        defer { sqlite3_finalize(statement) }
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { break }
            guard status == SQLITE_ROW else { throw NSError(domain: "V78.phone.SQLstep", code: Int(status), userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db)), "sql": sql]) }; try body(statement)
        }
    }
    static func blob(_ s: OpaquePointer, _ column: Int32) -> Data {
        let count = Int(sqlite3_column_bytes(s, column))
        return count == 0 ? Data() : Data(bytes: sqlite3_column_blob(s, column)!, count: count)
    }
    static func hash(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    static func rows(_ db: OpaquePointer, _ table: String, schema: String) throws -> [Int64: String] {
        var result: [Int64: String] = [:]
        try read(db, "SELECT * FROM \(schema).\"\(table)\"") { s in
            var fields: [String: String] = [:], id: Int64 = -1
            for i in 0..<sqlite3_column_count(s) {
                let name = String(cString: sqlite3_column_name(s, i))
                if name == "Z_PK" { id = sqlite3_column_int64(s, i) }
                if name == "Z_OPT" || (table == "ZTRAININGSESSION" && name == "ZSOURCEPAYLOADSNAPSHOT") { continue }
                let value: String
                switch sqlite3_column_type(s, i) {
                case SQLITE_INTEGER: value = "i:\(sqlite3_column_int64(s, i))"
                case SQLITE_FLOAT: value = "f:\(sqlite3_column_double(s, i).bitPattern)"
                case SQLITE_TEXT: value = "t:" + String(cString: sqlite3_column_text(s, i))
                case SQLITE_BLOB: value = "b:" + hash(blob(s, i))
                default: value = "null"
                }
                fields[name] = value
            }
            result[id] = hash(try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys))
        }
        return result
    }
    static func unpack(_ data: Data) throws -> [String: Any] {
        let compressed = ["SP01", "TB01", "3B01", "BP01", "KP01", "KB01", "DP01", "SQ01"].contains(String(data: data.prefix(4), encoding: .utf8) ?? "")
        let raw = compressed ? try (Data(data.dropFirst(4)) as NSData).decompressed(using: .lzfse) as Data : data
        guard let tree = try JSONSerialization.jsonObject(with: raw) as? [String: Any] else { throw NSError(domain: "V78.replay.JSON", code: 1) }
        return tree
    }
    // Independent allowlist based on lifecycle, never calls the production editor.
    static func facts(_ input: [String: Any], kind: String) -> NSDictionary {
        var value = input
        let closed = input["status"] as? String != "active"
        func strip(_ object: Any?, keys: [String]) -> Any? {
            guard var object = object as? [String: Any] else { return object }
            for key in keys { object.removeValue(forKey: key) }; return object
        }
        let planar = ["trajectory", "frames", "captures", "sounds", "replayDiscarded"]
        let display = ["initialPoses", "finalPoses", "viewBookmark", "shotBookmark"]
        if kind == "separationPractice" {
            let questions = input["questions"] as? [[String: Any]] ?? []
            let cursor = input["cursor"] as? Int ?? -1
            let current = questions.indices.contains(cursor) ? questions[cursor]["id"] as? String : nil
            value["attempts"] = (input["attempts"] as? [[String: Any]])?.map { row -> Any in
                closed || row["questionID"] as? String != current ? strip(row, keys: planar)! : row
            }
            if closed { value["latestShot"] = strip(value["latestShot"], keys: planar) }
        } else if closed, var latest = value["latestShot"] as? [String: Any] {
            latest["physical"] = strip(latest["physical"], keys: ["jumpPractice", "massePractice"].contains(kind) ? ["paths", "sounds", "camera", "replayDiscarded"] : planar)
            value["latestShot"] = latest
        }
        if closed {
            for key in ["jumpPractice", "massePractice"].contains(kind) ? ["bookmark"] : display { value.removeValue(forKey: key) }
            if kind == "threeBallPractice", var checkpoint = value["firstStageCheckpoint"] as? [String: Any] {
                for key in display { checkpoint.removeValue(forKey: key) }
                if var shot = checkpoint["shot"] as? [String: Any] { shot["physical"] = strip(shot["physical"], keys: planar); checkpoint["shot"] = shot }
                value["firstStageCheckpoint"] = checkpoint
            }
        }
        return value as NSDictionary
    }
}

func open(_ path: String) throws -> OpaquePointer {
 var ptr: OpaquePointer?
 try ReplayScaleSQL.require(sqlite3_open_v2(path, &ptr, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, "open")
 return ptr!
}
do {
let original = try open(CommandLine.arguments[1]), candidate = try open(CommandLine.arguments[2])
var tables: [String] = []
try ReplayScaleSQL.read(candidate, "SELECT name FROM sqlite_master WHERE type='table' AND name GLOB 'Z*'") { st in
 let t = String(cString: sqlite3_column_text(st,0))
 if !["Z_METADATA","Z_PRIMARYKEY","Z_MODELCACHE","ZTRAININGREADRECORD","ZSYNCPENDINGITEM"].contains(t) { tables.append(t) }
}
try ReplayScaleSQL.require(tables.count == 10,"tenBusinessTables")
for t in tables {
 try ReplayScaleSQL.require(try ReplayScaleSQL.rows(original,t,schema:"main") == ReplayScaleSQL.rows(candidate,t,schema:"main"),"exactBusiness/"+t)
}
func payloads(_ db: OpaquePointer) throws -> [Int64:(String,Data)] {
 var result: [Int64:(String,Data)] = [:]
 try ReplayScaleSQL.read(db,"SELECT Z_PK,ZKIND,ZSOURCEPAYLOADSNAPSHOT FROM ZTRAININGSESSION") { st in
  result[sqlite3_column_int64(st,0)] = (String(cString: sqlite3_column_text(st,1)),ReplayScaleSQL.blob(st,2))
 }
 return result
}
let before = try payloads(original), after = try payloads(candidate)
var changes = 0, bytes = 0
for (id,(kind,a)) in before {
 let b = after[id]!.1
 if a == b { continue }
 try ReplayScaleSQL.require(["separationPractice","bankPractice","kickPractice","kBallPractice","defensePractice","twoBallPractice","threeBallPractice","jumpPractice","massePractice"].contains(kind),"allowedKind")
 try ReplayScaleSQL.require(ReplayScaleSQL.facts(try ReplayScaleSQL.unpack(a),kind:kind) == ReplayScaleSQL.facts(try ReplayScaleSQL.unpack(b),kind:kind),"payloadFacts")
 try ReplayScaleSQL.require(b.count < a.count,"shrunk")
 changes += 1; bytes += a.count-b.count
}
print("{\"passed\":true,\"businessTablesExact\":\(tables.count),\"changedPayloads\":\(changes),\"bytesRemoved\":\(bytes),\"queueScope\":\"reported separately for online sync\"}")
sqlite3_close(original);sqlite3_close(candidate)

} catch {
    fputs("Phone business audit failed: \(error)\n", stderr)
    exit(1)
}

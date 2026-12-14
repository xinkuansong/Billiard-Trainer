// Read-only diagnostic snapshot of every business table, including plan/state domains.
import Foundation
import SQLite3
import CryptoKit

enum V78SQLiteAudit {
    static func snapshot(_ url: URL, perRow: Bool = false) throws -> [String:String] {
        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path,&db,SQLITE_OPEN_READONLY,nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }; throw NSError(domain:"V78.sqlite.open",code:1)
        }
        defer { sqlite3_close(db) }
        func read(_ sql: String, consume: (OpaquePointer) throws -> Void) throws {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db,sql,-1,&statement,nil) == SQLITE_OK, let statement else { throw NSError(domain:"V78.sqlite.prepare",code:1) }
            defer { sqlite3_finalize(statement) }
            while true {
                let status = sqlite3_step(statement)
                if status == SQLITE_DONE { break }
                guard status == SQLITE_ROW else { throw NSError(domain:"V78.sqlite.step",code:Int(status)) }
                try consume(statement)
            }
        }
        var tables: [String] = []
        try read("SELECT name FROM sqlite_master WHERE type='table' AND name GLOB 'Z*'") { s in
            let name = String(cString:sqlite3_column_text(s,0))
            if !["Z_METADATA","Z_PRIMARYKEY","Z_MODELCACHE","ZTRAININGREADRECORD"].contains(name) { tables.append(name) }
        }
        var result: [String:String] = [:]
        for table in tables.sorted() {
            // Read names from SQLite, and quote them as identifiers.
            let escaped = table.replacingOccurrences(of:"\"",with:"\"\"")
            var rowHashes: [String] = []
            try read("SELECT * FROM \"" + escaped + "\"") { s in
                var fields: [String:String] = [:]
                for column in 0..<sqlite3_column_count(s) {
                    let name = String(cString:sqlite3_column_name(s,column))
                    // SQLite row IDs/relations remain exact. Z_OPT is framework revision metadata.
                    if name == "Z_OPT" { continue }
                    let value: String
                    switch sqlite3_column_type(s,column) {
                    case SQLITE_INTEGER: value = "i:"+String(sqlite3_column_int64(s,column))
                    case SQLITE_FLOAT: value = "f:"+String(sqlite3_column_double(s,column).bitPattern)
                    case SQLITE_TEXT: value = "t:"+String(cString:sqlite3_column_text(s,column))
                    case SQLITE_BLOB:
                        let count = Int(sqlite3_column_bytes(s,column))
                        let data = count == 0 ? Data() : Data(bytes:sqlite3_column_blob(s,column)!,count:count)
                        value = "b:\(count):"+TabPerformanceFixture.hash(data)
                    default: value = "null"
                    }
                    fields[name] = value
                }
                let hash = try V78MixedReadAudit.digest(fields)
                if perRow {
                    guard let primaryKey = fields["Z_PK"] else { throw NSError(domain: "V78.sqlite.primaryKey", code: 1) }
                    result[table + "/" + primaryKey] = hash
                } else { rowHashes.append(hash) }
            }
            if !perRow { result[table] = try V78MixedReadAudit.digest(rowHashes.sorted()) + ":" + String(rowHashes.count) }
        }
        return result
    }
}

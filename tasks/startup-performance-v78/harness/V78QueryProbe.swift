// Isolated SwiftData API counters; returned rows are not SQLite scanned rows.
import Foundation
import SwiftData
import Darwin

enum V78QueryProbe {
    private static let lock = NSLock()
    private static var calls: [String:Int] = [:], rows: [String:Int] = [:], milliseconds: [String:Double] = [:]
    static func reset() { lock.lock(); defer { lock.unlock() }; calls=[:];rows=[:];milliseconds=[:] }
    private static func record(_ name: String, count: Int, start: Double) {
        let ms = (ProcessInfo.processInfo.systemUptime-start)*1000
        lock.lock();defer { lock.unlock() }
        calls[name,default:0] += 1; rows[name,default:0] += count; milliseconds[name,default:0] += ms
    }
    static var snapshot: [String:Any] {
        lock.lock();defer { lock.unlock() }
        return ["calls":calls,"returnedRows":rows,"inclusiveMilliseconds":milliseconds]
    }
    static func fetch<T:PersistentModel>(_ context:ModelContext,_ descriptor:FetchDescriptor<T>) throws -> [T] {
        let start=ProcessInfo.processInfo.systemUptime
        let values=try context.fetch(descriptor)
        record("fetch/"+String(describing:T.self),count:values.count,start:start);return values
    }
    static func fetch<T:PersistentModel>(_ context:ModelContext,_ descriptor:FetchDescriptor<T>,batchSize:Int) throws -> FetchResultsCollection<T> {
        let start=ProcessInfo.processInfo.systemUptime
        let values=try context.fetch(descriptor,batchSize:batchSize)
        // Lazy result count is intentionally not traversed as probe work.
        record("collection/"+String(describing:T.self),count:0,start:start);return values
    }
    static func fetchCount<T:PersistentModel>(_ context:ModelContext,_ descriptor:FetchDescriptor<T>) throws -> Int {
        let start=ProcessInfo.processInfo.systemUptime
        let count=try context.fetchCount(descriptor)
        record("count/"+String(describing:T.self),count:1,start:start);return count
    }
    static func fetchIdentifiers<T:PersistentModel>(_ context:ModelContext,_ descriptor:FetchDescriptor<T>) throws -> [PersistentIdentifier] {
        let start=ProcessInfo.processInfo.systemUptime
        let values=try context.fetchIdentifiers(descriptor)
        record("identifiers/"+String(describing:T.self),count:values.count,start:start);return values
    }
    static var memory: [String:UInt64] {
        var info=task_vm_info_data_t()
        var count=mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let status=withUnsafeMutablePointer(to:&info) { pointer in
            pointer.withMemoryRebound(to:integer_t.self,capacity:Int(count)) {
                task_info(mach_task_self_,task_flavor_t(TASK_VM_INFO),$0,&count)
            }
        }
        return ["status":UInt64(status),"footprintBytes":info.phys_footprint,"residentBytes":info.resident_size]
    }
}

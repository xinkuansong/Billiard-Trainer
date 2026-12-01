import Foundation
import SwiftData

@MainActor enum HistoryCognitiveDetailLoader {
    static func load(id: UUID, ownerKey: String, context: ModelContext) throws -> CognitiveSessionItem? {
        var request = FetchDescriptor<TrainingSession>(predicate: #Predicate {
            $0.id == id && $0.ownerKey == ownerKey && $0.kind == "cognitive"
        })
        request.fetchLimit = 1
        guard let session = try context.fetch(request).first else { return nil }
        let answers = try context.fetch(FetchDescriptor<AngleTestResult>(predicate: #Predicate {
            $0.ownerKey == ownerKey && $0.sessionId == id
        }, sortBy: [SortDescriptor(\.date)]))
        return CognitiveSessionItem.make(session: session, results: answers)
    }
}

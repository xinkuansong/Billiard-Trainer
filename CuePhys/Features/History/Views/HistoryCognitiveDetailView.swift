import SwiftUI
import SwiftData

struct HistoryCognitiveDetailView: View {
    let id: UUID
    let ownerKey: String
    @Environment(\.modelContext) private var context
    @Environment(TrainingReadService.self) private var readService
    @Environment(\.cueLanguage) private var language
    @State private var value: CognitiveSessionItem?
    @State private var failed = false
    @State private var loaded = false
    @State private var retry = 0

    var body: some View {
        Group {
            if let value { AngleSessionDetailView(session: value) }
            else if failed {
                BTEmptyState(icon: "exclamationmark.triangle", title: language.text(.historyLoadFailed),
                    subtitle: language.text(.historyLoadRetry), actionTitle: language.text(.accountRetry)) { retry += 1 }
            } else if loaded {
                BTEmptyState(icon: "clock", title: language.text(.historyMissingRecordTitle),
                    subtitle: language.text(.historyReturnToRecords))
            } else { ProgressView() }
        }
        .task(id: "\(id)|\(ownerKey)|\(readService.sourceRevision)|\(retry)") {
            do {
                let result = try HistoryCognitiveDetailLoader.load(id: id, ownerKey: ownerKey, context: context)
                try Task.checkCancellation()
                value = result; failed = false; loaded = true
            } catch is CancellationError { }
            catch { value = nil; failed = true; loaded = true }
        }
    }
}

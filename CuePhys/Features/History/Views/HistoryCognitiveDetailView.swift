import SwiftUI
import SwiftData

struct HistoryCognitiveDetailView: View {
    let id: UUID
    let ownerKey: String
    @Environment(\.modelContext) private var context
    @Environment(TrainingReadService.self) private var readService
    @State private var value: CognitiveSessionItem?
    @State private var failed = false
    @State private var loaded = false
    @State private var retry = 0

    var body: some View {
        Group {
            if let value { AngleSessionDetailView(session: value) }
            else if failed {
                BTEmptyState(icon: "exclamationmark.triangle", title: "加载失败",
                    subtitle: "无法读取这条记录，请重试", actionTitle: "重试") { retry += 1 }
            } else if loaded {
                BTEmptyState(icon: "clock", title: "记录已不存在", subtitle: "请返回后重新查看训练记录")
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

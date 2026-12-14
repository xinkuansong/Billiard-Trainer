# D05 源码证据摘录

基线 c9a35029451b7648a63532272dfed29173fceeea。仅代码事实；未运行任何测试、设备、数据库或 API。各摘录均来自本次实际阅读，测试文件仅声明所列已读区间。

## D05-E01

### CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift

SHA-256: `f2f9e901aa2f2bd922beaa43dcd1ce0c8587ab3ec0030bffd3c632b8ca18a972`

```text
4: @MainActor
5: protocol BankPracticeRepository: TrainingPracticeWriteAccess {
6:     var ownerKey: String { get }
7:     func save(_ record: BankPracticeRecord) throws
8:     func saveAtomically(_ records: [BankPracticeRecord]) throws
9:     func resumable(is3D: Bool) throws -> BankPracticeRecord?
10:     func resumable(is3D: Bool, compatible: (BankPracticeRecord) -> Bool) throws -> BankPracticeRecord?
11:     func recovery(is3D: Bool, compatible: (BankPracticeRecord) -> Bool) throws -> PracticeRecoveryResult<BankPracticeRecord>
12: }
29: @MainActor
30: final class LocalBankPracticeRepository: BankPracticeRepository {
107:     func resumable(is3D: Bool) throws -> BankPracticeRecord? {
108:         try resumable(is3D: is3D, compatible: { _ in true })
109:     }
110:     func resumable(is3D: Bool, compatible: (BankPracticeRecord) -> Bool) throws -> BankPracticeRecord? {
111:         try recovery(is3D: is3D, compatible: compatible).candidate
112:     }
113:     func recovery(is3D: Bool, compatible: (BankPracticeRecord) -> Bool) throws -> PracticeRecoveryResult<BankPracticeRecord> {
114:         PracticeReplayUse.protect(container: context.container, owner: owner.ownerKey, kind: Self.kind)
115:         let key = owner.ownerKey, kind = Self.kind
116:         let sessions = try context.fetch(FetchDescriptor<TrainingSession>(
117:             predicate: #Predicate { $0.ownerKey == key && $0.kind == kind },
118:             sortBy: [SortDescriptor(\.date, order: .reverse)]))
119:         var result = PracticeRecoveryResult<BankPracticeRecord>()
120:         for session in sessions where ["bankPractice2D", "bankPractice3D"].contains(session.sourceId ?? "") {
121:             do {
122:                 guard let data = session.sourcePayloadSnapshot else { throw Failure.invalidRecord }
123:                 let record = try BankPracticeRecord.decodePayload(data)
124:                 guard record.ownerKey == key, record.id == session.id else { throw Failure.invalidRecord }
125:                 if record.status == .active {
126:                     result.consider(record, updatedAt: record.updatedAt,
127:                         compatible: record.isCompatible && compatible(record))
128:                 }
129:             } catch { result.rejectUnreadable(id: session.id, error: error) }
130:         }
131:         return result
132:     }
```

### CuePhys/Features/BankPractice/BankPracticeViewModel.swift

SHA-256: `b3b0acffc546348bcf4c1051bdcf81ea4e71e2d6196df57e8e7dd882c512a887`

```text
222:     func attach(context: ModelContext) {
223:         attach(repository: LocalBankPracticeRepository(context: context))
224:     }
225:     func attach(repository: any BankPracticeRepository) {
226:         guard self.repository == nil else { return }
227:         self.repository = repository
228:         restorePractice()
229:     }
230:     func retryRecovery() {
231:         guard recoveryIssue == .readFailed else { return }
232:         restorePractice()
233:     }
234:     private func restorePractice() {
235:         guard let repository else { return }
236:         do {
237:             let result = try repository.recovery(is3D: initialView3D, compatible: { $0.canResumeCurrentTraining })
238:             recoveryIssue = nil; message = nil; record = result.candidate
239:             if record == nil, let rejected = result.rejectedCandidate {
240:                 record = rejected; recoveryIssue = .cannotContinue; phase = .settings
241:                 cameraMode = (rejected.presentation?.current.is3D ?? rejected.is3D) ? .perspective3D : .topDown2D
242:                 return
243:             }
244:             let preferred = (defaults === UserDefaults.standard ? TablePreferencesStore.shared : TablePreferencesStore(defaults: defaults)).beginTraining(.bank, source3D: record?.is3D ?? initialView3D)
245:             if record?.presentation == nil, record != nil {
246:                 record?.presentation = .init(is3D: record?.is3D ?? preferred, legacyConsumed: Set(record?.consumed.keys.map { $0 } ?? []))
247:             }
248:             cameraMode = (record?.presentation?.current.is3D ?? preferred) ? .perspective3D : .topDown2D
249:             if let record { playsStroke = record.configuration.playsStroke }
250:             if let id = record?.current?.id, record?.presentation?.receipts[id] == nil,
251:                record?.presentation?.legacyConsumed.contains(id) != true { _ = limiter.reserve(questionID: id, admitted: true) }
252:             shotPoses = record.map { decodePoses($0.initialPoses) }
253:             if let record, !record.isCompatible {
254:                 throw SeparationQuestionGenerator.Failure.incompatible
255:             }
256: 
257:             phase = record == nil ? .settings : (record?.showingResult == true ? .result : .aiming)
258:             accountForSavedAttempts(); activeSince = Date()
259:         } catch {
260:             PracticeRecoveryDiagnostics.record(error, stage: "bank.restore")
261:             recoveryIssue = .readFailed; phase = .settings
262:         }
```

### CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift

SHA-256: `7537b19c052f769564c89f72f1c86819b9face2f1175f66bb196e7848bb1c4c2`

```text
319:     func attach(context: ModelContext) {
320:         attach(repository: LocalAccuracyPracticeRepository(context: context))
321:     }
322:     func attach(repository: LocalAccuracyPracticeRepository) {
323:         guard self.repository == nil else { return }
324:         self.repository = repository
325:         restorePractice()
326:     }
327:     func retryRecovery() {
328:         guard recoveryIssue == .readFailed else { return }
329:         restorePractice()
330:     }
331:     private func restorePractice() {
332:         guard let repository else { return }
333:         do {
334:             let fingerprint = try TrainingBankStore.load().sourceFingerprint
335:             let result = try repository.recovery(is3D: is3D, compatible: {
336:                 ($0.bankFingerprint == fingerprint || $0.currentAttempt?.result?.countsAsAttempt == true)
337:                     && ($0.current?.exactTip != nil || $0.currentAttempt != nil)
338:             })
```

### CuePhys/Features/SpatialQuiz/SpatialQuizSession.swift

SHA-256: `042546ab66a442a106ee6c57bbf4c8b8fdfcd3eb60b4b46691ba3866e89dabee`

```text
25:     init(mode: SpatialQuizMode, repository: any SpatialQuizRepository, limiter: AngleUsageLimiter) {
26:         self.mode = mode; self.repository = repository; self.limiter = limiter
27:     }
28:     private func commit(_ next: SpatialQuizRecord) throws {
29:         try repository.save(next); record = next; onMutation?()
30:     }
31:     func restore(bank: SpatialQuizBank.Bank) throws {
32:         do {
33:             let result = try repository.recovery(mode: mode) {
34:                 $0.isCurrentCompatible && $0.bankFingerprint == bank.fingerprint
35:             }
36:             record = result.candidate ?? result.rejectedCandidate
37:             canReturnToRecord = result.candidate != nil
38:             recoveryIssue = result.candidate == nil && result.rejectedCandidate != nil ? .cannotContinue : nil
39:             message = nil; pendingResult = nil; activity = .idle
40:             guard let value = result.candidate, reconcile() else { return }
41:             // Resume the frozen ID/input; saved results never need re-solving.
42:             activity = value.pending == nil ? .idle : .unconfirmed
43:         } catch {
44:             recoveryIssue = .readFailed; canReturnToRecord = false
45:             PracticeRecoveryDiagnostics.record(error, stage: "spatial.restore")
46:             throw error
47:         }
```

## D05-E02

### CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift

SHA-256: `f2f9e901aa2f2bd922beaa43dcd1ce0c8587ab3ec0030bffd3c632b8ca18a972`

```text
53:     func save(_ record: BankPracticeRecord) throws { try saveAtomically([record]) }
54: 
55:     func saveAtomically(_ records: [BankPracticeRecord]) throws {
56:         PracticeReplayUse.protect(container: context.container, owner: owner.ownerKey, kind: Self.kind)
57:         var undo: [() -> Void] = []
58:         var summaries: [TrainingRecordKey: TrainingSimulationReadInput] = [:]
59:         do {
60:             for record in records {
61:                 guard record.ownerKey == owner.ownerKey else { throw Failure.ownerChanged }
62:                 guard record.isCompatible,
63:                       Set(record.attempts.map(\.id)).count == record.attempts.count else { throw Failure.invalidRecord }
64:                 let data = try record.encodedPayload()
65:                 // Base64 plus DTO metadata must fit the existing 2 MiB request envelope.
66:                 guard data.count < 1_450_000 else { throw Failure.oversizedRecord }
67:                 let id = record.id
68:                 let existing = try context.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id })).first
69:                 guard existing == nil || existing?.ownerKey == record.ownerKey else { throw Failure.ownerChanged }
70:                 guard existing == nil || existing?.kind == Self.kind else { throw Failure.invalidRecord }
71:                 let session = existing ?? TrainingSession(kind: Self.kind, ownerKey: record.ownerKey)
72:                 let previousPayload = session.sourcePayloadSnapshot
73:                 let previousDuration = session.totalDurationMinutes
74:                 if existing == nil {
75:                     session.id = record.id; session.date = record.startedAt
76:                     session.note = record.displayName; session.sourceTitleSnapshot = record.displayName
77:                     session.sourceKind = Self.kind; session.sourceId = record.is3D ? "bankPractice3D" : "bankPractice2D"
78:                     session.sourcePayloadVersion = BankPracticeRecord.payloadVersion
79:                     context.insert(session)
80:                 }
81:                 session.sourcePayloadSnapshot = data
82:                 session.totalDurationMinutes = max(0, Int(record.activeSeconds / 60))
83:                 undo.append {
84:                     if existing == nil { self.context.deleteTrainingModel(session) }
85:                     else { session.sourcePayloadSnapshot = previousPayload; session.totalDurationMinutes = previousDuration }
86:                 }
87:                 let summary = TrainingSimulationReadInput(record)
88:                 summaries[summary.key] = summary
89:             }
90:             // Source, projection and upload intent share one durable commit.
91:             // The callback below is an after-commit observer, not persistence.
92:             for record in records where !record.attempts.isEmpty {
93:                 let pending = SyncPendingItem(entityType: SyncEntityType.trainingSession,
94:                     entityId: record.id, operation: SyncOperation.update, ownerKey: record.ownerKey)
95:                 context.insert(pending)
96:                 undo.append { self.context.deleteTrainingModel(pending) }
97:             }
98:             try context.saveTrainingChanges(simulations: summaries)
```

### CuePhys/Data/Services/SyncQueueManager.swift

SHA-256: `2afacbe81eecd5e09a53c6987643486dff36e6c4eb23602ed5cb34cf9f241e82`

```text
93:     /// Only successful operations leave the queue. Rejections remain available for
94:     /// retry after a server/client fix; dropping them silently loses backup work.
95:     private enum ItemOutcome {
96:         case succeeded
97:         case permanentFailure(String)
98:         case retryLater(String)
99:     }
100: 
101:     struct UploadSummary {
102:         var failedItems = 0
103:     }
104: 
105:     @discardableResult
106:     func processQueue(authState: AuthState, shouldContinue: () -> Bool = { true },
107:                       persist: (ModelContext) throws -> Void = { try $0.save() }) async -> UploadSummary {
108:         var summary = UploadSummary()
109:         // Enqueues requested before this pass must be visible to its query.
110:         // This wait yields MainActor and does not hold a database permit.
111:         for task in Array(enqueueTasks.values) { await task.value }
112:         guard shouldContinue(), authState.cloudSyncEnabled else { return summary }
113:         guard authState.isLoggedIn, let userID = authState.currentUser?.id else { return summary }
114:         guard let context else { summary.failedItems += 1; return summary }
115:         let choice = authState.syncChoiceRevision
116:         let session = authState.sessionGeneration
117:         let ownerKey = OwnerKey.account(userID)
118: 
119:         let descriptor = FetchDescriptor<SyncPendingItem>(
120:             predicate: #Predicate { $0.ownerKey == ownerKey },
121:             sortBy: [SortDescriptor(\.createdAt)]
122:         )
123:         let pending: [SyncPendingItem]
124:         do {
125:             pending = try context.fetch(descriptor)
126:         } catch {
127:             // 取不出队列 = 整条同步链路静默停摆，必须留痕（FL-029）。
128:             print("[SyncQueue] 读取待同步队列失败 error=\(error)")
129:             summary.failedItems += 1
130:             return summary
131:         }
132:         guard !pending.isEmpty else { return summary }
133: 
134:         var completedIDs = Set<UUID>()
135:         for item in pending {
136:             guard shouldContinue(), authState.cloudSyncEnabled, authState.syncChoiceRevision == choice, authState.sessionGeneration == session,
137:                   authState.isLoggedIn, authState.currentUser?.id == userID else { break }
138:             let outcome = await process(item, accountID: userID, context: context)
139:             guard shouldContinue(), authState.cloudSyncEnabled, authState.syncChoiceRevision == choice, authState.sessionGeneration == session,
140:                   authState.isLoggedIn, authState.currentUser?.id == userID else { break }
141:             switch outcome {
142:             case .succeeded:
143:                 completedIDs.insert(item.id)
144:             case .permanentFailure(let reason):
145:                 summary.failedItems += 1
146:                 print("[SyncQueue] 请求被拒绝，保留队列项 entityType=\(item.entityType) " +
147:                       "entityId=\(item.entityId) operation=\(item.operation) \(reason)")
148:             case .retryLater(let reason):
149:                 summary.failedItems += 1
150:                 print("[SyncQueue] 暂时失败，保留重试 entityType=\(item.entityType) " +
151:                       "entityId=\(item.entityId) operation=\(item.operation) \(reason)")
152:             }
153:         }
154: 
155:         guard !completedIDs.isEmpty else { return summary }
156:         do {
157:           let completed = Array(completedIDs)
158:           for offset in stride(from: 0, to: completed.count, by: 64) {
159:             let ids = Array(completed[offset..<min(offset + 64, completed.count)])
160:             try await TrainingWriteAdmission.perform(in: context.container, priority: .background) {
161:                 guard shouldContinue(), authState.cloudSyncEnabled, authState.syncChoiceRevision == choice, authState.sessionGeneration == session,
162:                       authState.isLoggedIn, authState.currentUser?.id == userID else { throw CancellationError() }
163:                 // Refetch after admission: another pass or an owner transfer may
164:                 // have removed/reassigned an item while the request was in flight.
165:                 // Dequeue owns its context. Failed deletes can be rolled back
166:                 // without touching drafts registered by any foreground editor.
167:                 let queueContext = ModelContext(context.container)
168:                 queueContext.autosaveEnabled = false
169:                 let rows = try queueContext.fetch(FetchDescriptor<SyncPendingItem>(
170:                     predicate: #Predicate { $0.ownerKey == ownerKey && ids.contains($0.id) }))
171:                 guard !rows.isEmpty else { return }
172:                 for row in rows { queueContext.deleteTrainingModel(row) }
173:                 do { try TrainingReadCommit.save(queueContext, persist: persist) }
174:                 catch {
175:                     queueContext.rollback()
176:                     throw error
177:                 }
178:             }
179:           }
211:     private func uploadTrainingSession(clientId: UUID, accountID: String,
212:                                        context: ModelContext) async -> ItemOutcome {
213:         let ownerKey = OwnerKey.account(accountID)
214:         var descriptor = FetchDescriptor<TrainingSession>(
215:             predicate: #Predicate { $0.id == clientId && $0.ownerKey == ownerKey }
216:         )
217:         descriptor.fetchLimit = 1
218:         // 实体已不在本地 ⇒ 它在入队之后被删除了。此时 create/update 项无内容可传，
219:         // 直接出队；服务端副本由随后那条（createdAt 更晚的）delete 项负责清理，
220:         // 而删除端点对「服务端本就没有」也返回 2xx，故两种顺序都收敛到正确结果。
221:         let stamp = TrainingReadCommit.readStamp(in: context.container)
222:         guard !stamp.writing else { return .retryLater("Local transaction in progress") }
223:         do {
224:             let reader = ModelContext(context.container); reader.autosaveEnabled = false
225:             let value = try reader.fetch(descriptor).first.map { TrainingSessionDTO(from: $0) }
226:             guard TrainingReadCommit.readStamp(in: context.container) == stamp else {
227:                 return .retryLater("Local revision changed while preparing upload")
228:             }
229:             guard let dto = value else { return .succeeded }
230:             try await backend.uploadSession(dto, accountID: accountID)
231:             return .succeeded
232:         } catch {
233:             return classify(error)
234:         }
235:     }
236: 
237:     private func uploadAngleTest(clientId: UUID, accountID: String,
238:                                  context: ModelContext) async -> ItemOutcome {
239:         let ownerKey = OwnerKey.account(accountID)
240:         var descriptor = FetchDescriptor<AngleTestResult>(
241:             predicate: #Predicate { $0.id == clientId && $0.ownerKey == ownerKey }
242:         )
243:         descriptor.fetchLimit = 1
244:         // 同 `uploadTrainingSession`：本地已删除 ⇒ 无内容可传，出队。
245:         let stamp = TrainingReadCommit.readStamp(in: context.container)
246:         guard !stamp.writing else { return .retryLater("Local transaction in progress") }
247:         do {
248:             let reader = ModelContext(context.container); reader.autosaveEnabled = false
249:             let value = try reader.fetch(descriptor).first.map { AngleTestDTO(from: $0) }
250:             guard TrainingReadCommit.readStamp(in: context.container) == stamp else {
251:                 return .retryLater("Local revision changed while preparing upload")
252:             }
253:             guard let dto = value else { return .succeeded }
254:             try await backend.uploadAngleTest(dto, accountID: accountID)
255:             return .succeeded
256:         } catch {
257:             return classify(error)
271:     /// 失败分类（v36 Q4）：只有「服务端明确拒绝且重试不会改变结果」才算永久失败。
272:     /// - 4xx：请求本身有问题（如字段非法），保留并报告，等待客户端/服务端修复。
273:     ///   例外 401 / 408 / 429：分别是 token 过期、超时、限流，都会随时间/重新登录恢复 ⇒ 保留。
274:     /// - 5xx / 网络错误 / 解码失败：服务端或链路问题，可能自愈 ⇒ 保留重试。
275:     private func classify(_ error: Error) -> ItemOutcome {
276:         if case AppError.serverError(let statusCode, let message) = error,
277:            Self.isPermanentStatus(statusCode) {
278:             return .permanentFailure("status=\(statusCode) body=\(message.prefix(200))")
279:         }
280:         return .retryLater("error=\(error)")
281:     }
282: 
283:     private static func isPermanentStatus(_ statusCode: Int) -> Bool {
284:         guard (400..<500).contains(statusCode) else { return false }
285:         return ![401, 408, 429].contains(statusCode)
```

### CuePhys/Data/Services/AccountDataCoordinator.swift

SHA-256: `a1be6c75c31d15dcfbbb3772f6d3767b67d4a11d305348143bbaf864552fb399`

```text
200:     private func pushThenPull(userId: String,
201:                               mode: SyncRestoreService.Mode,
202:                               operation: UInt,
203:                               authState: AuthState) async {
204:         guard isCurrent(userId: userId, operation: operation, authState: authState) else { return }
205:         let ownerKey = OwnerKey.account(userId)
206:         syncingOwnerKey = ownerKey
207:         syncingSessionGeneration = authState.sessionGeneration
208:         syncingChoiceRevision = authState.syncChoiceRevision
209:         statusOwnerKey = ownerKey
210:         statusMessage = "正在同步训练数据和自定义球形…"
211:         authState.errorMessage = nil
212:         defer {
213:             if generation == operation {
214:                 syncingOwnerKey = nil
215:                 if !authState.cloudSyncEnabled || authState.sessionGeneration != syncingSessionGeneration ||
216:                     authState.syncChoiceRevision != syncingChoiceRevision {
217:                     statusMessage = "同步已停止，本机记录已保留。"
218:                     needsAnotherSync = false
219:                 }
220:                 if needsAnotherSync {
221:                     needsAnotherSync = false
222:                     scheduleRetry(authState: authState, seconds: 1)
223:                 }
224:             }
225:         }
226:         #if DEBUG
227:         // Identity-only UI fixtures have no server credential. Exercise the controls offline.
228:         if ProcessInfo.processInfo.arguments.contains("-v53.authenticatedProfileFixture") {
229:             statusMessage = "测试账号未连接云端"
230:             return
231:         }
232:         #endif
233:         let choiceRevision = authState.syncChoiceRevision
234:         let session = authState.sessionGeneration
235:         let isCurrentSync: @MainActor @Sendable () -> Bool = {
236:             authState.sessionGeneration == session && authState.syncChoiceRevision == choiceRevision &&
237:                 authState.cloudSyncEnabled && self.isCurrent(userId: userId, operation: operation, authState: authState)
238:         }
239:         await APIClient.$syncIsCurrent.withValue(isCurrentSync) {
240:             let upload = await SyncQueueManager.shared.processQueue(authState: authState, shouldContinue: isCurrentSync)
241:             guard isCurrentSync() else { return }
242:             let restore = await pull(userId: userId, mode: mode, operation: operation, authState: authState)
243:             guard isCurrentSync(), let restore else { return }
244:             let formations = await formationService.sync(
245:                 userID: userId, repository: formationRepository(ownerKey), full: mode == .full,
246:                 shouldContinue: isCurrentSync)
247:             guard isCurrentSync() else { return }
248:             if upload.failedItems > 0 || restore.hasFailures || formations.failed {
249:                 statusMessage = "同步未完成，请重试。本机记录已保留。"
250:                 authState.errorMessage = statusMessage
251:                 scheduleRetry(authState: authState, seconds: retryDelay)
252:                 retryDelay = min(retryDelay * 2, 300)
253:             } else {
254:                 do {
255:                     // Edits may commit while upload or download is suspended.
256:                     // A successful old acknowledgement is not the latest version.
257:                     let pending = try SyncQueueManager.shared.durablePendingCount(ownerKey: ownerKey)
258:                     retryDelay = 5
259:                     if pending > 0 {
260:                         statusMessage = "本机有新记录待上传，正在继续同步…"
261:                         needsAnotherSync = true
262:                     } else if restore.insertedSessions == 0 && restore.insertedAngleTests == 0 {
263:                         statusMessage = "同步完成，本次没有新增训练记录或成绩，自定义球形已同步。"
264:                     } else {
265:                         statusMessage = "同步完成，本次新增 \(restore.insertedSessions) 条训练记录、\(restore.insertedAngleTests) 条成绩，自定义球形已同步。"
266:                     }
267:                 } catch {
268:                     statusMessage = "同步未完成，请重试。本机记录已保留。"
269:                     authState.errorMessage = statusMessage
270:                     scheduleRetry(authState: authState, seconds: retryDelay)
271:                     retryDelay = min(retryDelay * 2, 300)
272:                 }
273:             }
274:         }
```

## D05-E03

### CuePhys/Data/Services/CustomFormationStore.swift

SHA-256: `020b70c884737682fd42e935a33f058bc8cbde4849f147f81a321e849437d968`

```text
106: /// All read/modify/write operations share MainActor serialization, including UI and
107: /// background-sync callbacks. Network awaits never hold a stale archive to write back.
108: @MainActor
109: struct CustomFormationRepository {
110:     struct Archive: Codable {
111:         var version = 2
112:         var templates: [CustomFormationTemplate] = []
113:         var selectedID: UUID?
114:         var metadata: [String: FormationSyncMetadata] = [:]
115:         var cursor = 0
116:         var notice: String?
117:         var syncError: String?
118:         // Durable destination receipts make cross-file owner moves restartable.
119:         var transfers: [String: UUID] = [:]
120: 
121:         enum CodingKeys: String, CodingKey { case version, templates, selectedID, metadata, cursor, notice, syncError, transfers }
122:         init(templates: [CustomFormationTemplate] = [], selectedID: UUID? = nil) {
123:             self.templates = templates; self.selectedID = selectedID
124:             for t in templates { metadata[t.id.uuidString] = .init(generation: 1) }
125:         }
126:         init(from decoder: Decoder) throws {
127:             let c = try decoder.container(keyedBy: CodingKeys.self)
128:             version = try c.decode(Int.self, forKey: .version)
129:             templates = try c.decode([CustomFormationTemplate].self, forKey: .templates)
130:             selectedID = try c.decodeIfPresent(UUID.self, forKey: .selectedID)
131:             if version == 2 {
132:                 metadata = try c.decode([String: FormationSyncMetadata].self, forKey: .metadata)
133:                 cursor = try c.decode(Int.self, forKey: .cursor)
134:                 transfers = try c.decode([String: UUID].self, forKey: .transfers)
135:                 notice = try c.decodeIfPresent(String.self, forKey: .notice)
136:                 syncError = try c.decodeIfPresent(String.self, forKey: .syncError)
137:             }
138:         }
139:         func meta(_ id: UUID) -> FormationSyncMetadata { metadata[id.uuidString] ?? .init() }
140:         var pendingCount: Int { metadata.values.filter(\.dirty).count }
141:     }
142:     let url: URL
143:     let ownerKey: String
144:     init(ownerKey: String, directory: URL? = nil) {
145:         self.ownerKey = ownerKey
146:         let root = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
147:             .appendingPathComponent("CustomFormations", isDirectory: true)
148:         let owner = Data(ownerKey.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_")
149:         url = root.appendingPathComponent(owner + ".json")
150:     }
151:     func load() throws -> Archive {
152:         guard FileManager.default.fileExists(atPath: url.path) else { return Archive() }
153:         let bytes = try Data(contentsOf: url)
154:         var archive = try JSONDecoder().decode(Archive.self, from: bytes)
155:         guard [1, 2].contains(archive.version) else { throw CustomFormationError.invalid("模板版本暂不支持，原文件已保留") }
156:         try validate(archive)
157:         if archive.version == 1 {
158:             let backup = url.appendingPathExtension("v1-backup")
159:             if !FileManager.default.fileExists(atPath: backup.path) { try bytes.write(to: backup, options: .atomic) }
160:             archive.version = 2
161:             for t in archive.templates { archive.metadata[t.id.uuidString] = .init(generation: 1) }
162:             try save(archive)
163:         }
164:         return archive
165:     }
166:     private func validate(_ archive: Archive) throws {
167:         for t in archive.templates { _ = try t.validated() }
168:         guard Set(archive.templates.map(\.id)).count == archive.templates.count, archive.cursor >= 0 else {
169:             throw CustomFormationError.invalid("模板数据重复或游标无效，原文件已保留")
170:         }
171:         if archive.version == 2 {
172:             guard archive.templates.allSatisfy({ archive.metadata[$0.id.uuidString] != nil }) else {
173:                 throw CustomFormationError.invalid("模板同步记录缺失，原文件已保留")
174:             }
175:             for (key, meta) in archive.metadata {
176:                 guard let id = UUID(uuidString: key), meta.revision >= 0, meta.generation >= meta.acknowledged,
177:                       meta.acknowledged >= 0, meta.deleted == !archive.templates.contains(where: { $0.id == id }) else {
178:                     throw CustomFormationError.invalid("模板同步记录无效，原文件已保留")
179:                 }
180:                 if let pending = meta.pending {
181:                     guard pending.clientId == id, pending.generation <= meta.generation, pending.baseRevision >= 0 else {
182:                         throw CustomFormationError.invalid("待同步操作无效，原文件已保留")
183:                     }
184:                     if let template = pending.template { try template.validateForSync() }
185:                 }
186:             }
187:         }
188:     }
189:     func save(_ archive: Archive) throws {
190:         try validate(archive)
191:         try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
192:         try JSONEncoder().encode(archive).write(to: url, options: .atomic)
193:     }
194:     @discardableResult
195:     func transaction(_ edit: (inout Archive) throws -> Void) throws -> Archive {
196:         var archive = try load()
197:         try edit(&archive)
198:         try save(archive)
199:         NotificationCenter.default.post(name: .formationStoreChanged, object: ownerKey)
200:         return archive
233:     func nextOperation(_ id: UUID) throws -> FormationMutation? {
234:         var result: FormationMutation?
235:         _ = try transaction { archive in
236:             var meta = archive.meta(id)
237:             if let pending = meta.pending { result = pending; return }
238:             guard meta.dirty else { return }
239:             let template = archive.templates.first { $0.id == id }
240:             if !meta.deleted {
241:                 guard let template else { throw CustomFormationError.invalid("待同步模板缺失") }
242:                 try template.validateForSync()
243:             }
244:             let op = FormationMutation(clientId: id, generation: meta.generation, baseRevision: meta.revision, template: template)
245:             meta.pending = op; archive.metadata[id.uuidString] = meta; result = op
246:         }
247:         return result
248:     }
249:     func acknowledge(_ op: FormationMutation, record: FormationRemoteRecord, conflict: Bool) throws {
250:         try record.validate()
251:         guard record.clientId == op.clientId else { throw CustomFormationError.invalid("同步应答标识不符") }
252:         _ = try transaction { archive in
253:             var meta = archive.meta(op.clientId)
254:             guard meta.pending?.operationId == op.operationId else { return }
255:             if conflict {
256:                 let current = archive.templates.first { $0.id == op.clientId }
257:                 if let current, !(record.template?.sameContent(as: current) ?? false) {
258:                     var copy = current; copy.id = UUID(); copy.name = Self.copyName(copy.name)
259:                     archive.templates.append(copy)
260:                     archive.metadata[copy.id.uuidString] = .init(generation: 1)
261:                     if archive.selectedID == op.clientId { archive.selectedID = copy.id }
262:                     archive.notice = "其他设备也修改了此球形，已保留两个版本"
263:                 } else if meta.deleted && !record.deleted {
264:                     archive.notice = "其他设备已更新此球形，如需删除请再次操作"
265:                 }
266:                 meta.acknowledged = meta.generation
267:                 Self.install(record, into: &archive)
268:             } else {
269:                 meta.acknowledged = op.generation
270:                 if meta.generation == op.generation { Self.install(record, into: &archive) }
271:             }
272:             meta.pending = nil
273:             meta.revision = record.revision
274:             meta.deleted = !archive.templates.contains { $0.id == op.clientId }
275:             archive.metadata[op.clientId.uuidString] = meta
276:         }
277:     }
278:     func apply(_ records: [FormationRemoteRecord], cursor: Int) throws {
279:         for r in records { try r.validate() }
280:         _ = try transaction { archive in
281:             guard cursor >= archive.cursor else { throw CustomFormationError.invalid("同步游标倒退") }
282:             for record in records {
283:                 var meta = archive.meta(record.clientId)
284:                 // Pending writes must settle their immutable receipt before pulling over them.
285:                 guard !meta.dirty, record.revision > meta.revision else { continue }
286:                 Self.install(record, into: &archive)
287:                 meta.revision = record.revision; meta.deleted = record.deleted
288:                 archive.metadata[record.clientId.uuidString] = meta
289:             }
290:             archive.cursor = cursor
291:         }
292:     }
293:     private static func install(_ record: FormationRemoteRecord, into archive: inout Archive) {
294:         archive.templates.removeAll { $0.id == record.clientId }
295:         if let template = record.template { archive.templates.append(template) }
296:         else if archive.selectedID == record.clientId { archive.selectedID = nil }
297:     }
```

### CuePhys/Data/Services/CustomFormationSyncService.swift

SHA-256: `79398b1a621e21ab74e700032ad363f11c6bec674694d5e7a301a63aadc95a43`

```text
32: @MainActor
33: final class CustomFormationSyncService {
34:     static let shared = CustomFormationSyncService()
35:     struct Summary { var uploaded = 0; var downloaded = 0; var failed = false }
36:     private let backend: any CustomFormationSyncBackend
37:     init(backend: (any CustomFormationSyncBackend)? = nil) { self.backend = backend ?? FormationRESTBackend() }
38: 
39:     func sync(userID: String, repository: CustomFormationRepository, full: Bool = false,
40:               shouldContinue: () -> Bool) async -> Summary {
41:         var summary = Summary()
42:         do {
43:             guard shouldContinue() else { return summary }
44:             let archive = try repository.load()
45:             let ids = archive.metadata.filter { $0.value.dirty }.keys.compactMap(UUID.init(uuidString:))
46:             for id in ids {
47:                 guard shouldContinue() else { return summary }
48:                 do {
49:                     guard let operation = try repository.nextOperation(id) else { continue }
50:                     let response = try await backend.mutate(operation, userID: userID)
51:                     guard shouldContinue() else { return summary }
52:                     guard let record = response.record else { throw CustomFormationError.invalid("同步应答缺少模板，本机修改已保留") }
53:                     try repository.acknowledge(operation, record: record, conflict: response.conflict)
54:                     summary.uploaded += 1
55:                 } catch {
56:                     guard shouldContinue() else { return summary }
57:                     summary.failed = true
58:                 }
59:             }
60:             guard shouldContinue() else { return summary }
61:             // Full replay does not erase the local cursor until valid data has been applied.
62:             var after = full ? 0 : try repository.load().cursor
63:             var through: Int?
64:             while true {
65:                 guard shouldContinue() else { return summary }
66:                 let page = try await backend.changes(after: after, through: through, userID: userID)
67:                 guard shouldContinue() else { return summary }
68:                 guard page.next >= after, page.next <= page.through,
69:                       through == nil || through == page.through,
70:                       page.hasMore ? page.next > after && page.next < page.through : page.next == page.through else {
71:                     throw CustomFormationError.invalid("同步分页无效，本机模板已保留")
72:                 }
73:                 let currentCursor = try repository.load().cursor
74:                 try repository.apply(page.records, cursor: max(page.next, currentCursor))
75:                 summary.downloaded += page.records.count
76:                 after = page.next; through = page.through
77:                 if !page.hasMore { break }
78:             }
79:             let remaining = try repository.load().pendingCount
80:             // Newly edited generations and conflict copies are sent on the coalesced retry.
81:             if remaining > 0 { summary.failed = true }
82:             _ = try repository.transaction {
83:                 $0.syncError = summary.failed ? "同步未完成，本机模板已保留" : nil
84:             }
85:         } catch {
86:             summary.failed = true
87:             guard shouldContinue() else { return summary }
88:             do { _ = try repository.transaction { $0.syncError = "同步未完成，本机模板已保留" } }
89:             catch { NSLog("Formation sync could not persist status: %@", String(describing: type(of: error))) }
90:         }
91:         return summary
92:     }
```

## D05-E04

### CuePhys/Data/Services/OwnerTransferService.swift

SHA-256: `4deedd82c6189997d0569a48e890c9043f0b64c1e0d41769990017a1b9e98d42`

```text
4: /// 顶层用户数据的 owner 事务。关系子树随父对象继承归属。
5: @MainActor
6: final class OwnerTransferService {
54:     /// 同一 from→to 可重复调用；第二次没有 source 数据，结果为 0，不制造重复。
55:     @discardableResult
56:     func transfer(from sourceOwner: String,
57:                   to destinationOwner: String,
58:                   queuePolicy: QueuePolicy = .transfer) throws -> Result {
59:         precondition(!sourceOwner.isEmpty && sourceOwner != OwnerKey.unassigned)
60:         precondition(!destinationOwner.isEmpty && destinationOwner != OwnerKey.unassigned)
61:         guard sourceOwner != destinationOwner else { return Result() }
62: 
63:         // Keep implicit SwiftData saves out of this explicit transaction.
64:         let autosaveEnabled = context.autosaveEnabled
65:         context.autosaveEnabled = false
66:         defer { context.autosaveEnabled = autosaveEnabled }
67: 
68:         let sourceSessions = try sessions(sourceOwner)
69:         let separationPayloads = sourceSessions.filter { $0.kind == TrainingSessionKind.defensePractice || $0.kind == TrainingSessionKind.bankPractice || $0.kind == TrainingSessionKind.kickPractice || $0.kind == TrainingSessionKind.separationPractice || $0.kind == TrainingSessionKind.twoBallPractice || $0.kind == TrainingSessionKind.threeBallPractice || $0.kind == TrainingSessionKind.massePractice || $0.kind == TrainingSessionKind.jumpPractice }
70:             .map { ($0, $0.sourcePayloadSnapshot) }
71:         let sourceAngles = try angleTests(sourceOwner)
72:         let sourceFavorites = try favorites(sourceOwner)
73:         let sourceActivePlans = try activePlans(sourceOwner)
74:         let sourceCustomPlans = try customPlans(sourceOwner)
75:         let sourceQueueItems = try queueItems(sourceOwner)
76:         let sourceSchedules = try schedules(sourceOwner)
77:         let destinationSchedulesBeforeTransfer = try schedules(destinationOwner)
78:         let sourceScheduleSnapshots = sourceSchedules.map { schedule in
79:             (schedule, schedule.items.map { ($0, $0.orderIndex) })
80:         }
81:         let destinationScheduleSnapshots = destinationSchedulesBeforeTransfer.map { schedule in
82:             (schedule, schedule.items.map { ($0, $0.orderIndex) })
83:         }
84: 
85:         do {
86:             var result = Result()
87: 
88:             var destinationSessionIDs = Set(try sessions(destinationOwner).map(\.id))
89:             for session in sourceSessions {
90:                 if destinationSessionIDs.contains(session.id) {
91:                     context.deleteTrainingModel(session)
92:                 } else {
93:                     if session.kind == TrainingSessionKind.massePractice || session.kind == TrainingSessionKind.jumpPractice {
94:                         guard let payload = session.sourcePayloadSnapshot else { throw LocalSpatialQuizRepository.Failure.invalidRecord }
95:                         var record = try SpatialQuizRecord.decodePayload(payload)
96:                         guard record.ownerKey == sourceOwner, record.id == session.id, record.mode.kind == session.kind else {
97:                             throw LocalSpatialQuizRepository.Failure.invalidRecord
98:                         }
99:                         record.ownerKey = destinationOwner
100:                         session.sourcePayloadSnapshot = try record.encodedPayload()
101:                     }
102:                     if session.kind == TrainingSessionKind.separationPractice,
103:                        let payload = session.sourcePayloadSnapshot {
104:                         var record = try SeparationPracticeRecord.decodePayload(payload)
105:                         guard record.ownerKey == sourceOwner, record.id == session.id, record.isCompatible else {
245:                 var seenQueueKeys = destinationQueueKeys
246:                 for item in sourceQueueItems.sorted(by: { $0.createdAt < $1.createdAt }) {
247:                     let key = Self.queueIdentity(item)
248:                     if seenQueueKeys.contains(key) {
249:                         context.deleteTrainingModel(item)
250:                     } else {
251:                         item.ownerKey = destinationOwner
252:                         seenQueueKeys.insert(key)
253:                         result.queueItems += 1
254:                     }
255:                 }
256:             }
257: 
258:             if TrainingReadCommit.supports(context) {
259:                 // Source data has all moved or deduplicated. Remove old-owner
260:                 // discovery/repair checkpoints as well as derived data rows.
261:                 let oldRows = try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate:
262:                     #Predicate { $0.ownerKey == sourceOwner }))
263:                 oldRows.forEach(context.delete)
264:             }
265:             // Independent writers must explicitly publish the fields they changed
266:             // to already registered UI objects, without replacing unrelated drafts.
267:             let deleted = Set(context.deletedModelsArray.map(\.persistentModelID))
268:             var publish: [() -> Void] = []
269:             func owners<T: PersistentModel>(_ models: [T], _ key: ReferenceWritableKeyPath<T, String>) {
270:                 guard let observingContext else { return }
271:                 for model in models where !deleted.contains(model.persistentModelID) {
272:                     guard let observed: T = observingContext.registeredModel(for: model.persistentModelID) else { continue }
273:                     let value = model[keyPath: key]
274:                     publish.append { observed[keyPath: key] = value }
275:                 }
276:             }
277:             owners(sourceSessions, \.ownerKey); owners(sourceAngles, \.ownerKey)
278:             owners(sourceFavorites, \.ownerKey); owners(sourceActivePlans, \.ownerKey)
279:             owners(sourceCustomPlans, \.ownerKey); owners(sourceQueueItems, \.ownerKey)
280:             owners(sourceSchedules, \.ownerKey)
281:             if let observingContext {
282:                 for (row, originalPayload) in separationPayloads where !deleted.contains(row.persistentModelID) {
283:                     guard let observed: TrainingSession = observingContext.registeredModel(for: row.persistentModelID) else { continue }
284:                     // A live unsaved payload needs its own save decision first.
285:                     // Never replace it with a migrated durable snapshot.
286:                     guard observed.sourcePayloadSnapshot == originalPayload else { throw TransferFailure.pendingPayload }
287:                     let payload = row.sourcePayloadSnapshot
288:                     publish.append { observed.sourcePayloadSnapshot = payload }
289:                 }
290:             }
291:             try TrainingReadCommit.save(context, persist: saveAction)
292:             publish.forEach { $0() }
293:             return result
294:         } catch {
295:             context.rollback()
296:             // SwiftData rollback restores the store transaction, but registered model objects can
297:             // retain their last in-memory owner until refreshed. Restore them explicitly so callers
298:             // cannot observe a half-transferred graph after a failed save.
299:             sourceSessions.forEach { $0.ownerKey = sourceOwner }
300:             separationPayloads.forEach { $0.0.sourcePayloadSnapshot = $0.1 }
301:             sourceAngles.forEach { $0.ownerKey = sourceOwner }
302:             sourceFavorites.forEach { $0.ownerKey = sourceOwner }
303:             sourceActivePlans.forEach { $0.ownerKey = sourceOwner }
304:             sourceCustomPlans.forEach { $0.ownerKey = sourceOwner }
305:             sourceQueueItems.forEach { $0.ownerKey = sourceOwner }
306:             sourceSchedules.forEach { $0.ownerKey = sourceOwner }
307:             for (schedule, itemSnapshots) in sourceScheduleSnapshots {
308:                 schedule.items = itemSnapshots.map(\.0)
309:                 for (item, orderIndex) in itemSnapshots {
310:                     item.schedule = schedule
```

### CuePhys/Data/Services/AccountDataCoordinator.swift

SHA-256: `a1be6c75c31d15dcfbbb3772f6d3767b67d4a11d305348143bbaf864552fb399`

```text
81:     func preserveDeletedAccountDataAwaitingAdmission(userId: String) async throws {
82:         guard let context else { throw AccountDeletionCleanupError.notConfigured }
83:         try await TrainingWriteAdmission.perform(in: context.container) {
84:             try preserveDeletedAccountDataAsGuest(userId: userId)
85:         }
86:     }
87: 
88:     func preserveDeletedAccountDataAsGuest(userId: String) throws {
89:         guard let context else { throw AccountDeletionCleanupError.notConfigured }
90:         _ = try OwnerTransferService(context: ModelContext(context.container), publishingTo: context)
91:             .transfer(from: OwnerKey.account(userId),
92:                       to: ownerContext.guestOwnerKey,
93:                       queuePolicy: .discardSource)
94:         try CustomFormationRepository.transfer(
95:             from: formationRepository(OwnerKey.account(userId)),
96:             to: formationRepository(ownerContext.guestOwnerKey))
97:         var ids = pendingDeletionCleanupUserIds
98:         ids.remove(userId)
99:         persistPendingDeletionCleanupUserIds(ids)
151:     func confirmGuestMigration(userId: String, authState: AuthState) async {
152:         guard authState.canImportGuestData, authState.cloudSyncEnabled, offeredMigrationUserId == userId,
153:               isAuthenticated(userId: userId, authState: authState), let context else { return }
154:         let operation = beginOperation()
155:         let guestOwner = ownerContext.guestOwnerKey
156:         let accountOwner = OwnerKey.account(userId)
157:         do {
158:             try await TrainingWriteAdmission.perform(in: context.container) {
159:                 guard authState.canImportGuestData, authState.cloudSyncEnabled,
160:                       isCurrent(userId: userId, operation: operation, authState: authState) else { throw CancellationError() }
161:                 _ = try OwnerTransferService(context: ModelContext(context.container), publishingTo: context)
162:                     .transfer(from: guestOwner, to: accountOwner)
163:                 try CustomFormationRepository.transfer(from: formationRepository(guestOwner), to: formationRepository(accountOwner))
164:             }
165:         } catch {
166:             authState.errorMessage = "本机数据迁移失败，尚未上传，请稍后重试"
167:             return
168:         }
169:         offeredMigrationUserId = nil
170:         guard isCurrent(userId: userId, operation: operation, authState: authState) else { return }
171:         NotificationCenter.default.post(name: .didRestoreAccountData, object: accountOwner)
172:         await pushThenPull(userId: userId, mode: .full,
173:                            operation: operation, authState: authState)
```

## D05-E05

### backend/src/services/syncPage.js

SHA-256: `ca61784784626b83f51b76012ef422d6bdb4bf12981563c49b4409eb1db280fa`

```text
1: const { Types } = require("mongoose");
2: 
3: const PAGE_SIZE = 200;
4: const invalid = () => Object.assign(new Error("无效的同步分页参数"), { status: 400, statusCode: 400 });
5: const date = value => {
6:   if (typeof value !== "string" || !Number.isFinite(Date.parse(value))) throw invalid();
7:   return new Date(value);
8: };
9: 
10: // Bound a traversal to server time and order ties by _id. A date-only cursor
11: // skips records when a batch shares the same updatedAt timestamp.
12: async function readSyncPage(Model, userId, query) {
13:   let after = query.after === undefined ? null : date(query.after);
14:   let through = new Date();
15:   let last;
16:   if (query.cursor !== undefined) {
17:     if (typeof query.cursor !== "string" || query.cursor.length > 2048) throw invalid();
18:     let cursor;
19:     try { cursor = JSON.parse(Buffer.from(query.cursor, "base64url").toString("utf8")); }
20:     catch { throw invalid(); }
21:     if (!cursor || cursor.v !== 1 || cursor.owner !== String(userId) || cursor.type !== Model.modelName
22:         || typeof cursor.id !== "string" || !/^[a-f0-9]{24}$/.test(cursor.id)) throw invalid();
23:     after = cursor.after === null ? null : date(cursor.after);
24:     through = date(cursor.through);
25:     last = { at: date(cursor.at), id: new Types.ObjectId(cursor.id) };
26:     if (last.at > through || (after && last.at <= after)) throw invalid();
27:   }
28:   const filter = { userId, updatedAt: { $lte: through, ...(after ? { $gt: after } : {}) } };
29:   if (last) filter.$or = [
30:     { updatedAt: { $gt: last.at } },
31:     { updatedAt: last.at, _id: { $gt: last.id } },
32:   ];
33:   const rows = await Model.find(filter).sort({ updatedAt: 1, _id: 1 }).limit(PAGE_SIZE + 1).lean();
34:   const hasMore = rows.length > PAGE_SIZE;
35:   const items = rows.slice(0, PAGE_SIZE);
36:   const end = items.at(-1);
37:   const nextCursor = hasMore ? Buffer.from(JSON.stringify({
38:     v: 1, owner: String(userId), type: Model.modelName, after: after?.toISOString() ?? null,
39:     through: through.toISOString(), at: end.updatedAt.toISOString(), id: String(end._id),
40:   })).toString("base64url") : null;
41:   return { items, nextCursor };
42: }
43: 
44: module.exports = { readSyncPage, PAGE_SIZE };
```

### backend/src/models/TrainingSession.js

SHA-256: `3291f3f3b22858dc0e4aac66d7d40914f54836411f215b124cf0a7972e9359c9`

```text
42: const trainingSessionSchema = new mongoose.Schema(
43:   {
44:     clientId: { type: String, required: true },
45:     userId: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true, index: true },
46:     date: { type: Date, required: true },
47:     ballType: { type: String, default: "chinese8" },
48:     totalDurationMinutes: { type: Number, default: 0 },
49:     note: { type: String, default: "" },
50:     planId: String,
51:     scheduleItemId: { type: String, default: null },
52:     sourceKind: { type: String, default: null },
53:     sourceId: { type: String, default: null },
54:     sourceParentId: { type: String, default: null },
55:     sourceTitleSnapshot: { type: String, default: null },
56:     sourceSubtitleSnapshot: { type: String, default: null },
57:     sourcePayloadVersion: { type: Number, default: null },
58:     // Swift Codable encodes Data as base64 in JSON. Keep the exact frozen payload opaque.
59:     sourcePayloadSnapshot: { type: String, default: null },
60:     progressRole: { type: String, default: null },
61:     progressEffect: { type: String, default: null },
62:     lessonId: { type: String, default: null },
63:     // 会话分类（契约 §5.3）："drill" 真实球台成绩 / "cognitive" 屏内认知测验 / "tool" 工具活跃度。
64:     // mongoose 默认 strict: true 会丢弃未声明字段，缺这行客户端上传的 kind 会被静默吞掉。
65:     // 不用 enum 约束：客户端 schema 里 kind 是 String，未知取值应原样存下而不是整条写入失败。
66:     kind: { type: String, default: "drill", index: true },
67:     drillEntries: [drillEntrySchema],
68:   },
69:   { timestamps: true }
70: );
71: 
72: trainingSessionSchema.index({ userId: 1, updatedAt: 1 });
73: trainingSessionSchema.index({ userId: 1, clientId: 1 }, { unique: true });
74: 
75: module.exports = mongoose.model("TrainingSession", trainingSessionSchema);
```

### backend/src/app.js

SHA-256: `3633e7b47b7d15c9310d7131b3d2a339bc688306bccd14fb56a332445ea952aa`

```text
28:   app.disable("x-powered-by");
29:   app.use(cors());
30:   app.use(express.json({ limit: "2mb" }));
```

### CuePhys/Data/Services/BackendSyncService.swift

SHA-256: `6bfa8b6b911bb53678ef7b5d1a45be924d599fdc2cd1602c24d9c02582e56d5d`

```text
353:     func fetchSessionsAfter(_ date: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
354:         try await fetchAllPages(path: "/training-sessions", after: date, accountID: accountID)
355:     }
356: 
357:     func fetchSessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
358:         try await fetchPage(path: "/training-sessions", after: after, cursor: cursor, accountID: accountID)
359:     }
360:     func fetchAnglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
361:         try await fetchPage(path: "/angle-tests", after: after, cursor: cursor, accountID: accountID)
362:     }
363:     private func fetchPage<Payload: Decodable & Sendable>(path: String, after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<Payload> {
364:         try Task.checkCancellation()
365:         var query = [URLQueryItem(name: "page", value: "1")]
366:         if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
367:         else { query += Self.afterQuery(after) }
368:         return try await api.request(Endpoint(.get, path, query: query, expectedAccountID: accountID))
369:     }
370: 
371:     /// Return only a complete traversal. A failed later page must not advance
372:     /// SyncRestoreService's watermark or report a partial restore as complete.
373:     private func fetchAllPages<Payload: Decodable & Sendable>(path: String, after: Date?, accountID: String) async throws -> [SyncedRecord<Payload>] {
374:         var records: [SyncedRecord<Payload>] = []
375:         var cursor: String?
376:         var seen = Set<String>()
377:         repeat {
378:             try Task.checkCancellation()
379:             let page: SyncRestorePage<Payload> = try await fetchPage(path: path, after: after, cursor: cursor, accountID: accountID)
380:             records.append(contentsOf: page.items)
381:             cursor = page.nextCursor
382:             if let cursor, cursor.isEmpty || !seen.insert(cursor).inserted {
383:                 throw URLError(.badServerResponse)
384:             }
385:         } while cursor != nil
386:         return records
```

### CuePhys/Data/Services/APIClient.swift

SHA-256: `359753976660b3ee28994e17fec799a315a58e650e5835e1877c2c5968af4c31`

```text
110:     }
111: 
112:     // MARK: - Public
113: 
114:     func request<T: Decodable>(_ endpoint: Endpoint) async throws -> T {
115:         let data = try await requestData(endpoint)
116:         if T.self == EmptyResponse.self {
117:             return EmptyResponse() as! T
118:         }
119:         return try decoder.decode(T.self, from: data)
120:     }
121: 
238:     }
239: 
240:     private func perform(_ request: URLRequest) async throws -> (Data, URLResponse) {
241:         do {
242:             return try await session.data(for: request, delegate: APIRedirectDelegate())
243:         } catch {
244:             let code = (error as NSError).code
245:             Logger(subsystem: "com.youbilliards.cuephys", category: "Auth")
246:                 .error("API transport failed; code=\(code)")
247:             throw AppError.networkError("网络连接失败，请检查网络后重试")
248:         }
```

### CuePhys/Data/Services/SyncRestoreService.swift

SHA-256: `3a90642a17f1c38a32d5902a6e0cccb0429e0636a3c5eb563d0fc3467e8ae315`

```text
45: // Compatibility for value-only fixtures. The live adapter always uses real pages.
46: extension SyncRestoreBackend {
47:     func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
48:         guard cursor == nil else { throw URLError(.badServerResponse) }
49:         return try await .init(items: fetchSessions(after: after, accountID: accountID), nextCursor: nil)
50:     }
51:     func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
52:         guard cursor == nil else { throw URLError(.badServerResponse) }
53:         return try await .init(items: fetchAngleTests(after: after, accountID: accountID), nextCursor: nil)
54:     }
55: }
56: struct LiveSyncRestoreBackend: SyncRestoreBackend {
57:     var service: BackendSyncService = .shared
58:     func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
59:         try await service.fetchSessionsAfter(after, accountID: accountID)
60:     }
61:     func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] {
62:         try await service.fetchAngleTestsAfter(after, accountID: accountID)
63:     }
64:     func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
65:         try await service.fetchSessionPage(after: after, cursor: cursor, accountID: accountID)
66:     }
67:     func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
68:         try await service.fetchAnglePage(after: after, cursor: cursor, accountID: accountID)
69:     }
151:                 let after = mode == .full ? nil : anchor(kind, userId: userId)
152:                 var cursor: String?, seen = Set<String>(), maximum: Date?, missing = false
153:                 var batchLimits = initialLimits
154:                 repeat {
155:                     try lease.withActive { }
156:                     guard authorize() else { throw CancellationError() }
157:                     let next: String?
158:                     if kind == .sessions {
159:                         let page = try await backend.sessionPage(after: after, cursor: cursor, accountID: userId)
160:                         next = page.nextCursor
161:                         if page.items.isEmpty && next != nil { throw URLError(.badServerResponse) }
162:                         try validateCursor(next, seen: &seen)
163:                         metrics.pages += 1
164:                         var offset = 0
165:                         while offset < page.items.count {
166:                             try lease.withActive { }
167:                             guard authorize() else { throw CancellationError() }
168:                             let ids = Set(page.items[offset...].prefix(max(1, batchLimits.records)).compactMap { UUID(uuidString: $0.payload.clientId) })
169:                             let result = try await retryPreparedBatch {
170:                                 let worker = await SyncRestoreWorker.make(container: container)
171:                                 return try await worker.sessions(page.items[offset...], limits: batchLimits,
172:                                     lease: lease, authorize: {
173:                                         try self.validateBatch(ids: ids, entity: "TrainingSession", lease: lease, authorize: authorize)
174:                                     }, persist: persist)
175:                             }
176:                             offset += result.processed; summary.insertedSessions += result.inserted; summary.skippedSessions += result.skipped
177:                             metrics.append(result); adapt(&batchLimits, result: result)
178:                         }
179:                         observeDates(page.items.map(\.updatedAt), maximum: &maximum, missing: &missing)
180:                     } else {
181:                         let page = try await backend.anglePage(after: after, cursor: cursor, accountID: userId)
182:                         next = page.nextCursor
183:                         if page.items.isEmpty && next != nil { throw URLError(.badServerResponse) }
184:                         try validateCursor(next, seen: &seen)
185:                         metrics.pages += 1
186:                         var offset = 0
187:                         while offset < page.items.count {
188:                             try lease.withActive { }
189:                             guard authorize() else { throw CancellationError() }
190:                             let ids = Set(page.items[offset...].prefix(max(1, batchLimits.records)).compactMap { UUID(uuidString: $0.payload.clientId) })
191:                             let result = try await retryPreparedBatch {
192:                                 let worker = await SyncRestoreWorker.make(container: container)
193:                                 return try await worker.angles(page.items[offset...], limits: batchLimits,
194:                                     lease: lease, authorize: {
195:                                         try self.validateBatch(ids: ids, entity: "AngleTestResult", lease: lease, authorize: authorize)
196:                                     }, persist: persist)
197:                             }
198:                             offset += result.processed; summary.insertedAngleTests += result.inserted; summary.skippedAngleTests += result.skipped
199:                             metrics.append(result); adapt(&batchLimits, result: result)
200:                         }
201:                         observeDates(page.items.map(\.updatedAt), maximum: &maximum, missing: &missing)
202:                     }
203:                     cursor = next
204:                 } while cursor != nil
```

### CuePhys/Data/Services/SyncRestoreWorker.swift

SHA-256: `e97ab4bd0ad46965e7685d794d2a56db0936e9e3b8da246a28972b469cb74274`

```text
4: /// One bounded transaction per fresh actor/context. Only DTOs and scalar metrics
5: /// cross the executor. Construction and SQLite work are both asserted off-main.
6: actor SyncRestoreWorker: ModelActor {
7:     nonisolated let modelContainer: ModelContainer
8:     nonisolated let modelExecutor: any ModelExecutor
9:     enum Failure: Error { case stalePreparation }
10:     struct Limits: Sendable {
11:         var records = 32
12:         var bytes = 2 * 1_024 * 1_024
13:         var seconds: TimeInterval = 0.008
14:     }
15:     struct Result: Sendable {
16:         var processed = 0, inserted = 0, skipped = 0, bytes = 0
17:         var preparationSeconds: TimeInterval = 0
18:         var seconds: TimeInterval = 0
19:         var queries = 0
20:     }
21:     private init(container: ModelContainer) {
22:         precondition(!Thread.isMainThread)
23:         modelContainer = container
24:         let context = ModelContext(container); context.autosaveEnabled = false
25:         modelExecutor = DefaultSerialModelExecutor(modelContext: context)
26:     }
27:     static func make(container: ModelContainer) async -> SyncRestoreWorker {
28:         await withCheckedContinuation { continuation in
29:             DispatchQueue.global(qos: .utility).async {
30:                 continuation.resume(returning: SyncRestoreWorker(container: container))
31:             }
32:         }
33:     }
34: 
35:     func sessions(_ records: ArraySlice<SyncedRecord<TrainingSessionDTO>>, limits: Limits,
36:                   lease: TrainingReadLease, authorize: @escaping @MainActor @Sendable () throws -> Void,
37:                   persist: @escaping @Sendable (ModelContext) throws -> Void) async throws -> Result {
38:         let preparationStarted = Date()
39:         try await authorize()
40:         let preparedBatch = bounded(records, limits: limits, bytes: { $0.payload.estimatedRestoreBytes })
41:         let prepared = try await offMain { worker in
42:             try await worker.prepareSessions(preparedBatch, lease: lease)
43:         }
191:     private func bounded<T>(_ records: ArraySlice<T>, limits: Limits, bytes: (T) -> Int) -> ArraySlice<T> {
192:         var end = records.startIndex, total = 0
193:         for record in records.prefix(max(1, limits.records)) {
194:             let size = bytes(record)
195:             if end > records.startIndex && size > max(1, limits.bytes) - total { break }
196:             total += size; end += 1
197:         }
198:         // A single large legal row runs alone; its payload is never truncated.
199:         return records[..<end]
200:     }
201:     /// DTO → 实体重建。9 个 v36 W1 新字段全部还原，`unitLabel` 尤其不能丢：
```

## D05-E06

### CuePhys/Data/Services/TodayTrainingScheduleService.swift

SHA-256: `a44855e009a93acac0738e0188a301acf198263a670a284c391f748e8e1ad16b`

```text
202:     func today(ownerKey: String, createIfNeeded: Bool = true) throws -> TodayTrainingSchedule? {
203:         let date = now()
204:         let key = Self.localDayKey(for: date, timeZone: timeZone)
205:         let all = try schedules(ownerKey: ownerKey)
206:         for schedule in all where schedule.archivedAt == nil && schedule.localDayKey < key {
207:             schedule.archivedAt = date
208:             schedule.updatedAt = date
209:         }
210:         if let current = Self.currentSchedule(in: all, ownerKey: ownerKey, dayKey: key) {
211:             if context.hasChanges { try context.saveTrainingChanges() }
212:             return current
213:         }
214:         guard createIfNeeded else {
215:             if context.hasChanges { try context.saveTrainingChanges() }
216:             return nil
217:         }
218:         let schedule = TodayTrainingSchedule(
219:             ownerKey: ownerKey,
220:             localDayKey: key,
221:             calendarIdentifier: calendarIdentifier,
222:             timeZoneIdentifier: timeZone.identifier,
223:             createdAt: date
224:         )
225:         context.insert(schedule)
226:         try context.saveTrainingChanges()
227:         return schedule
411:     func latestArchivedWithUnfinished(ownerKey: String) throws -> TodayTrainingSchedule? {
412:         try schedules(ownerKey: ownerKey)
413:             .filter { $0.archivedAt != nil && $0.items.contains(where: Self.isUnfinished) }
414:             .max { $0.localDayKey < $1.localDayKey }
435:     @discardableResult
436:     func carryForwardLatestUnfinished(
437:         ownerKey: String,
438:         activePlan: UserActivePlan?,
439:         officialPlan: OfficialPlan?
440:     ) throws -> [AddResult] {
441:         guard let previous = try latestArchivedWithUnfinished(ownerKey: ownerKey) else { return [] }
442:         let dayKey = Self.localDayKey(for: now(), timeZone: timeZone)
443:         let currentItems = Self.currentSchedule(in: try schedules(ownerKey: ownerKey), ownerKey: ownerKey, dayKey: dayKey)?.items ?? []
444:         let sourceItems = Self.carryForwardCandidates(
445:             from: previous, todayItems: currentItems, activePlanID: activePlan?.planId)
446:         for item in sourceItems { try access.require(ScheduledTrainingBlock(item: item)) }
447:         var results: [AddResult] = []
448: 
449:         if let activePlan, let officialPlan, activePlan.planId == officialPlan.id {
450:             let ids = Set(sourceItems.compactMap { item in
451:                 item.planId == officialPlan.id ? item.lessonId : nil
452:             })
453:             results += try addOfficialLessons(plan: officialPlan, lessonIDs: ids, activePlan: activePlan)
454:         }
455: 
456:         let schedule = try requiredToday(ownerKey: ownerKey)
483:     static func currentSchedule(in schedules: [TodayTrainingSchedule], ownerKey: String,
484:                                 dayKey: String) -> TodayTrainingSchedule? {
485:         schedules.filter {
486:             $0.ownerKey == ownerKey && $0.localDayKey == dayKey && $0.archivedAt == nil
487:         }.sorted {
488:             if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
489:             return $0.id.uuidString > $1.id.uuidString
490:         }.first
491:     }
492: 
493:     private func requiredToday(ownerKey: String) throws -> TodayTrainingSchedule {
494:         guard let schedule = try today(ownerKey: ownerKey) else { throw Error.sourceUnavailable }
495:         return schedule
496:     }
497: 
498:     private func schedules(ownerKey: String) throws -> [TodayTrainingSchedule] {
499:         try context.fetch(FetchDescriptor(predicate: #Predicate<TodayTrainingSchedule> {
500:             $0.ownerKey == ownerKey
501:         }))
```

### CuePhys/Features/Training/Views/TrainingHomeView.swift

SHA-256: `60474ea5a5545c39c8eca4ff7cfa30499146a31ce09945dc42318ce0952b8c1c`

```text
169:         .task {
170:             #if DEBUG && targetEnvironment(simulator)
171:             // Exercise a genuinely unfinished local load in UI tests. No progress
172:             // value is injected; the production receipts still decide the value.
173:             if ProcessInfo.processInfo.arguments.contains("-startup.slowContent") {
174:                 do { try await Task.sleep(for: .seconds(8)) }
175:                 catch { return }
176:             }
177:             #endif
178:             profile.load(from: authState.currentUser)
179:             installV54ScheduleFixtureIfNeeded()
180:             _ = try? await TrainingWriteAdmission.perform(in: modelContext.container) {
181:                 guard CurrentOwnerContext.shared.ownerKey == ownerKey else { throw CancellationError() }
182:                 return try TodayTrainingScheduleService(context: modelContext)
183:                     .today(ownerKey: ownerKey, createIfNeeded: false)
184:             }
185:             await viewModel.load(context: modelContext, ownerKey: ownerKey)
186:             await installDailyClearanceHomeFixtureIfNeeded()
187:             refreshDailyClearanceState()
188:             guard !Task.isCancelled, CurrentOwnerContext.shared.ownerKey == ownerKey else { return }
189:             let todayReadSucceeded = refreshTodayRead()
190:             startupReport(viewModel.progressError == nil && todayReadSucceeded ? .contentLoaded : .failed)
1242:     private func carryForward(_ archived: TodayTrainingSchedule) {
1243:         guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
1244:             trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { carryForward(archived) }
1245:             return
1246:         }
1247:         let active = PlanProgressService.currentOfficialPlan(in: activePlans)
1248:         let official = active.flatMap { PlanContentService.decodePlanFromBundle(id: $0.planId) }
1249:         do {
1250:             _ = try TodayTrainingScheduleService(context: modelContext).carryForwardLatestUnfinished(
1251:                 ownerKey: ownerKey, activePlan: active, officialPlan: official
1252:             )
1253:             BTToast.present("已加入今天") { toast = $0 }
1254:         } catch {
1255:             BTToast.present("加入失败，请稍后重试", tone: .error) { toast = $0 }
1256:         }
```

## D05-E07

### CuePhys/Data/Services/DrillContentService.swift

SHA-256: `4b77ded4a3f445d4fa0468d2d104cb1cdbfec135e8c79fcf1da11192613e50de`

```text
511: actor DrillContentService {
512: 
513:     static let shared = DrillContentService()
514:     private init() {}
515: 
516:     // MARK: Bundle
517: 
518:     func loadFallbackDrills() -> [DrillContent] {
519:         guard let index = loadDrillIndex() else { return [] }
520:         return index.allDrillIds.compactMap { drillId in
521:             loadDrillFromBundle(id: drillId)
522:         }
523:     }
524: 
525:     func loadDrillIndex() -> DrillIndex? {
526:         guard let indexURL = Bundle.main.url(forResource: "index", withExtension: "json", subdirectory: "Drills") else {
527:             DrillContentDiagnostics.logMissingResource(name: "Drills/index.json")
528:             return nil
529:         }
530:         do {
531:             return try JSONDecoder().decode(DrillIndex.self, from: try Data(contentsOf: indexURL))
532:         } catch {
533:             DrillContentDiagnostics.logDecodeFailure(resource: "Drills/index.json", error: error)
534:             return nil
535:         }
536:     }
537: 
538:     func loadDrillFromBundle(id: String) -> DrillContent? {
539:         Self.decodeDrillFromBundle(id: id)
540:     }
541: 
542:     /// 同步读取（只读 Bundle，不访问 actor 状态）。SwiftData 迁移与构建器回填需要一条
543:     /// 不经 `await` 的入口（同 `PlanContentService.decodePlanFromBundle`）。
544:     nonisolated static func decodeDrillFromBundle(id: String) -> DrillContent? {
545:         for category in DrillCategory.allCases.map(\.rawValue) {
546:             guard let url = Bundle.main.url(
547:                 forResource: id, withExtension: "json", subdirectory: "Drills/\(category)"
548:             ) else { continue }
549:             do {
550:                 return try JSONDecoder().decode(DrillContent.self, from: try Data(contentsOf: url))
551:             } catch {
552:                 // 解码失败不再静默：文件确实在这个 category 下，继续扫其余 category 也只会
553:                 // 一无所获，故就地报告并返回 nil（签名不变，调用方 compactMap 行为不变）。
554:                 DrillContentDiagnostics.logDecodeFailure(resource: "Drills/\(category)/\(id).json",
555:                                                         error: error)
556:                 return nil
557:             }
558:         }
559:         DrillContentDiagnostics.logMissingResource(name: "Drills/*/\(id).json")
560:         return nil
561:     }
562: 
563:     /// 该 drill 的球形数。优先取剂量声明（v31 内容批落地后为权威），回落到多球形精讲段数；
564:     /// 两者都没有则按单球形算 1（契约 §5.6：无球形声明按 1 球形处理）。
565:     /// ⚠️ 这不是球形几何真源——几何真源是序列文件（契约 §1.1），Bundle 内以
566:     /// `DrillBoards/` 承载；此处只用于剂量折算这类不涉及几何的场景。
567:     nonisolated static func formationCount(forDrillId id: String) -> Int {
568:         guard let drill = decodeDrillFromBundle(id: id) else { return 1 }
569:         if let perFormation = drill.sets.perFormation, !perFormation.isEmpty {
570:             return perFormation.count
571:         }
572:         if let formations = drill.tutorial?.formations, !formations.isEmpty {
573:             return formations.count
574:         }
575:         return 1
```

### CuePhys/Data/Services/DrillTrainingPlanService.swift

SHA-256: `eaadba341871622d24c9852d184f7977b1ffa19b6c3351d5d859ee22d9e702ae`

```text
18:     var decision: (Bool) -> ProAccessPolicy.Decision
19:     var drillRequirement: (String) -> Bool?
20: 
21:     static var live: Self {
22:         Self(decision: { SubscriptionManager.shared.accessDecision(requiresPremium: $0) },
23:              drillRequirement: { DrillContentService.decodeDrillFromBundle(id: $0)?.isPremium })
24:     }
25: 
26:     func require(_ premium: Bool) throws {
27:         switch decision(premium) {
28:         case .allowed: return
29:         case .requiresLogin: throw Failure.loginRequired
30:         case .checkingEntitlements: throw Failure.checking
31:         case .requiresPro: throw Failure.proRequired
32:         }
33:     }
34: 
35:     func requireDrills(_ ids: [String]) throws {
36:         let requirements = try ids.map { id -> Bool in
37:             guard let premium = drillRequirement(id) else { throw Failure.unavailable }
38:             return premium
39:         }
40:         try require(requirements.contains(true))
41:     }
42: 
43:     func require(_ block: ScheduledTrainingBlock) throws {
44:         guard block.ownerKey == CurrentOwnerContext.shared.ownerKey else { throw Failure.unavailable }
45:         if block.sourceKind == TodayScheduleSourceKind.officialLesson {
46:             let payload = try JSONDecoder().decode(ScheduledLessonPayload.self, from: block.payloadSnapshot)
47:             guard let premium = PlanContentService.decodePlanFromBundle(id: payload.planID)?.isPremium
48:                     ?? payload.requiresPremium else { throw Failure.unavailable }
49:             try require(premium)
50:         }
51:         for drill in block.drills {
52:             guard let premium = drillRequirement(drill.drillID) ?? drill.requiresPremium else { throw Failure.unavailable }
53:             try require(premium)
54:         }
55:     }
56: 
57:     func require(_ mode: TrainingMode) throws {
58:         switch mode {
59:         case .free: break
60:         case .plan(let drills, let planID):
61:             if let planID, UUID(uuidString: planID) == nil {
62:                 guard let plan = PlanContentService.decodePlanFromBundle(id: planID) else { throw Failure.unavailable }
63:                 try require(plan.isPremium)
64:             }
65:             try requireDrills(drills.map(\.drillId))
66:         case .scheduled, .scheduledSequence:
67:             for block in mode.scheduledBlocks { try require(block) }
68:         }
```

### CuePhys/Data/Services/TodayTrainingScheduleService.swift

SHA-256: `a44855e009a93acac0738e0188a301acf198263a670a284c391f748e8e1ad16b`

```text
239:         let ownerKey = activePlan.ownerKey
240:         try access.require(plan.isPremium)
241:         let flattened = Self.flatten(plan)
242:         let ordinalByID = Dictionary(uniqueKeysWithValues: flattened.enumerated().map { ($0.element.lesson.id, $0.offset) })
243:         let requested = try lessonIDs.map { id -> Int in
244:             guard let ordinal = ordinalByID[id] else { throw Error.lessonNotFound }
245:             return ordinal
246:         }
247:         let currentOrdinal = activePlan.currentLessonId.flatMap { ordinalByID[$0] }
248:         try access.requireDrills(requested.flatMap { flattened[$0].lesson.phases.flatMap { $0.drills.map(\.drillId) } })
249:         let schedule = try requiredToday(ownerKey: ownerKey)
267:         for ordinal in requested.sorted() {
268:             let value = flattened[ordinal]
269:             if let existing = unfinishedItem(
270:                 in: schedule, sourceKind: TodayScheduleSourceKind.officialLesson,
271:                 sourceID: value.lesson.id
272:             ) {
273:                 results.append(.alreadyPresent(existing))
274:                 continue
275:             }
276:             let payload = try JSONEncoder().encode(ScheduledLessonPayload(
277:                 version: 1, planID: plan.id, planTitle: plan.nameZh,
278:                 stageID: value.stage.id, stageTitle: value.stage.title,
279:                 lesson: value.lesson,
280:                 drills: Self.snapshots(for: value.lesson), requiresPremium: plan.isPremium
281:             ))
532:     private static func snapshots(for lesson: PlanLesson) -> [ScheduledDrillSnapshot] {
533:         lesson.phases.flatMap { phase in
534:             phase.drills.map {
535:                 snapshot(
536:                     drillID: $0.drillId,
537:                     fallbackName: $0.drillId,
538:                     dose: $0.dose,
539:                     phaseType: phase.type,
540:                     phaseTitle: phase.typeZh
541:                 )
542:             }
543:         }
544:     }
545: 
546:     private static func snapshot(
547:         drillID: String,
548:         fallbackName: String,
549:         dose: PlanDrillDose?,
550:         phaseType: String,
551:         phaseTitle: String
552:     ) -> ScheduledDrillSnapshot {
553:         let content = DrillContentService.decodeDrillFromBundle(id: drillID)
554:         let resolved = TrainingDoseResolver.resolve(
555:             content: content,
556:             dose: dose,
557:             formationOptions: TrainingDoseResolver.formationOptions(forDrillId: drillID)
558:         )
559:         return ScheduledDrillSnapshot(
560:             drillID: drillID,
561:             name: content?.nameZh ?? fallbackName,
562:             description: content?.description ?? "",
563:             coachingPoints: content?.coachingPoints ?? [],
564:             sets: resolved.plannedSets.map(ScheduledSetSnapshot.init),
565:             phaseType: phaseType,
566:             phaseTitle: phaseTitle,
567:             animation: content?.animation,
568:             level: content?.level,
569:             category: content?.category ?? "",
570:             subcategory: content?.subcategory ?? "",
571:             standardCriteria: content?.standardCriteria ?? "",
572:             requiresPremium: content?.isPremium
573:         )
574:     }
```

### CuePhys/Features/Training/Views/PlanDetailView.swift

SHA-256: `e8cb17a0e78f05869ed4370f05c811b074932468d0792f919fb644bb25aa7bd0`

```text
819:     private func addSelectionToToday(_ plan: OfficialPlan) {
820:         guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
821:             trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { addSelectionToToday(plan) }
822:             return
823:         }
824:         let descriptor = FetchDescriptor<UserActivePlan>(
825:             predicate: #Predicate { $0.ownerKey == ownerKey }
826:         )
827:         guard let record = (try? modelContext.fetch(descriptor))?.first(where: {
828:             $0.planId == plan.id
829:         }) else {
830:             BTToast.present("请先开始此计划", tone: .warning) { toast = $0 }
831:             return
832:         }
833:         do {
834:             let results = try TodayTrainingScheduleService(context: modelContext)
835:                 .addOfficialLessons(plan: plan, lessonIDs: selectedLessonIDs, activePlan: record)
836:             let added = results.filter {
837:                 if case .added = $0 { return true }
838:                 return false
839:             }.count
840:             showArrangeSheet = false
841:             BTToast.present(added == 0 ? "所选课程已在今日安排" : "已加入今日安排") { toast = $0 }
842:         } catch let error as ProContentAccess.Failure {
843:             BTToast.present(error.localizedDescription, tone: .warning) { toast = $0 }
844:         } catch {
845:             BTToast.present("加入失败，请稍后重试", tone: .error) { toast = $0 }
```

## D05-TEST-SOURCE

### CuePhysTests/SyncQueueManagerTests.swift

SHA-256: `723e5b59b954f9b26fd9a46055d77333f34f53cb0eeb02878479dc9a14d7790b`

```text
1: import XCTest
2: import SwiftData
3: @testable import CuePhys
4: 
5: @MainActor
6: final class SyncQueueManagerTests: XCTestCase {
7: 
8:     var container: ModelContainer!
9:     var context: ModelContext!
10: 
11:     override func setUp() {
12:         super.setUp()
13:         container = ModelContainerFactory.makeInMemoryContainer()
14:         context = container.mainContext
15:         SyncQueueManager.shared.configure(context: context)
16:     }
17: 
18:     override func tearDown() {
19:         container = nil
20:         context = nil
21:         super.tearDown()
22:     }
23: 
24:     func test_pendingCount_initiallyZero() {
25:         let count = SyncQueueManager.shared.pendingCount()
26:         XCTAssertEqual(count, 0)
27:     }
28: 
29:     func test_enqueue_incrementsCount() async throws {
30:         SyncQueueManager.shared.enqueue(
31:             entityType: "TrainingSession", entityId: UUID(), operation: "create"
32:         )
33:         try await waitForPersistedItems(1)
34:         let count = SyncQueueManager.shared.pendingCount()
35:         XCTAssertEqual(count, 1)
36:     }
37: 
38:     func test_enqueue_multiple() async throws {
39:         SyncQueueManager.shared.enqueue(
40:             entityType: "TrainingSession", entityId: UUID(), operation: "create"
41:         )
42:         SyncQueueManager.shared.enqueue(
43:             entityType: "AngleTestResult", entityId: UUID(), operation: "create"
44:         )
45:         SyncQueueManager.shared.enqueue(
46:             entityType: "TrainingSession", entityId: UUID(), operation: "update"
47:         )
48:         try await waitForPersistedItems(3)
49:         let count = SyncQueueManager.shared.pendingCount()
50:         XCTAssertEqual(count, 3)
51:     }
52: 
53:     func test_enqueue_storesCorrectData() async throws {
54:         let entityId = UUID()
55:         SyncQueueManager.shared.enqueue(
56:             entityType: "TrainingSession", entityId: entityId, operation: "create"
57:         )
58: 
59:         try await waitForPersistedItems(1)
60:         let descriptor = FetchDescriptor<SyncPendingItem>()
61:         let items = try context.fetch(descriptor)
62:         XCTAssertEqual(items.count, 1)
63:         XCTAssertEqual(items.first?.entityType, "TrainingSession")
64:         XCTAssertEqual(items.first?.entityId, entityId)
65:         XCTAssertEqual(items.first?.operation, "create")
66:     }
67: 
68:     // enqueue obtains a write permit asynchronously; assertions concern committed
69:     // work, not whether MainActor happened to schedule that task immediately.
70:     private func waitForPersistedItems(_ expected: Int) async throws {
71:         let deadline = ContinuousClock.now.advanced(by: .seconds(2))
72:         while ContinuousClock.now < deadline {
73:             let reader = ModelContext(container)
74:             if try reader.fetchCount(FetchDescriptor<SyncPendingItem>()) == expected { return }
75:             await Task.yield()
76:         }
77:         XCTFail("Upload intents did not become durable before the deadline")
78:     }
79: 
80: }
```

### CuePhysTests/OtherPracticeRecoveryTests.swift

SHA-256: `c62a37038200c3c91b18c602755dd8a096d2b0725fe1ae92cb8f12d0f4383ab9`

```text
168:     func testBankMixedHistoryAndRejectedRestorationPreserveBytesInBothViews() async throws {
169:         let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
170:         for is3D in [false, true] {
171:             for future in [false, true] {
172:                 try await withStoreAsync { context, owner, defaults, limiter in
173:                     let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("No submitted attempts") })
174:                     let valid = BankPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
175:                     try repo.save(valid)
176:                     var old = BankPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
177:                     if future { old.version += 1 } else { old.judgementVersion = nil }
178:                     let oldBytes = try old.encodedPayload()
179:                     let oldRow = TrainingSession(kind: TrainingSessionKind.bankPractice, ownerKey: owner.ownerKey)
180:                     oldRow.id = old.id; oldRow.sourceId = "bankPractice2D"; oldRow.sourcePayloadSnapshot = oldBytes
181:                     context.insert(oldRow)
182:                     let bad = TrainingSession(kind: TrainingSessionKind.bankPractice, ownerKey: owner.ownerKey)
183:                     bad.sourceId = "bankPractice2D"; bad.sourcePayloadSnapshot = Data("corrupt old record".utf8); context.insert(bad)
184:                     try context.saveTrainingChanges()
185:                     let recovery = try repo.recovery(is3D: is3D, compatible: { $0.canResumeCurrentTraining })
186:                     XCTAssertEqual(recovery.candidate?.id, valid.id); XCTAssertEqual(recovery.rejectedCandidate?.id, old.id)
187:                     XCTAssertEqual(recovery.unreadableCount, 1); XCTAssertEqual(recovery.incompatibleCount, 1)
188:                     let goodVM = BankPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
189:                     goodVM.attach(repository: repo)
190:                     XCTAssertEqual(goodVM.phase, .aiming); XCTAssertEqual(goodVM.record?.id, valid.id)
191:                     XCTAssertNil(goodVM.message); XCTAssertNil(goodVM.recoveryIssue); XCTAssertFalse(context.hasChanges)
192:                     // Remove only the valid fixture, to exercise the rejected-only branch independently.
193:                     let goodRow = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == valid.id })
194:                     context.deleteTrainingModel(goodRow); try context.saveTrainingChanges()
195:                     let vm = BankPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
196:                     vm.attach(repository: repo)
197:                     XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
198:                     XCTAssertEqual(vm.record?.id, old.id); XCTAssertFalse(vm.cancelSettings())
199:                     vm.suspendTeachingActivity()
200:                     XCTAssertNil(vm.message); XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes); XCTAssertFalse(context.hasChanges)
201:                     vm.start(.init(), prepared: prepared)
202:                     for _ in 0..<200 where vm.phase != .aiming { try await Task.sleep(for: .milliseconds(10)) }
203:                     XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNotEqual(vm.record?.id, old.id)
204:                     if future { XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes) }
205:                     else {
206:                         let ended = try BankPracticeRecord.decodePayload(XCTUnwrap(oldRow.sourcePayloadSnapshot))
207:                         XCTAssertEqual(ended.status, .ended); XCTAssertEqual(ended.attempts.count, old.attempts.count)
208:                         XCTAssertEqual(ended.judgementVersion, old.judgementVersion)
209:                     }
210:                     XCTAssertEqual(bad.sourcePayloadSnapshot, Data("corrupt old record".utf8))
211:                     XCTAssertEqual(limiter.questionsUsedToday, 0)
212:                 }
213:             }
214:         }
215:     }
216:     private final class BankRepository: BankPracticeRepository {
217:         var ownerKey = "test", failing = true
218:         var saved: BankPracticeRecord?, writes = 0
219:         var failSubmitted = false
220:         func save(_ record: BankPracticeRecord) throws {
221:             if failSubmitted && !record.attempts.isEmpty { throw CocoaError(.fileWriteOutOfSpace) }
222:             saved = record; writes += 1
223:         }
224:         func saveAtomically(_ records: [BankPracticeRecord]) throws { if let last = records.last { try save(last) } }
225:         func resumable(is3D: Bool) throws -> BankPracticeRecord? {
226:             if failing { throw CocoaError(.fileReadCorruptFile) }; return saved
227:         }
228:     }
229:     func testBankReadFailureRequiresSuccessfulRetryBeforeStart() throws {
230:         let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
231:         try withStore { _, _, defaults, limiter in
232:             let repo = BankRepository(), vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
233:             vm.attach(repository: repo)
234:             XCTAssertEqual(vm.recoveryIssue, .readFailed); XCTAssertNil(vm.message)
235:             vm.start(.init(), prepared: prepared); XCTAssertNil(vm.record); XCTAssertEqual(repo.writes, 0)
236:             repo.failing = false; vm.retryRecovery()
237:             XCTAssertNil(vm.recoveryIssue); XCTAssertEqual(vm.phase, .settings)
238:             XCTAssertEqual(repo.writes, 0); XCTAssertEqual(limiter.questionsUsedToday, 0)
239:         }
240:     }
```

### CuePhysTests/CustomFormationSyncTests.swift

SHA-256: `a68a876cab0a521be40cca70a113e4af69ee82d90b2fa146eb70b53e230856c8`

```text
1: import XCTest
2: @testable import CuePhys
3: 
4: @MainActor
5: final class CustomFormationSyncTests: XCTestCase {
6:     var directory: URL!
7:     override func setUpWithError() throws {
8:         directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
9:         try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
10:     }
11:     override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }
12:     func store(_ owner: String = "account:a") -> CustomFormationRepository { .init(ownerKey: owner, directory: directory) }
13:     func template(_ name: String = "两颗球") -> CustomFormationTemplate {
14:         let keys = [PositionPlayBall.instanceKey(number: 1), PositionPlayBall.instanceKey(number: 2)]
15:         let a = FormationVertex(x: -0.5, z: 0), b = FormationVertex(x: 0.5, z: 0)
16:         return .init(name: name, ballKeys: keys, board: .init(onTable: ["cueBall": .init(x: 0.2, y: 0.4), keys[0]: .init(x: 0.3, y: 0.25), keys[1]: .init(x: 0.7, y: 0.25)]),
17:                      drawing: .init(vertices: [a,b], lines: [.init(start: a.id, end: b.id, balls: keys)]))
18:     }
19:     func record(_ t: CustomFormationTemplate, revision: Int = 1, deleted: Bool = false) -> FormationRemoteRecord {
20:         .init(clientId: t.id, revision: revision, deleted: deleted, schemaVersion: 1, template: deleted ? nil : t, modifiedAt: Date())
21:     }
22:     func testV1MigrationBacksUpAndPreservesIdentityAndDrawing() throws {
23:         let t = template(), repository = store()
24:         struct Legacy: Encodable { let version = 1; let templates: [CustomFormationTemplate]; let selectedID: UUID }
25:         let bytes = try JSONEncoder().encode(Legacy(templates: [t], selectedID: t.id))
26:         try bytes.write(to: repository.url)
27:         let a = try repository.load()
28:         XCTAssertEqual(a.version, 2); XCTAssertEqual(a.pendingCount, 1)
29:         XCTAssertTrue(try XCTUnwrap(a.templates.first).sameContent(as: t))
30:         XCTAssertEqual(try Data(contentsOf: repository.url.appendingPathExtension("v1-backup")), bytes)
31:         XCTAssertEqual(try repository.load().meta(t.id).generation, 1)
32:     }
33:     func testTwoLibraryInstancesDoNotOverwriteEachOther() throws {
34:         let a = CustomFormationLibrary(ownerKey: "account:a", directory: directory)
35:         let b = CustomFormationLibrary(ownerKey: "account:a", directory: directory)
36:         XCTAssertTrue(a.save(template("A"))); XCTAssertTrue(b.save(template("B")))
37:         XCTAssertEqual(try store().load().templates.count, 2)
38:     }
39:     func testNewEditDuringUploadKeepsPendingGenerationAndImmutableRetry() throws {
40:         let t = template(), r = store(); try r.put(t)
41:         let op = try XCTUnwrap(r.nextOperation(t.id))
42:         var newer = t; newer.name = "新修改"; try r.put(newer, basedOn: t)
43:         let retry = try XCTUnwrap(store().nextOperation(t.id))
44:         XCTAssertEqual(retry.operationId, op.operationId); XCTAssertEqual(retry.template?.name, t.name)
45:         try r.acknowledge(op, record: record(t), conflict: false)
46:         let state = try r.load(); XCTAssertEqual(state.templates.first?.name, newer.name); XCTAssertTrue(state.meta(t.id).dirty)
47:         let next = try XCTUnwrap(r.nextOperation(t.id)); XCTAssertEqual(next.baseRevision, 1); XCTAssertEqual(next.template?.name, newer.name)
48:     }
49:     func testDeleteDuringUnknownCreateReceiptSurvivesRestart() throws {
50:         let t = template(), r = store(); try r.put(t)
51:         let op = try XCTUnwrap(r.nextOperation(t.id)); try r.remove(t.id)
52:         XCTAssertEqual(try store().nextOperation(t.id)?.operationId, op.operationId)
53:         try r.acknowledge(op, record: record(t), conflict: false)
54:         XCTAssertTrue(try r.load().templates.isEmpty)
55:         let deletion = try XCTUnwrap(r.nextOperation(t.id)); XCTAssertTrue(deletion.deleted); XCTAssertEqual(deletion.baseRevision, 1)
88:     func testOpenEditorDoesNotOverwriteBackgroundUpdate() throws {
89:         let t = template(), r = store(); try r.apply([record(t)], cursor: 1)
90:         var remote = t; remote.name = "远端"; try r.apply([record(remote, revision: 2)], cursor: 2)
91:         var edited = t; edited.name = "编辑中"
92:         try r.put(edited, basedOn: t)
93:         XCTAssertEqual(try r.load().templates.count, 2)
94:     }
95:     func testInvalidPageDoesNotAdvanceCursorOrPartiallyApply() throws {
96:         let r = store(), t = template()
97:         var invalid = template(); invalid.name = ""
98:         XCTAssertThrowsError(try r.apply([record(t), record(invalid)], cursor: 2))
99:         XCTAssertEqual(try r.load().cursor, 0); XCTAssertTrue(try r.load().templates.isEmpty)
100:     }
129:     func testConsentOrOwnerChangeDuringResponseDoesNotAcknowledge() async throws {
130:         let t = template(), r = store(); try r.put(t)
131:         let backend = FormationBackendStub(record: record(t)); var allowed = true
132:         backend.onMutation = { allowed = false }
133:         _ = await CustomFormationSyncService(backend: backend).sync(userID: "a", repository: r, shouldContinue: { allowed })
134:         XCTAssertEqual(backend.pullCount, 0); XCTAssertTrue(try r.load().meta(t.id).dirty); XCTAssertNotNil(try r.load().meta(t.id).pending)
135:     }
136:     func testNetworkFailureRetainsOperationAndRetryAcknowledgesIt() async throws {
137:         let t = template(), r = store(); try r.put(t)
138:         let backend = FormationBackendStub(record: record(t)); backend.failMutation = true
139:         let service = CustomFormationSyncService(backend: backend)
140:         let failed = await service.sync(userID: "a", repository: r, shouldContinue: { true })
141:         XCTAssertTrue(failed.failed)
142:         let operation = try XCTUnwrap(r.load().meta(t.id).pending)
143:         XCTAssertNotNil(try r.load().syncError)
144:         backend.failMutation = false
145:         let retried = await service.sync(userID: "a", repository: r, shouldContinue: { true })
146:         XCTAssertFalse(retried.failed); XCTAssertEqual(backend.lastOperationID, operation.operationId)
147:         XCTAssertEqual(try r.load().pendingCount, 0); XCTAssertNil(try r.load().syncError)
148:     }
149:     func testLegacyOversizeDoesNotBlockOtherTemplatesUpload() async throws {
150:         let t = template(), r = store(); var legacy = template("旧超限模板")
151:         while legacy.ballKeys.count < 26 {
152:             let key = PositionPlayBall.instanceKey(number: 1)
153:             legacy.ballKeys.append(key); legacy.board.onTable[key] = .init(x: 0.5, y: 0.25)
154:         }
155:         try r.save(.init(templates: [legacy, t]))
156:         let backend = FormationBackendStub(record: record(t))
157:         let result = await CustomFormationSyncService(backend: backend).sync(userID: "a", repository: r, shouldContinue: { true })
158:         XCTAssertTrue(result.failed); XCTAssertEqual(backend.mutationCount, 1)
159:         XCTAssertEqual(try r.load().templates.first { $0.id == legacy.id }?.ballKeys.count, 26)
160:         XCTAssertFalse(try r.load().meta(t.id).dirty); XCTAssertTrue(try r.load().meta(legacy.id).dirty)
161:     }
162:     func testDisabledSyncMakesNoNetworkCalls() async throws {
163:         let t = template(), r = store(); try r.put(t)
164:         let backend = FormationBackendStub(record: record(t))
165:         _ = await CustomFormationSyncService(backend: backend).sync(userID: "a", repository: r, shouldContinue: { false })
166:         XCTAssertEqual(backend.mutationCount, 0); XCTAssertEqual(backend.pullCount, 0)
167:     }
168: }
169: @MainActor
170: private final class FormationBackendStub: CustomFormationSyncBackend {
171:     let record: FormationRemoteRecord
172:     var onMutation: (() -> Void)?
173:     var failMutation = false
174:     var lastOperationID: UUID?
175:     var mutationCount = 0
176:     var pullCount = 0
177:     init(record: FormationRemoteRecord) { self.record = record }
178:     func mutate(_ operation: FormationMutation, userID: String) async throws -> FormationMutationResponse {
179:         mutationCount += 1; lastOperationID = operation.operationId; onMutation?()
```

### CuePhysTests/TrainingReadStoreTests.swift

SHA-256: `94b83b59f54a42536a393ef2223db843b392cb2e9dda59f1db20b9fd9b941d7b`

```text
279:     func testKeysetPaginationRejectsSameCountEdits() async throws {
280:         for _ in 0..<9 { _ = add() }; try context.saveTrainingChanges()
281:         let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
282:         let generation = TrainingReadCommit.generation(in: container)
283:         let page = try await worker.page(lease: lease, generation: generation, limit: 3)
284:         XCTAssertEqual(page.sessions.count, 3)
285:         let source = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first)
286:         source.totalDurationMinutes = 88; try context.saveTrainingChanges()
287:         do { _ = try await worker.page(lease: lease, after: XCTUnwrap(page.nextKey), generation: generation, limit: 3); XCTFail("Mixed generations") }
288:         catch TrainingReadCache<String, Int>.Failure.staleRevision { }
289:     }
290: 
291:     func testVisibleRangeIsDiscoveredBeforeOlderHistory() async throws {
292:         for i in 0..<20 { let row = add(); row.date = Date(timeIntervalSince1970: Double(i) * 86400) }
293:         try context.save()
294:         let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
295:         let range = DateInterval(start: Date(timeIntervalSince1970: 18 * 86400), end: Date(timeIntervalSince1970: 20 * 86400))
296:         let report = try await worker.step(lease: lease, preferredRange: range,
297:             limits: .init(discoveryRows: 4, decodeRows: 4))
298:         XCTAssertEqual(report.discovered, 2); XCTAssertEqual(report.decoded, 2)
299:         let page = try await worker.page(lease: lease, generation: TrainingReadCommit.generation(in: container))
300:         XCTAssertEqual(page.sessions.count, 2)
301:         XCTAssertTrue(page.sessions.allSatisfy { range.contains($0.sourceDate) })
302:     }
303: 
304:     func testOversizedPayloadRunsAloneAndQueuedReadsSurviveCancellation() async throws {
305:         let small = add("jumpPractice")
306:         small.date = Date(timeIntervalSince1970: 200)
307:         small.sourcePayloadSnapshot = Data([0xff, 0xff, 0xff])
308:         let large = add("jumpPractice")
309:         large.date = Date(timeIntervalSince1970: 100)
310:         large.sourcePayloadSnapshot = Data(repeating: 0xff, count: 5)
311:         try context.saveTrainingChanges()
312:         let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
313:         let first = try await worker.step(lease: lease, limits: .init(payloadBytes: 4))
314:         XCTAssertEqual(first.decoded, 1); XCTAssertEqual(first.payloadBytes, 3)
315:         let second = try await worker.step(lease: lease, limits: .init(payloadBytes: 4))
316:         XCTAssertEqual(second.decoded, 1); XCTAssertEqual(second.payloadBytes, 5)
317:         let generation = TrainingReadCommit.generation(in: container)
318:         let requests = (0..<8).map { _ in Task {
319:             try await worker.page(lease: lease, generation: generation)
320:         } }
321:         requests[0].cancel()
322:         for request in requests.dropFirst() {
323:             let page = try await request.value
324:             XCTAssertEqual(page.sessions.count, 2)
325:             XCTAssertTrue(page.sessions.allSatisfy { $0.state == .unreadable })
326:         }
327:         do { _ = try await requests[0].value }
328:         catch is CancellationError { }
329:         await worker.releaseCachedModels()
330:         let page = try await worker.page(lease: lease, generation: generation)
331:         XCTAssertEqual(page.sessions.count, 2)
332:     }
393:     func testBulkRestorePublishesEachCommittedBatchAndRepeatedRestoreIsIdempotent() async throws {
394:         let suite = "v76-restore-" + UUID().uuidString
395:         let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
396:         let restore = SyncRestoreService.shared
397:         let previousBackend = restore.backend, previousDefaults = restore.defaults
398:         defer { restore.backend = previousBackend; restore.defaults = previousDefaults; defaults.removePersistentDomain(forName: suite) }
399:         let destinationOwner = "account:v76-restore"
400:         var dtos: [TrainingSessionDTO] = []
401:         for index in 0..<100 {
402:             let row = TrainingSession(ownerKey: destinationOwner)
403:             // DTO generation needs no second store. Mixing factory/migration and
404:             // direct schemas in one iOS 17 process changes entity registration.
405:             row.totalDurationMinutes = index
406:             dtos.append(TrainingSessionDTO(from: row))
407:         }
408:         let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
409:         let decoder = JSONDecoder(); decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
410:         let records = try decoder.decode([SyncedRecord<TrainingSessionDTO>].self, from: encoder.encode(dtos))
411:         restore.configure(context: context); restore.defaults = defaults
412:         restore.backend = V36W3RestoreSyncTests.MockRestoreBackend(sessions: records)
413:         let before = TrainingReadCommit.generation(in: container)
414:         let result = await restore.restore(userId: "v76-restore", mode: .full)
415:         XCTAssertEqual(result.insertedSessions, 100); XCTAssertFalse(result.hasFailures)
416:         let committed = restore.metrics.commits
417:         XCTAssertGreaterThan(committed, 1)
418:         let after = TrainingReadCommit.generation(in: container)
419:         XCTAssertEqual(after, before + UInt64(committed))
420:         let durable = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
421:         XCTAssertEqual(Set(durable.map(\.id.uuidString)), Set(dtos.map(\.clientId)))
422:         let expected = Dictionary(uniqueKeysWithValues: dtos.map { ($0.clientId, $0.totalDurationMinutes) })
423:         for row in durable { XCTAssertEqual(row.totalDurationMinutes, expected[row.id.uuidString]) }
424:         let worker = await TrainingReadStore.make(container: container)
425:         let page = try await worker.page(lease: .init(ownerKey: destinationOwner),
426:             generation: TrainingReadCommit.generation(in: container), limit: 128)
427:         XCTAssertEqual(page.sessions.count, 100)
428:         XCTAssertEqual(page.sessions.reduce(0) { $0 + $1.durationMinutes }, (0..<100).reduce(0,+))
429:         let repeated = await restore.restore(userId: "v76-restore", mode: .full)
430:         XCTAssertEqual(repeated.insertedSessions, 0)
431:         XCTAssertEqual(TrainingReadCommit.generation(in: container), after)
432:         XCTAssertEqual(restore.metrics.commits, 0)
433:     }
434: 
```

### CuePhysTests/PracticeReplayMigrationTests.swift

SHA-256: `fc354d5cddcf182d3d5f87482191954359b663d107fd769b8a65e557b3d694e2`

```text
1: import XCTest
2: import SwiftData
3: @testable import CuePhys
4: 
5: extension PracticeReplayRetentionTests {
6:     func testReplayDecompressionPreservesBytesAndRejectsFullDestination() throws {
7:         let limit = 4_096
8:         for count in [1, 1_024, limit - 1, limit, limit + 1, limit * 32] {
9:             let raw = Data((0..<count).map { UInt8($0 % 251) })
10:             let compressed = try (raw as NSData).compressed(using: .lzfse) as Data
11:             let decoded = try PracticeReplayMigration.decompressReplay(compressed, limit: limit)
12:             if count < limit { XCTAssertEqual(decoded, raw) }
13:             else { XCTAssertNil(decoded, "Oversized source must be retained, never partially migrated") }
14:         }
15:         for invalid in [Data(), Data("not an lzfse stream".utf8)] {
16:             XCTAssertThrowsError(try PracticeReplayMigration.decompressReplay(invalid, limit: limit)) { error in
17:                 guard case PracticeReplayMigration.Failure.invalidCompressedPayload = error else {
18:                     return XCTFail("Unexpected decompression failure: \(error)")
19:                 }
20:             }
21:         }
22:     }
23: 
24:     func testTokenEditorPreservesUnknownFieldsAndExactNumericBytes() throws {
25:         let original = #"{ "score":0.123456789012345678901, "huge":9007199254740993, "latestShot":{"physical":{"frames":{"cue":[1,2]},"future":{"frames":[3],"text":"quote\" brace} slash/"},"sounds":[]}}, "latestShot/physical":{"frames":[99]} }"#
26:         let expected = original.replacingOccurrences(of: #""frames":{"cue":[1,2]}"#, with: #""frames":{}"#)
27:             .replacingOccurrences(of: #""sounds":[]}"#, with: #""sounds":[],"replayDiscarded":true}"#)
28:         let targets = [["latestShot", "physical"]: ["frames": "{}", "replayDiscarded": "true"]]
29:         var editor = ReplayJSONEditor(data: Data(original.utf8), targets: targets)
30:         let data = try XCTUnwrap(editor.replacingPlayback())
31:         XCTAssertEqual(data, Data(expected.utf8))
32:         XCTAssertNoThrow(try JSONSerialization.jsonObject(with: data))
33:         var again = ReplayJSONEditor(data: data, targets: targets)
34:         XCTAssertNil(try again.replacingPlayback())
35:         var duplicate = ReplayJSONEditor(data: Data(#"{"latestShot":{"physical":{"frames":{},"frames":{}}}}"#.utf8), targets: targets)
36:         XCTAssertThrowsError(try duplicate.replacingPlayback())
37:     }
38: 
39:     func legacyRow(_ fixture: Fixture, owner: String, status: String = "ended") throws -> TrainingSession {
40:         var tree = try XCTUnwrap(JSONSerialization.jsonObject(with: variant(fixture, status: status)) as? [String: Any])
41:         tree["ownerKey"] = owner
42:         tree["futureExtension"] = ["id": "keep-me", "opaque": [1,2,3]]
43:         let raw = try JSONSerialization.data(withJSONObject: tree, options: [.sortedKeys])
44:         let row = TrainingSession(kind: fixture.kind, ownerKey: owner)
45:         row.id = try XCTUnwrap(UUID(uuidString: tree["id"] as? String ?? ""))
46:         row.date = Date(timeIntervalSinceReferenceDate: (tree["startedAt"] as? NSNumber)?.doubleValue ?? 0)
47:         row.totalDurationMinutes = 12; row.note = "冻结历史"
48:         row.sourceKind = fixture.kind; row.sourceId = fixture.kind; row.sourcePayloadVersion = 1
49:         row.sourcePayloadSnapshot = fixture.kind == "simulatedAccuracy" ? raw : fixture.payload.prefix(4) + (try (raw as NSData).compressed(using: .lzfse) as Data)
50:         return row
51:     }
52: 
53:     func testLegacyAllKindsPreserveUnknownFieldsAndSummariesAndAreIdempotent() throws {
54:         for fixture in try fixtures() {
55:             let row = try legacyRow(fixture, owner: "guest:replay-migration")
56:             let source = TrainingSummarySource(session: row, revision: UUID())
57:             let change = try PracticeReplayMigration.prepare(source)
58:             if fixture.kind == "simulatedAccuracy" { XCTAssertNil(change); continue }
59:             let changed = try XCTUnwrap(change, fixture.kind)
60:             XCTAssertGreaterThan(changed.bytesRemoved, 0)
61:             let before = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: fixture.kind, payload: try XCTUnwrap(source.payload)))) as? [String: Any])
62:             let after = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: fixture.kind, payload: changed.payload))) as? [String: Any])
63:             XCTAssertEqual(withoutReplay(before, kind: fixture.kind), withoutReplay(after, kind: fixture.kind), fixture.kind)
64:             XCTAssertEqual(TrainingSummaryBuilder.build(source), TrainingSummaryBuilder.build(source.replacingPayload(changed.payload)), fixture.kind)
65:             XCTAssertNil(try PracticeReplayMigration.prepare(source.replacingPayload(changed.payload)), fixture.kind)
66:             let active = try legacyRow(fixture, owner: row.ownerKey, status: "active")
67:             XCTAssertNil(try PracticeReplayMigration.prepare(.init(session: active, revision: UUID())), "current playback kept: " + fixture.kind)
68:         }
69:     }
70: 
```


## D05-E07 补充消费者（HIST-01 同因去重）

### CuePhys/Features/History/Views/TrainingDetailView.swift

SHA-256: `684497f4766301193bc93e0fdd478088d40c8da09fb54c602b914e4679ebc1f7`

```text
230:     // MARK: - Frozen training source
231: 
232:     @ViewBuilder
233:     private func sourceBreadcrumb(_ session: TrainingSession) -> some View {
234:         let exists = sourceStillExists(session)
235:         if let model = TrainingSourceBreadcrumbModel.make(
236:             sourceKind: session.sourceKind,
237:             title: session.sourceTitleSnapshot,
238:             subtitle: session.sourceSubtitleSnapshot,
239:             sourceExists: exists
240:         ) {
241:             Button {
242:                 navigateToSource(session)
243:             } label: {
244:                 HStack(spacing: Spacing.sm) {
245:                     Image(systemName: sourceIcon(session.sourceKind))
246:                         .foregroundStyle(.btPrimary)
247:                     Text(model.text)
248:                         .font(.btSubheadline)
249:                         .foregroundStyle(.btTextSecondary)
250:                         .lineLimit(2)
251:                         .multilineTextAlignment(.leading)
252:                     Spacer(minLength: Spacing.sm)
253:                     if model.isNavigable {
254:                         Image(systemName: "chevron.right")
255:                             .font(.btCaption.weight(.semibold))
256:                             .foregroundStyle(.btTextTertiary)
257:                     }
258:                 }
259:                 .padding(Spacing.md)
260:                 .frame(maxWidth: .infinity, alignment: .leading)
261:                 .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
262:             }
263:             .buttonStyle(.plain)
264:             .disabled(!model.isNavigable)
265:             .accessibilityIdentifier("trainingDetail.sourceBreadcrumb")
266:             .accessibilityLabel(model.isNavigable ? "\(model.text)，可查看来源" : "\(model.text)，来源已删除")
267:         }
268:     }
269: 
270:     private func sourceIcon(_ kind: String?) -> String {
271:         switch kind {
272:         case TodayScheduleSourceKind.officialLesson: return "book.closed"
273:         case TodayScheduleSourceKind.template: return "list.bullet.clipboard"
274:         case TodayScheduleSourceKind.libraryDrill: return "circle.grid.cross"
275:         default: return "link"
276:         }
277:     }
278: 
279:     private func sourceStillExists(_ session: TrainingSession) -> Bool {
280:         switch session.sourceKind {
281:         case TodayScheduleSourceKind.officialLesson:
282:             guard let planID = session.sourceParentId,
283:                   let lessonID = session.lessonId ?? session.sourceId,
284:                   let plan = PlanContentService.decodePlanFromBundle(id: planID) else { return false }
285:             return plan.lessons.contains { $0.id == lessonID }
286:         case TodayScheduleSourceKind.template:
287:             guard let rawID = session.sourceId, let id = UUID(uuidString: rawID) else { return false }
288:             let descriptor = FetchDescriptor<CustomPlan>(predicate: #Predicate {
289:                 $0.ownerKey == ownerKey && $0.id == id
290:             })
291:             return ((try? modelContext.fetchCount(descriptor)) ?? 0) > 0
292:         case TodayScheduleSourceKind.libraryDrill:
293:             guard let id = session.sourceId else { return false }
294:             return DrillContentService.decodeDrillFromBundle(id: id) != nil
295:         default:
296:             return false
297:         }
298:     }
299: 
300:     private func navigateToSource(_ session: TrainingSession) {
301:         guard sourceStillExists(session) else { return }
302:         // History presents this detail in a sheet. Changing the underlying tab
303:         // does not dismiss it; release the detail before exposing the source.
304:         dismiss()
305:         switch session.sourceKind {
306:         case TodayScheduleSourceKind.officialLesson:
307:             guard let planID = session.sourceParentId else { return }
308:             router.selectedTab = .training
309:             router.trainingPath = NavigationPath()
310:             router.trainingPath.append(TrainingRoute.planDetail(planId: planID))
311:         case TodayScheduleSourceKind.template:
312:             guard let rawID = session.sourceId, let id = UUID(uuidString: rawID) else { return }
313:             router.selectedTab = .training
314:             router.trainingPath = NavigationPath()
315:             router.trainingPath.append(TrainingRoute.customPlanEdit(planId: id))
316:         case TodayScheduleSourceKind.libraryDrill:
317:             guard let id = session.sourceId else { return }
318:             router.selectedTab = .drillLibrary
319:             router.drillLibraryPath = NavigationPath()
320:             router.drillLibraryPath.append(id)
321:         default:
322:             return
323:         }
324:     }
325: 
326:     // MARK: - Drill Card
327: 
328:     private func drillCard(_ entry: DrillEntry) -> some View {
329:         VStack(alignment: .leading, spacing: Spacing.md) {
330:             HStack(spacing: Spacing.md) {
```

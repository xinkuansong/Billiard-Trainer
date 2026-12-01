import Foundation
import SwiftData

// MARK: - DTOs

struct TrainingSessionDTO: Codable, Sendable {
    let clientId: String
    let date: Date
    let ballType: String
    let totalDurationMinutes: Int
    let note: String
    let planId: String?
    let scheduleItemId: String?
    let sourceKind: String?
    let sourceId: String?
    let sourceParentId: String?
    let sourceTitleSnapshot: String?
    let sourceSubtitleSnapshot: String?
    let sourcePayloadVersion: Int?
    let sourcePayloadSnapshot: Data?
    let progressRole: String?
    let progressEffect: String?
    let lessonId: String?
    /// 会话分类（契约 §5.3）。`tool` 会话上传即靠此字段被后端区分（D-v29-4）。
    let kind: String
    let drillEntries: [DrillEntryDTO]

    struct DrillEntryDTO: Codable, Sendable {
        let drillId: String
        let drillNameZh: String
        /// 训练内顺序（契约 §4.1）。旧库/旧后端回包统一为 0。
        let orderIndex: Int
        /// 该 drill 的训练心得（契约 §8.7）。
        let note: String
        /// 达标说明快照，人类可读（契约 §6.5：写入即冻结）。
        let criteriaText: String
        let sets: [DrillSetDTO]

        init(drillId: String, drillNameZh: String,
             orderIndex: Int = 0, note: String = "", criteriaText: String = "",
             sets: [DrillSetDTO]) {
            self.drillId = drillId
            self.drillNameZh = drillNameZh
            self.orderIndex = orderIndex
            self.note = note
            self.criteriaText = criteriaText
            self.sets = sets
        }

        /// 见 `TrainingSessionDTO.init(from:)` 的前向兼容说明：新增字段一律
        /// `decodeIfPresent` + 默认值，旧后端回包缺字段不得让整条解码抛错。
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            drillId = try c.decode(String.self, forKey: .drillId)
            drillNameZh = try c.decodeIfPresent(String.self, forKey: .drillNameZh) ?? ""
            orderIndex = try c.decodeIfPresent(Int.self, forKey: .orderIndex) ?? 0
            note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
            criteriaText = try c.decodeIfPresent(String.self, forKey: .criteriaText) ?? ""
            sets = try c.decodeIfPresent([DrillSetDTO].self, forKey: .sets) ?? []
        }
    }

    struct DrillSetDTO: Codable, Sendable {
        let setNumber: Int
        let targetBalls: Int
        let madeBalls: Int
        /// 球形归属（契约 §4.1）。单球形 drill 与旧库为 nil。
        let formationToken: String?
        /// 球形显示名快照（契约 §6.5：写入即冻结）。
        let formationName: String?
        /// made/target 的单位语义（契约 §5.2）："球" | "局" | "次"。
        /// 丢失会让恢复数据语义错误（「局/次」被当「球」），故默认取本地模型同款 "球"。
        let unitLabel: String
        /// 达标线快照（契约 §5.5）。0/0 表示「未设定」。
        let passMade: Int
        let passTotal: Int
        /// 每组用时（契约 §8.7）。未采集为 nil。
        let durationSeconds: Int?

        init(setNumber: Int, targetBalls: Int, madeBalls: Int,
             formationToken: String? = nil, formationName: String? = nil,
             unitLabel: String = "球", passMade: Int = 0, passTotal: Int = 0,
             durationSeconds: Int? = nil) {
            self.setNumber = setNumber
            self.targetBalls = targetBalls
            self.madeBalls = madeBalls
            self.formationToken = formationToken
            self.formationName = formationName
            self.unitLabel = unitLabel
            self.passMade = passMade
            self.passTotal = passTotal
            self.durationSeconds = durationSeconds
        }

        /// 同 `DrillEntryDTO`：新增字段容忍旧后端回包缺字段。
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            setNumber = try c.decodeIfPresent(Int.self, forKey: .setNumber) ?? 0
            targetBalls = try c.decodeIfPresent(Int.self, forKey: .targetBalls) ?? 0
            madeBalls = try c.decodeIfPresent(Int.self, forKey: .madeBalls) ?? 0
            formationToken = try c.decodeIfPresent(String.self, forKey: .formationToken)
            formationName = try c.decodeIfPresent(String.self, forKey: .formationName)
            unitLabel = try c.decodeIfPresent(String.self, forKey: .unitLabel) ?? "球"
            passMade = try c.decodeIfPresent(Int.self, forKey: .passMade) ?? 0
            passTotal = try c.decodeIfPresent(Int.self, forKey: .passTotal) ?? 0
            durationSeconds = try c.decodeIfPresent(Int.self, forKey: .durationSeconds)
        }
    }

    init(from session: TrainingSession) {
        self.clientId = session.id.uuidString
        self.date = session.date
        self.ballType = session.ballType
        self.totalDurationMinutes = session.totalDurationMinutes
        self.note = session.note
        self.planId = session.planId
        self.scheduleItemId = session.scheduleItemId?.uuidString
        self.sourceKind = session.sourceKind
        self.sourceId = session.sourceId
        self.sourceParentId = session.sourceParentId
        self.sourceTitleSnapshot = session.sourceTitleSnapshot
        self.sourceSubtitleSnapshot = session.sourceSubtitleSnapshot
        self.sourcePayloadVersion = session.sourcePayloadVersion
        self.sourcePayloadSnapshot = session.sourcePayloadSnapshot
        self.progressRole = session.frozenProgressRole
        self.progressEffect = session.appliedProgressEffect
        self.lessonId = session.lessonId
        self.kind = session.kind
        self.drillEntries = session.drillEntries.map { entry in
            DrillEntryDTO(
                drillId: entry.drillId,
                drillNameZh: entry.drillNameZh,
                orderIndex: entry.orderIndex,
                note: entry.note,
                criteriaText: entry.criteriaText,
                sets: entry.sets.map { s in
                    DrillSetDTO(
                        setNumber: s.setNumber,
                        targetBalls: s.targetBalls,
                        madeBalls: s.madeBalls,
                        formationToken: s.formationToken,
                        formationName: s.formationName,
                        unitLabel: s.unitLabel,
                        passMade: s.passMade,
                        passTotal: s.passTotal,
                        durationSeconds: s.durationSeconds
                    )
                }
            )
        }
    }

    /// 同一 DTO 既用于请求体也用于解析响应，而后端 Mongoose schema 默认 `strict: true`
    /// ——旧版后端不认识的字段会被丢弃，回包里就没有它。若把新增字段声明成必填，
    /// 解码就会抛错 → `syncSession` 视为上传失败 → 队列项永不出队、无限重试。
    /// 故新增字段一律 `decodeIfPresent` + 默认值，保持对旧后端的向前兼容。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clientId = try c.decode(String.self, forKey: .clientId)
        date = try c.decode(Date.self, forKey: .date)
        ballType = try c.decodeIfPresent(String.self, forKey: .ballType) ?? "chinese8"
        totalDurationMinutes = try c.decodeIfPresent(Int.self, forKey: .totalDurationMinutes) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        planId = try c.decodeIfPresent(String.self, forKey: .planId)
        scheduleItemId = try c.decodeIfPresent(String.self, forKey: .scheduleItemId)
        sourceKind = try c.decodeIfPresent(String.self, forKey: .sourceKind)
        sourceId = try c.decodeIfPresent(String.self, forKey: .sourceId)
        sourceParentId = try c.decodeIfPresent(String.self, forKey: .sourceParentId)
        sourceTitleSnapshot = try c.decodeIfPresent(String.self, forKey: .sourceTitleSnapshot)
        sourceSubtitleSnapshot = try c.decodeIfPresent(String.self, forKey: .sourceSubtitleSnapshot)
        sourcePayloadVersion = try c.decodeIfPresent(Int.self, forKey: .sourcePayloadVersion)
        sourcePayloadSnapshot = try c.decodeIfPresent(Data.self, forKey: .sourcePayloadSnapshot)
        progressRole = try c.decodeIfPresent(String.self, forKey: .progressRole)
        progressEffect = try c.decodeIfPresent(String.self, forKey: .progressEffect)
        lessonId = try c.decodeIfPresent(String.self, forKey: .lessonId)
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? TrainingSessionKind.drill
        drillEntries = try c.decodeIfPresent([DrillEntryDTO].self, forKey: .drillEntries) ?? []
    }
}

struct AngleTestDTO: Codable, Sendable {
    let clientId: String
    let date: Date
    let actualAngle: Double
    let userAngle: Double
    let pocketType: String
    /// 题型（v29.1 登记项 / 契约 §8.13）：缺了它服务端无法区分角度类与瞄准点类成绩。
    let quizType: String
    /// 瞄准点训练的有符号毫米误差（契约 §8.13）。角度类恒为 0。
    let errorMM: Double
    /// 归属的 `kind="cognitive"` 会话（契约 §5.3）。历史数据回填前为 nil。
    let sessionId: String?
    let trainingMetadataJSON: String?

    init(from result: AngleTestResult) {
        self.clientId = result.id.uuidString
        self.date = result.date
        self.actualAngle = result.actualAngle
        self.userAngle = result.userAngle
        self.pocketType = result.pocketType
        self.quizType = result.quizType
        self.errorMM = result.errorMM
        self.sessionId = result.sessionId?.uuidString
        self.trainingMetadataJSON = result.trainingMetadataJSON
    }

    /// 与 `TrainingSessionDTO` 同理：新增字段容忍旧后端回包缺字段，避免解码失败被
    /// 误判成上传失败而无限重试。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clientId = try c.decode(String.self, forKey: .clientId)
        date = try c.decode(Date.self, forKey: .date)
        actualAngle = try c.decode(Double.self, forKey: .actualAngle)
        userAngle = try c.decode(Double.self, forKey: .userAngle)
        pocketType = try c.decode(String.self, forKey: .pocketType)
        quizType = try c.decodeIfPresent(String.self, forKey: .quizType) ?? "table2D"
        errorMM = try c.decodeIfPresent(Double.self, forKey: .errorMM) ?? 0
        sessionId = try c.decodeIfPresent(String.self, forKey: .sessionId)
        trainingMetadataJSON = try c.decodeIfPresent(String.self, forKey: .trainingMetadataJSON)
    }
}

struct UserDTO: Codable {
    var linkedProviders: [String]? = nil
    let id: String
    let displayName: String?
    let email: String?
    let provider: String
    let avatarRevision: Int?
    let preferredSport: String?
    let skillLevel: String?
    let yearsPlaying: String?
    let weeklyGoalDays: Int?
    var gender: String? = nil
    var birthDate: String? = nil
}

struct UserProfileUpdate: Encodable {
    let displayName: String?
    let preferredSport: String?
    let skillLevel: String?
    let yearsPlaying: String?
    let weeklyGoalDays: Int?
    let gender: ProfileGender?
    let birthDate: String?
    let updatesBirthDate: Bool

    init(
        displayName: String? = nil,
        preferredSport: String? = nil,
        skillLevel: String? = nil,
        yearsPlaying: String? = nil,
        weeklyGoalDays: Int? = nil,
        gender: ProfileGender? = nil,
        birthDate: String? = nil,
        updatesBirthDate: Bool = false
    ) {
        self.displayName = displayName
        self.preferredSport = preferredSport
        self.skillLevel = skillLevel
        self.yearsPlaying = yearsPlaying
        self.weeklyGoalDays = weeklyGoalDays
        self.gender = gender
        self.birthDate = birthDate
        self.updatesBirthDate = updatesBirthDate
    }

    private enum CodingKeys: String, CodingKey {
        case displayName, preferredSport, skillLevel, yearsPlaying, weeklyGoalDays, gender, birthDate
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if let gender {
            if gender == .unspecified { try container.encodeNil(forKey: .gender) }
            else { try container.encode(gender.rawValue, forKey: .gender) }
        }
        if updatesBirthDate {
            if let birthDate { try container.encode(birthDate, forKey: .birthDate) }
            else { try container.encodeNil(forKey: .birthDate) }
        }
        try container.encodeIfPresent(displayName, forKey: .displayName)
        try container.encodeIfPresent(preferredSport, forKey: .preferredSport)
        try container.encodeIfPresent(skillLevel, forKey: .skillLevel)
        try container.encodeIfPresent(yearsPlaying, forKey: .yearsPlaying)
        try container.encodeIfPresent(weeklyGoalDays, forKey: .weeklyGoalDays)
    }
}

struct AuthResponse: Codable {
    let accessToken: String
    let refreshToken: String
    let user: UserDTO
}

struct BatchResult: Codable {
    let upserted: Int
    let modified: Int
}

// MARK: - Service

actor BackendSyncService {
    static let shared = BackendSyncService()
    private let api: APIClient

    init(api: APIClient = .shared) {
        self.api = api
    }

    // MARK: - Auth

    func login(_ method: MobileLoginMethod, body: MobileAuthRequest) async throws -> AuthResponse {
        try await api.request(Endpoint(.post, "/auth/login-\(method.rawValue)", body: body))
    }

    func bind(_ method: MobileLoginMethod, body: MobileAuthRequest, accountID: String) async throws -> UserDTO {
        struct Response: Decodable { let user: UserDTO }
        let response: Response = try await api.request(Endpoint(.post, "/auth/bind-\(method.rawValue)",
                                                               body: body, expectedAccountID: accountID))
        return response.user
    }

    func logout() async {
        let _: EmptyResponse? = try? await api.request(Endpoint(.delete, "/auth/logout"))
    }

    // MARK: - Training Sessions

    /// 取 DTO 而非 `TrainingSession`：`@Model` 对象绑定在 MainActor 的 ModelContext 上，
    /// 由调用方在自己的 actor 上快照成 DTO 再跨界，避免在本 actor 内读取模型对象。
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
        let _: TrainingSessionDTO = try await api.request(
            Endpoint(.post, "/training-sessions", body: dto, expectedAccountID: accountID)
        )
    }

    /// 按客户端 UUID 硬删服务端副本（v36 D-v36-2）。客户端不持有 Mongo `_id`，
    /// 故走 `by-client` 端点；该端点对「本就不存在」也返回 2xx（删除语义幂等）。
    func deleteSession(clientId: String, accountID: String) async throws {
        let _: EmptyResponse = try await api.request(
            Endpoint(.delete, "/training-sessions/by-client/\(clientId)", expectedAccountID: accountID)
        )
    }

    /// 下行恢复的拉取入口（v36 W3）。返回信封而非裸 DTO：增量锚点必须用服务端
    /// `updatedAt`（后端过滤条件就是 `updatedAt > after`），而 `updatedAt` 是传输层
    /// 元数据、不进业务 DTO（W1 已定稿其字段集）。
    ///
    /// `after` 用 `ISO8601DateFormatter` 输出（无小数秒），相当于把锚点向下取整到秒：
    /// 边界记录可能被重复返回，而合并按 clientId 幂等，重复不产生重复实体；
    /// 反方向（向上取整）才会漏数据，故这里的取整方向是安全的那一侧。
    func fetchSessionsAfter(_ date: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
        try await fetchAllPages(path: "/training-sessions", after: date, accountID: accountID)
    }

    func fetchSessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
        try await fetchPage(path: "/training-sessions", after: after, cursor: cursor, accountID: accountID)
    }
    func fetchAnglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
        try await fetchPage(path: "/angle-tests", after: after, cursor: cursor, accountID: accountID)
    }
    private func fetchPage<Payload: Decodable & Sendable>(path: String, after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<Payload> {
        try Task.checkCancellation()
        var query = [URLQueryItem(name: "page", value: "1")]
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        else { query += Self.afterQuery(after) }
        return try await api.request(Endpoint(.get, path, query: query, expectedAccountID: accountID))
    }

    /// Return only a complete traversal. A failed later page must not advance
    /// SyncRestoreService's watermark or report a partial restore as complete.
    private func fetchAllPages<Payload: Decodable & Sendable>(path: String, after: Date?, accountID: String) async throws -> [SyncedRecord<Payload>] {
        var records: [SyncedRecord<Payload>] = []
        var cursor: String?
        var seen = Set<String>()
        repeat {
            try Task.checkCancellation()
            let page: SyncRestorePage<Payload> = try await fetchPage(path: path, after: after, cursor: cursor, accountID: accountID)
            records.append(contentsOf: page.items)
            cursor = page.nextCursor
            if let cursor, cursor.isEmpty || !seen.insert(cursor).inserted {
                throw URLError(.badServerResponse)
            }
        } while cursor != nil
        return records
    }

    private static func afterQuery(_ date: Date?) -> [URLQueryItem] {
        guard let date else { return [] }
        return [URLQueryItem(name: "after", value: ISO8601DateFormatter().string(from: date))]
    }

    func migrateLocalSessions(_ sessions: [TrainingSession], accountID: String) async throws -> BatchResult {
        guard sessions.allSatisfy({ $0.ownerKey == OwnerKey.account(accountID) }) else { throw CancellationError() }
        let dtos = sessions.map { TrainingSessionDTO(from: $0) }
        return try await api.request(Endpoint(.post, "/training-sessions/batch", body: dtos, expectedAccountID: accountID))
    }

    // MARK: - Angle Tests

    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws {
        let _: AngleTestDTO = try await api.request(
            Endpoint(.post, "/angle-tests", body: dto, expectedAccountID: accountID)
        )
    }

    /// 与 `fetchSessionsAfter` 同形状：后端 `GET /angle-tests?after=` 路由已备好。
    func fetchAngleTestsAfter(_ date: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] {
        try await fetchAllPages(path: "/angle-tests", after: date, accountID: accountID)
    }

    // MARK: - User

    func fetchProfile() async throws -> UserDTO {
        try await api.request(Endpoint(.get, "/user/profile"))
    }

    func updateProfile(_ update: UserProfileUpdate) async throws -> UserDTO {
        try await api.request(Endpoint(.put, "/user/profile", body: update))
    }

    func uploadAvatar(_ jpegData: Data) async throws -> UserDTO {
        let data = try await api.requestData(
            Endpoint(.put, "/user/avatar"),
            rawBody: jpegData,
            contentType: "image/jpeg"
        )
        return try JSONDecoder().decode(UserDTO.self, from: data)
    }

    func fetchAvatar(revision: Int) async throws -> Data {
        try await api.requestData(
            Endpoint(.get, "/user/avatar", query: [URLQueryItem(name: "v", value: String(revision))])
        )
    }

    func deleteAvatar() async throws -> UserDTO {
        try await api.request(Endpoint(.delete, "/user/avatar"))
    }

    struct DeletionResult: Decodable {
        let appleRevocation: String?
    }

    func deleteAccount(userID: String) async throws -> DeletionResult {
        try await api.request(Endpoint(.delete, "/user/account", expectedAccountID: userID))
    }
}

extension BackendSyncService: InitialProfileImportBackend {
    func importInitialProfile(_ proposal: InitialProfileImport) async throws -> UserDTO {
        try await api.request(Endpoint(.post, "/user/profile/import-initial", body: proposal, expectedAccountID: proposal.accountID))
    }
}

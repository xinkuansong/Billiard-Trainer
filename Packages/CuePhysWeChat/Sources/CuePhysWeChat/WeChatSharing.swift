import UIKit

public enum WeChatShareDestination: Int32, Sendable {
    case friend = 0
    case timeline = 1
}

public enum WeChatShareError: LocalizedError, Equatable {
    case notInstalled, unavailable, busy, invalidImage, imageTooLarge, unconfirmed

    public var errorDescription: String? {
        switch self {
        case .notInstalled: return "未安装微信，可先保存图片到相册"
        case .unavailable: return "暂时无法打开微信，请稍后重试或保存图片"
        case .busy: return "微信操作正在进行，请返回后重试"
        case .invalidImage: return "无法生成分享图，请稍后重试"
        case .imageTooLarge: return "分享图片过大，请先保存到相册"
        case .unconfirmed: return "未能确认微信操作结果，请在微信中查看，也可以重新尝试"
        }
    }
}

/// The SDK limits imageData to 25 MB and direct thumbData to 64 KB.
/// Keep the complete image at its original resolution; never crop a long card.
public struct WeChatShareImage: Sendable {
    public let data: Data
    public let thumbnail: Data
    static let maximumBytes = 25 * 1024 * 1024
    static let maximumThumbnailBytes = 64 * 1024

    @MainActor
    public init(image: UIImage) throws {
        guard image.size.width.isFinite, image.size.height.isFinite,
              image.size.width > 0, image.size.height > 0, image.cgImage != nil else {
            throw WeChatShareError.invalidImage
        }
        // Prefer lossless data for text and QR codes, retaining the card's alpha.
        // JPEG conversion otherwise turns transparent rounded corners black.
        let lossless = image.pngData()
        guard let encoded = lossless.flatMap({ $0.count <= Self.maximumBytes ? $0 : nil })
                ?? Self.encode(image, limit: Self.maximumBytes) else {
            throw WeChatShareError.imageTooLarge
        }
        let ratio = min(1, 256 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let thumbnail = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let preview = Self.encode(thumbnail, limit: Self.maximumThumbnailBytes) else {
            throw WeChatShareError.imageTooLarge
        }
        self.data = encoded
        self.thumbnail = preview
    }

    private static func encode(_ image: UIImage, limit: Int) -> Data? {
        for quality: CGFloat in [0.94, 0.88, 0.80, 0.72] {
            if let data = image.jpegData(compressionQuality: quality), data.count <= limit {
                return data
            }
        }
        return nil
    }
}

/// Sharing responses have no correlation ID. Only the per-request send closure
/// and the app lifecycle may release this request. A generic SDK response cannot
/// prove delivery (or cancel a newer request). Returning is deliberately neutral.
@MainActor
final class WeChatShareSession {
    private struct Pending {
        let id: UUID
        let continuation: CheckedContinuation<Void, Error>
        var accepted = false
        var leftApp = false
        var returned = false
    }
    private var pending: Pending?
    private var timeout: Task<Void, Never>?
    var isBusy: Bool { pending != nil }

    func send(timeout duration: Duration = .seconds(120),
              using sendRequest: (@escaping (Bool) -> Void) -> Void) async throws {
        guard pending == nil else { throw WeChatShareError.busy }
        let id = UUID()
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            try await withCheckedThrowingContinuation { continuation in
                pending = Pending(id: id, continuation: continuation)
                timeout = Task { [weak self] in
                    do { try await Task.sleep(for: duration) } catch { return }
                    self?.finish(id, result: .failure(WeChatShareError.unconfirmed))
                }
                sendRequest { accepted in
                    Task { @MainActor in
                        guard self.pending?.id == id else { return }
                        guard accepted else {
                            self.finish(id, result: .failure(WeChatShareError.unavailable))
                            return
                        }
                        self.pending?.accepted = true
                        self.finishIfReturned()
                    }
                }
            }
        } onCancel: {
            Task { @MainActor in self.finish(id, result: .failure(CancellationError())) }
        }
    }

    func enteredBackground() { pending?.leftApp = true }

    func becameActive() {
        guard pending?.leftApp == true else { return }
        pending?.returned = true
        finishIfReturned()
    }

    private func finishIfReturned() {
        guard let active = pending, active.accepted, active.returned else { return }
        finish(active.id, result: .success(()))
    }

    private func finish(_ id: UUID, result: Result<Void, Error>) {
        guard let active = pending, active.id == id else { return }
        pending = nil
        timeout?.cancel()
        timeout = nil
        active.continuation.resume(with: result)
    }
}

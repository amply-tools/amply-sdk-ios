import AdServices
import AmplySDK
import Foundation

/// Tells Amply which Apple Ads campaign, ad group, keyword and ad brought the install, so a campaign
/// can open the app on what the ad promised.
///
/// ```swift
/// let amply = Amply(config: config)
/// AmplyAppleAds.start(amply: amply)
/// ```
///
/// The device asks Apple itself. There is no permission prompt, nothing waits for the answer, and
/// once Apple has answered it is not asked again on this install. Works on iOS 14.3 and later; does
/// nothing before that. Campaigns read the answer as `@attribution.sources.apple_ads`.
@objc(AmplyAppleAds)
public final class AmplyAppleAds: NSObject {
    private static let once = SingleFlight()

    /// Call it once after creating `Amply`, on every launch. Any thread; returns at once.
    @objc(startWithAmply:)
    public static func start(amply: Amply) {
        guard #available(iOS 14.3, *) else { return }
        once.run {
            await AppleAdsResolver(
                isAnswered: { await isAnswered(amply) },
                token: { try AAAttribution.attributionToken() },
                send: AppleAdsRequest.send,
                sleep: { try? await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) },
                report: { amply.setAttribution(attribution: $0.attribution) }
            ).resolve()
        }
    }

    /// Whether Apple's answer is already kept. An SDK that cannot tell (it is muted) could not keep
    /// a new one either, so that counts as answered.
    private static func isAnswered(_ amply: Amply) async -> Bool {
        guard let dataset = try? await amply.getDataSetSnapshot(type: DataSetType.Attribution.shared) else { return true }
        return (dataset["sources"] as? [String: Any])?[AppleAdsAnswer.source] != nil
    }

    @available(*, unavailable)
    override init() {}
}

/// One run at a time in the process, whoever asks: a React Native reload creates a second `Amply`.
final class SingleFlight: @unchecked Sendable {
    private let lock = NSLock()
    private var isRunning = false

    func run(_ work: @escaping @Sendable () async -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !isRunning else { return }
        isRunning = true
        // Detached: Apple's token call may block, and the caller is usually the main thread.
        Task.detached(priority: .userInitiated) {
            await work()
            self.finish()
        }
    }

    private func finish() {
        lock.lock()
        isRunning = false
        lock.unlock()
    }
}

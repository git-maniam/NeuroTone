import Foundation

/// Pure session math: how many master loops, and the gain envelope over the session (§5.2).
public struct SessionPlan: Sendable, Equatable {
    public let masterSec: Double
    public let loopCount: Int?      // nil = infinite
    public let totalSec: Double?    // nil = infinite
    public let fadeInSec: Double
    public let fadeOutSec: Double

    public let endStyle: SessionEndStyle
    /// Body level before a wake swell, so the swell can rise without exceeding the user's volume.
    static let wakeBodyLevel = 0.7

    public init(duration: LoopDuration, masterSec: Double = MasterRenderer.masterDurationSec,
                fadeInSec: Double, fadeOutSec: Double,
                fixedSeconds: Double? = nil, endStyle: SessionEndStyle = .fadeOut) {
        self.masterSec = masterSec
        self.endStyle = endStyle
        self.fadeInSec = max(0, fadeInSec)
        self.fadeOutSec = max(0, fadeOutSec)
        if let s = fixedSeconds ?? duration.seconds {
            // Round up to a whole loop so playback never cuts off mid-phrase.
            let loops = max(1, Int((s / masterSec).rounded(.up)))
            loopCount = loops
            totalSec = Double(loops) * masterSec
        } else {
            loopCount = nil
            totalSec = nil
        }
    }

    static func smooth(_ x: Double) -> Double { let c = min(max(x, 0), 1); return c * c * (3 - 2 * c) }

    /// Gain 0…1 at `elapsed` seconds. Fade-out occupies the tail of the final loop.
    public func envelope(at elapsed: Double) -> Double {
        var g = fadeInSec > 0 ? Self.smooth(elapsed / fadeInSec) : 1
        if let total = totalSec {
            let tail = total - elapsed
            if endStyle == .wakeSwell {
                // Quiet body → soft swell over the last 30…10 s → short fade. No step anywhere.
                g *= Self.wakeBodyLevel + (1 - Self.wakeBodyLevel) * Self.smooth((30 - tail) / 20)
            }
            if fadeOutSec > 0 { g *= Self.smooth(tail / min(fadeOutSec, masterSec)) }
        }
        return g
    }

    public func isFinished(at elapsed: Double) -> Bool {
        guard let total = totalSec else { return false }
        return elapsed >= total
    }
}

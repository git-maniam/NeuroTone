import Foundation

/// A pre-rendered item that plays on its own (no binaural beat): the Vedic bija sounds and the
/// Mozart K.448 session. Everything here belongs to the "Lack of Conclusive Scientific Proof" category.
public struct StandaloneTrack: Identifiable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let detail: String          // verbatim user-facing copy
    public let evidence: EvidenceBasis
    public let masterSec: Double
    public let defaultSessionSec: Double
    public let note: String?

    public var defaultLabel: String { "\(Int(defaultSessionSec / 60)) min" }
    public var masterFileName: String { "\(id).m4a" }

    public static let mozart: StandaloneTrack = {
        let m = MozartSession()
        return StandaloneTrack(id: MozartRenderer.id, name: m.name, subtitle: "Sonata for Two Pianos in D major",
                               detail: m.framingText, evidence: m.evidence, masterSec: 900,
                               defaultSessionSec: m.defaultSessionSec, note: m.assetNote)
    }()

    public static let vedic: [StandaloneTrack] = VedicSound.all.map {
        StandaloneTrack(id: $0.id, name: $0.name, subtitle: $0.chakra, detail: $0.purpose, evidence: $0.evidence,
                        masterSec: MasterRenderer.masterDurationSec, defaultSessionSec: MasterRenderer.masterDurationSec,
                        note: "Synthesized vowel-formant approximation; a recorded chant can replace it.")
    }

    public static let all: [StandaloneTrack] = [mozart] + vedic
    public static func track(id: String) -> StandaloneTrack? { all.first { $0.id == id } }

    /// Renders this track's master (used by MasterStore and the render tool).
    public func render(to url: URL, progress: ((Double) -> Void)? = nil) throws {
        if id == MozartRenderer.id {
            try MozartRenderer.render(durationSec: masterSec, to: url, progress: progress)
        } else {
            try VedicRenderer.render(id: id, durationSec: masterSec, to: url, progress: progress)
        }
    }
}

import Foundation

public enum BrainwaveBand: String, Codable, Sendable, CaseIterable {
    case delta, theta, alpha, betaLow, betaHigh, gamma

    public var displayName: String {
        switch self {
        case .delta: return "Delta"
        case .theta: return "Theta"
        case .alpha: return "Alpha"
        case .betaLow: return "Beta (low)"
        case .betaHigh: return "Beta (high)"
        case .gamma: return "Gamma (experimental)"
        }
    }
}

public enum LoopDuration: String, Codable, Sendable, CaseIterable, Identifiable {
    case thirtyMinutes, oneHour, ninetyMinutes, twoHours, infinite

    public var id: String { rawValue }

    /// nil = infinite.
    public var seconds: Double? {
        switch self {
        case .thirtyMinutes: return 1800
        case .oneHour: return 3600
        case .ninetyMinutes: return 5400
        case .twoHours: return 7200
        case .infinite: return nil
        }
    }

    public var label: String {
        switch self {
        case .thirtyMinutes: return "30m"
        case .oneHour: return "1h"
        case .ninetyMinutes: return "90m"
        case .twoHours: return "2h"
        case .infinite: return "∞"
        }
    }
}

/// The single generated 10-minute lossless master that gets seamlessly looped (spec §5.1).
public struct AudioMasterAsset: Codable, Sendable, Equatable {
    public let fileName: String
    public let durationSec: Double
    public let sampleRateHz: Int
    public let bitDepth: Int
    public let loopCrossfadeMs: Double
}

public enum SessionEndStyle: String, Codable, Sendable {
    case fadeOut
    /// Quieter during the session, then a soft rising swell and fade (Power Nap "wake" cue).
    case wakeSwell
}

public struct BinauralPreset: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let category: String
    public let band: BrainwaveBand
    public let summary: String
    public let carrierFrequencyHz: Double
    public let beatStartHz: Double
    public let beatTargetHz: Double
    public let progressionDurationSec: Double
    public let defaultSessionLengthSec: Double
    public let defaultLoopDuration: LoopDuration
    public let fadeInSec: Double
    public let fadeOutSec: Double
    public let rationale: String
    /// Fixed-length sessions (e.g. Power Nap). nil = user picks one of the five standard durations.
    public let fixedSessionSec: Double?
    /// How the session ends. nil = fade out.
    public let endStyle: SessionEndStyle?

    public var hasProgression: Bool { beatStartHz != beatTargetHz && progressionDurationSec > 0 }

    public var beatLabel: String {
        func f(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(v) }
        return hasProgression ? "\(f(beatStartHz))→\(f(beatTargetHz)) Hz" : "\(f(beatStartHz)) Hz"
    }

    /// Beat frequency at `t` seconds into the 10-minute master (matches the baked progression).
    public func beatHz(atMasterTime t: Double) -> Double {
        guard hasProgression else { return beatStartHz }
        let f = min(max(t / progressionDurationSec, 0), 1)
        return beatStartHz + (beatTargetHz - beatStartHz) * f
    }

    public var toneSpec: ToneSpec {
        ToneSpec(carrierHz: carrierFrequencyHz, beatStartHz: beatStartHz,
                 beatTargetHz: beatTargetHz, progressionSec: progressionDurationSec)
    }

    public var masterAudioAsset: AudioMasterAsset {
        AudioMasterAsset(fileName: "\(id).m4a", durationSec: MasterRenderer.masterDurationSec,
                         sampleRateHz: Int(MasterRenderer.sampleRate), bitDepth: 24, loopCrossfadeMs: 0)
    }
}

/// Top-level marker for everything under "Lack of Conclusive Scientific Proof" (§3A). Used from M4.
public enum UnprovenCategory: String, Codable, Sendable {
    case lackOfConclusiveProof
    public var headerLabel: String { "Lack of Conclusive Scientific Proof" }
    public var shortLabel: String { "Experimental" }
}

/// Why a §3A item is not established. Every case renders a distinct secondary label (AC 11).
public enum EvidenceBasis: String, Codable, Sendable, CaseIterable {
    case traditionalExperimental       // Solfeggio
    case weaklyReplicatedScience       // Mozart K.448
    case mathBasedExperimentalMeaning  // Planetary / Cosmic Octave
    case traditionalChantExperimental  // Vedic sounds

    public var label: String {
        switch self {
        case .traditionalExperimental: return "Traditional / Experimental"
        case .weaklyReplicatedScience: return "Real Finding, Weakly Replicated / Overstated"
        case .mathBasedExperimentalMeaning: return "Math-Based, Experimental Meaning"
        case .traditionalChantExperimental: return "Traditional Chant / Experimental"
        }
    }
}

public enum PresetLibrary {
    public static func load() -> [BinauralPreset] {
        guard let url = Bundle.module.url(forResource: "Presets", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let presets = try? JSONDecoder().decode([BinauralPreset].self, from: data)
        else { return [] }
        return presets
    }

    public static let categoryOrder = ["Rest", "Mind", "Energy & Mood"]
}

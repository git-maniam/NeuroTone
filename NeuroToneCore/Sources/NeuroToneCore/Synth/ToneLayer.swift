import AVFoundation
import Foundation

/// A single steady pitch offered as an optional layer under a binaural mode (spec §3A.1.1).
/// Solfeggio, planetary and Vedic items all play through `ToneLayerSource`.
public struct ToneLayer: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let frequencyHz: Double
    public let theme: String
    public let evidence: EvidenceBasis

    public init(id: String, name: String, frequencyHz: Double, theme: String, evidence: EvidenceBasis) {
        self.id = id; self.name = name; self.frequencyHz = frequencyHz; self.theme = theme; self.evidence = evidence
    }

    public var hzLabel: String {
        frequencyHz == frequencyHz.rounded() ? "\(Int(frequencyHz)) Hz" : String(format: "%.2f Hz", frequencyHz)
    }
}

/// Real-time steady-sine generator. A phase accumulator gives the exact requested frequency with no
/// loop seam (so any Hz value is exact, unlike a looped file) and costs a few multiplies per sample.
/// The audio thread only reads two aligned floats set from the main thread (a stale value just
/// applies one render block late) and smooths the gain, so changes never click.
final class ToneLayerSource {
    private let params = UnsafeMutablePointer<Float>.allocate(capacity: 2)   // [0] = Hz, [1] = gain
    private(set) var node: AVAudioSourceNode!

    /// Gain follows its target through a ~40 ms one-pole filter.
    static let smoothingSec = 0.04
    /// Peak amplitude at gain 1.0; equals the binaural master peak (0.5), so a layer mix of
    /// 25 % is a quarter of the binaural level.
    static let referenceAmplitude = 0.5

    init() {
        params[0] = 440
        params[1] = 0
        let p = params
        let sr = MasterRenderer.sampleRate
        let coeff = 1 - exp(-1 / (ToneLayerSource.smoothingSec * sr))
        let ref = ToneLayerSource.referenceAmplitude
        var phase = 0.0
        var gain = 0.0
        node = AVAudioSourceNode(format: AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2)!) {
            _, _, frames, abl in
            let buffers = UnsafeMutableAudioBufferListPointer(abl)
            let step = 2 * Double.pi * Double(p[0]) / sr
            let target = Double(p[1])
            for i in 0..<Int(frames) {
                gain += (target - gain) * coeff
                let v = Float(sin(phase) * gain * ref)
                phase += step
                if phase > 2 * Double.pi { phase -= 2 * Double.pi }
                for b in buffers { b.mData!.assumingMemoryBound(to: Float.self)[i] = v }
            }
            return noErr
        }
    }

    deinit { params.deallocate() }

    var frequencyHz: Double {
        get { Double(params[0]) }
        set { params[0] = Float(newValue) }
    }

    var gain: Double {
        get { Double(params[1]) }
        set { params[1] = Float(newValue) }
    }
}

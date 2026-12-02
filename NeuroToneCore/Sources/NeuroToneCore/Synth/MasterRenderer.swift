import AVFoundation
import Foundation

public struct ToneSpec: Sendable, Equatable {
    public var carrierHz: Double
    public var beatStartHz: Double
    public var beatTargetHz: Double
    public var progressionSec: Double
    public init(carrierHz: Double, beatStartHz: Double, beatTargetHz: Double, progressionSec: Double) {
        self.carrierHz = carrierHz; self.beatStartHz = beatStartHz
        self.beatTargetHz = beatTargetHz; self.progressionSec = progressionSec
    }
}

/// Phase function (in cycles) for one channel: a linear frequency ramp followed by a hold whose
/// frequency is trimmed (< 1 mHz) so the total cycle count is an integer. That makes the final
/// phase land exactly on the starting phase, so the master loops with no discontinuity (§5.1).
public struct ChannelTrack: Sendable {
    let f0: Double, f1: Double, rampSec: Double, holdHz: Double, rampEndPhase: Double
    public let endHz: Double

    init(startHz: Double, endHz: Double, rampSec: Double, totalSec: Double) {
        let ramp = (startHz == endHz) ? 0 : min(max(rampSec, 0), totalSec - 1)
        f0 = startHz; f1 = endHz; self.rampSec = ramp
        rampEndPhase = ramp > 0 ? (startHz + endHz) / 2 * ramp : 0
        let hold = totalSec - ramp
        let cycles = rampEndPhase + endHz * hold
        holdHz = (cycles.rounded() - rampEndPhase) / hold
        self.endHz = holdHz
    }

    func phase(at t: Double) -> Double {
        if t <= rampSec { return f0 * t + (f1 - f0) * t * t / (2 * rampSec) }
        return rampEndPhase + holdHz * (t - rampSec)
    }
}

public enum MasterRenderer {
    public static let sampleRate: Double = 48_000
    public static let masterDurationSec: Double = 600
    public static let amplitude: Double = 0.5
    /// Bump when synthesis changes so cached masters are re-rendered.
    public static let renderVersion = 1

    public static func tracks(for spec: ToneSpec, durationSec: Double = masterDurationSec)
        -> (left: ChannelTrack, right: ChannelTrack) {
        // Left = carrier − beat/2, right = carrier + beat/2 → perceived beat = right − left.
        let l = ChannelTrack(startHz: spec.carrierHz - spec.beatStartHz / 2,
                             endHz: spec.carrierHz - spec.beatTargetHz / 2,
                             rampSec: spec.progressionSec, totalSec: durationSec)
        let r = ChannelTrack(startHz: spec.carrierHz + spec.beatStartHz / 2,
                             endHz: spec.carrierHz + spec.beatTargetHz / 2,
                             rampSec: spec.progressionSec, totalSec: durationSec)
        return (l, r)
    }

    /// Fills `count` frames starting at absolute frame `start`.
    public static func fill(_ tracks: (left: ChannelTrack, right: ChannelTrack), start: Int, count: Int,
                            left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        for i in 0..<count {
            let t = Double(start + i) / sampleRate
            let pl = tracks.left.phase(at: t), pr = tracks.right.phase(at: t)
            left[i] = Float(amplitude * sin(2 * .pi * (pl - pl.rounded(.down))))
            right[i] = Float(amplitude * sin(2 * .pi * (pr - pr.rounded(.down))))
        }
    }

    /// Renders a master to a lossless 24-bit/48 kHz stereo ALAC (.m4a) file.
    public static func render(spec: ToneSpec, durationSec: Double = masterDurationSec, to url: URL,
                              progress: ((Double) -> Void)? = nil) throws {
        let tr = tracks(for: spec, durationSec: durationSec)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatAppleLossless,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitDepthHintKey: 24,
        ]
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = try AVAudioFile(forWriting: url, settings: settings,
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        let total = Int(durationSec * sampleRate)
        let chunk = 48_000 * 5
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(chunk))
        else { throw CocoaError(.fileWriteUnknown) }
        var done = 0
        while done < total {
            let n = min(chunk, total - done)
            buf.frameLength = AVAudioFrameCount(n)
            let ch = buf.floatChannelData!
            fill(tr, start: done, count: n, left: ch[0], right: ch[1])
            try file.write(from: buf)
            done += n
            progress?(Double(done) / Double(total))
        }
    }
}

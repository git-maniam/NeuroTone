import AVFoundation
import Foundation

/// Deep "OM / AUM" ambient drone: a low (68.05 Hz = half the 136.1 Hz "OM" tone) additive voice whose
/// formants glide A → U → M every 12 s, like a slow chant. Identical in both ears, so it adds no
/// interaural difference and never interferes with the binaural beat.
///
/// Seamless looping: f0 × 600 s is an integer (every harmonic completes whole cycles) and the
/// 12 s vowel cycle divides 600 s evenly, so the master wraps with no discontinuity.
public enum DroneRenderer {
    public static let id = "om-drone"
    public static let fundamentalHz = 68.05
    public static let cycleSec = 12.0
    public static let harmonics = 24
    /// Scales the sum so the peak stays ≈ 0.5 (verified in tests).
    static let normalization = 0.30

    private struct Formant { let f: Double, sigma: Double, gain: Double }
    private static let vowelA = [Formant(f: 700, sigma: 120, gain: 1.0), Formant(f: 1100, sigma: 160, gain: 0.6), Formant(f: 2500, sigma: 300, gain: 0.15)]
    private static let vowelU = [Formant(f: 320, sigma: 70, gain: 1.0), Formant(f: 800, sigma: 110, gain: 0.35), Formant(f: 2400, sigma: 300, gain: 0.05)]
    private static let vowelM = [Formant(f: 250, sigma: 60, gain: 0.9), Formant(f: 1000, sigma: 120, gain: 0.12)]

    private static func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    private static func gain(_ vowel: [Formant], at f: Double) -> Double {
        vowel.reduce(0) { $0 + $1.gain * exp(-0.5 * pow((f - $1.f) / $1.sigma, 2)) }
    }

    /// Harmonic amplitudes at time `t` (periodic in `cycleSec`).
    static func amplitudes(at t: Double) -> [Double] {
        let phase = (t.truncatingRemainder(dividingBy: cycleSec) / cycleSec) * 3   // 0..3: A, U, M segments
        let seg = min(Int(phase), 2)
        let w = smooth(phase - Double(seg))
        let from = [vowelA, vowelU, vowelM][seg], to = [vowelU, vowelM, vowelA][seg]
        // The "M" hum is nasal: roll off highs and dip slightly in level.
        let level: (Int) -> Double = { s in s == 2 ? 0.8 : 1.0 }
        let lvl = level(seg) * (1 - w) + level((seg + 1) % 3) * w
        return (1...harmonics).map { h in
            let f = Double(h) * fundamentalHz
            let formant = gain(from, at: f) * (1 - w) + gain(to, at: f) * w
            return normalization * lvl * pow(Double(h), -0.9) * (0.35 + formant)
        }
    }

    /// Mono drone written to both channels. Filled in 512-frame blocks with per-block phase
    /// re-seeding from the analytic phase, so rounding drift can't accumulate.
    public static func fill(start: Int, count: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        let sr = MasterRenderer.sampleRate
        let block = 512
        var acc = [Double](repeating: 0, count: block)
        var pos = 0
        while pos < count {
            let n = min(block, count - pos)
            let t0 = Double(start + pos) / sr, t1 = Double(start + pos + n) / sr
            let a0 = amplitudes(at: t0), a1 = amplitudes(at: t1)
            for i in 0..<n { acc[i] = 0 }
            for h in 1...harmonics {
                let hz = Double(h) * fundamentalHz
                let cyc = hz * t0
                let theta = 2 * Double.pi * (cyc - cyc.rounded(.down))
                let dTheta = 2 * Double.pi * hz / sr
                var c = cos(theta), s = sin(theta)
                let cd = cos(dTheta), sd = sin(dTheta)
                let amp0 = a0[h - 1], dAmp = (a1[h - 1] - a0[h - 1]) / Double(n)
                for i in 0..<n {
                    acc[i] += (amp0 + dAmp * Double(i)) * s
                    let nc = c * cd - s * sd
                    s = s * cd + c * sd
                    c = nc
                }
            }
            for i in 0..<n { let v = Float(acc[i]); left[pos + i] = v; right[pos + i] = v }
            pos += n
        }
    }

    public static func render(durationSec: Double = MasterRenderer.masterDurationSec, to url: URL,
                              progress: ((Double) -> Void)? = nil) throws {
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatAppleLossless,
                                       AVSampleRateKey: MasterRenderer.sampleRate,
                                       AVNumberOfChannelsKey: 2, AVEncoderBitDepthHintKey: 24]
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let total = Int(durationSec * MasterRenderer.sampleRate)
        let chunk = 48_000 * 5
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(chunk))
        else { throw CocoaError(.fileWriteUnknown) }
        var done = 0
        while done < total {
            let n = min(chunk, total - done)
            buf.frameLength = AVAudioFrameCount(n)
            let ch = buf.floatChannelData!
            fill(start: done, count: n, left: ch[0], right: ch[1])
            try file.write(from: buf)
            done += n
            progress?(Double(done) / Double(total))
        }
    }
}

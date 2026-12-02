import AVFoundation
import Foundation

/// Very quiet, seamless sea-wave bed for the chant masters. Two bands of seeded noise (a low
/// "rumble" and a soft "hiss") are shaped by a slow swell, with independent noise per ear for width.
///
/// Seamless looping: the noise tables are exactly `tableSec` long (their ends are cross-faded so the
/// wrap is continuous) and the swell periods (10 s and 15 s) divide `tableSec`, which divides 600 s.
public enum SeaAmbience {
    public static let id = "sea-ambience"
    /// Layer master is rendered louder than the old baked-in bed; the player's layer gain then sets the level.
    static let masterLevel: Float = 5

    static let tableSec = 30.0
    /// Rumble / hiss RMS at full swell. Kept low so the sea stays well behind the voice (≈ -20 dB).
    static let rumbleRMS = 0.012
    static let hissRMS = 0.005

    private struct Tables { let rumbleL, rumbleR, hissL, hissR: [Float] }

    private static let tables: Tables = {
        let n = Int(tableSec * MasterRenderer.sampleRate)
        return Tables(rumbleL: band(seed: 11, length: n, rumble: true), rumbleR: band(seed: 23, length: n, rumble: true),
                      hissL: band(seed: 37, length: n, rumble: false), hissR: band(seed: 51, length: n, rumble: false))
    }()

    /// One noise band, unit RMS, periodic in `length` samples.
    private static func band(seed: UInt64, length n: Int, rumble: Bool) -> [Float] {
        let sr = MasterRenderer.sampleRate
        let x = Int(2.0 * sr)                         // cross-fade length
        var state = seed &* 6364136223846793005 &+ 1442695040888963407
        func white() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(Int64(bitPattern: state) >> 11) / Double(1 << 52)
        }
        func a(_ fc: Double) -> Double { 1 - exp(-2 * .pi * fc / sr) }
        let a1 = rumble ? a(300) : a(900), a2 = rumble ? a(260) : a(5000)
        var l1 = 0.0, l2 = 0.0, l3 = 0.0
        var y = [Double](repeating: 0, count: n + x)
        for i in 0..<(n + x) {
            let w = white()
            l1 += a1 * (w - l1)
            if rumble { l2 += a2 * (l1 - l2); y[i] = l2 }
            else { l2 += a2 * ((w - l1) - l2); l3 += a2 * (l2 - l3); y[i] = l3 }   // high-passed, then smoothed
        }
        // Table end y[n-1] must flow into table[0]; y[n] is the continuation of y[n-1].
        var t = [Double](repeating: 0, count: n)
        for i in 0..<n {
            if i < x {
                let w = Double(i) / Double(x) * .pi / 2
                t[i] = y[i] * sin(w) + y[n + i] * cos(w)
            } else { t[i] = y[i] }
        }
        let rms = (t.reduce(0) { $0 + $1 * $1 } / Double(n)).squareRoot()
        return t.map { Float($0 / max(rms, 1e-9)) }
    }

    /// Swell 0…1: two slow sines (10 s and 15 s) that never line up exactly like real waves.
    private static func swell(_ t: Double) -> Double {
        let raw = 0.6 * sin(2 * .pi * t / 10) + 0.4 * sin(2 * .pi * t / 15 + 1.3)   // -1…1
        let e = 0.5 + 0.5 * raw
        return 0.25 + 0.75 * e * e * (3 - 2 * e)
    }

    /// Adds the sea bed into `left`/`right` (which already hold the voice).
    static func add(start: Int, count: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, level: Float = 1) {
        let tb = tables
        let n = tb.rumbleL.count
        let sr = MasterRenderer.sampleRate
        for i in 0..<count {
            let idx = (start + i) % n
            let e = swell(Double(start + i) / sr)
            let rum = Float(rumbleRMS * e) * level, his = Float(hissRMS * e * e) * level
            left[i] += rum * tb.rumbleL[idx] + his * tb.hissL[idx]
            right[i] += rum * tb.rumbleR[idx] + his * tb.hissR[idx]
        }
    }

    /// The sea on its own (for tests).
    static func fill(start: Int, count: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        for i in 0..<count { left[i] = 0; right[i] = 0 }
        add(start: start, count: count, left: left, right: right)
    }

    /// 10-minute seamless sea master (ALAC 24-bit/48 kHz stereo) used as an optional quiet layer.
    public static func render(durationSec: Double = MasterRenderer.masterDurationSec, to url: URL,
                              progress: ((Double) -> Void)? = nil) throws {
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatAppleLossless,
                                       AVSampleRateKey: MasterRenderer.sampleRate,
                                       AVNumberOfChannelsKey: 2, AVEncoderBitDepthHintKey: 24]
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let total = Int(durationSec * MasterRenderer.sampleRate), chunk = 48_000 * 5
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(chunk))
        else { throw CocoaError(.fileWriteUnknown) }
        var done = 0
        while done < total {
            let n = min(chunk, total - done)
            buf.frameLength = AVAudioFrameCount(n)
            let ch = buf.floatChannelData!
            for i in 0..<n { ch[0][i] = 0; ch[1][i] = 0 }
            add(start: done, count: n, left: ch[0], right: ch[1], level: masterLevel)
            try file.write(from: buf)
            done += n
            progress?(Double(done) / Double(total))
        }
    }
}

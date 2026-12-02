import AVFoundation
import Foundation

/// Placeholder audio for the six Vedic bija sounds (spec §3A.4.2): a synthesized deep-bass chant of
/// one syllable every 12 s (consonant onset, sustained vowel, nasal tail) sung by a small "choir" of
/// three slightly detuned voices, each with its own vibrato and a touch of breath, (the quiet sea bed is a separate
/// optional layer). Synthesized, not a recording: replace with a licensed human chant when one is supplied.
///
/// Seamless looping: every voice frequency (f0 plus the detunes) and vibrato rate is a whole number of
/// cycles per 600 s, the 12 s chant cycle and the sea tables divide 600 s evenly, and the breath noise
/// repeats every chant cycle.
public enum VedicRenderer {
    public static let cycleSec = 12.0
    public static let targetPeak = 0.44

    private struct Formant { let f: Double, sigma: Double, gain: Double }
    private struct Key { let t: Double; let formants: [Formant]; let level: Double; let breath: Double }
    private struct Voice { let f0: Double; let keys: [Key] }

    private static func F(_ f: Double, _ s: Double, _ g: Double) -> Formant { Formant(f: f, sigma: s, gain: g) }

    private static let vowelA = [F(700, 120, 1.0), F(1100, 160, 0.6), F(2500, 300, 0.15)]
    private static let vowelO = [F(480, 80, 1.0), F(850, 110, 0.45), F(2400, 300, 0.05)]
    private static let nasalM = [F(250, 60, 0.9), F(1000, 120, 0.12)]
    private static let nasalN = [F(280, 60, 0.9), F(1700, 150, 0.2), F(2500, 250, 0.08)]

    // Consonant onset colours.
    private static let onsetL = [F(360, 70, 0.9), F(1300, 150, 0.4)]
    private static let onsetV = [F(300, 60, 0.8), F(1000, 120, 0.3), F(2100, 250, 0.1)]
    private static let onsetR = [F(450, 80, 0.8), F(1250, 140, 0.5), F(1650, 150, 0.5)]
    private static let onsetY = [F(280, 50, 0.8), F(2250, 200, 0.7), F(3000, 250, 0.2)]
    private static let onsetH = [F(1500, 900, 0.8), F(3000, 900, 0.5)]

    private static func voice(f0: Double, onset: [Formant], vowel: [Formant], tail: [Formant],
                              breath: Double = 0.0) -> Voice {
        // Cycle: onset 0-0.8 s, glide to vowel by 1.8 s, hold to 8 s, glide to nasal tail by 9.5 s,
        // hold to 11 s, dip back to the onset colour at 12 s (== 0 s, so the cycle is periodic).
        Voice(f0: f0, keys: [
            Key(t: 0.0, formants: onset, level: 0.45, breath: breath),
            Key(t: 0.8, formants: onset, level: 0.7, breath: breath),
            Key(t: 1.8, formants: vowel, level: 1.0, breath: 0),
            Key(t: 8.0, formants: vowel, level: 1.0, breath: 0),
            Key(t: 9.5, formants: tail, level: 0.8, breath: 0),
            Key(t: 11.0, formants: tail, level: 0.7, breath: 0),
            Key(t: 12.0, formants: onset, level: 0.45, breath: breath),
        ])
    }

    // Ascending deep-bass chanting pitches, whole Hz.
    private static let voices: [String: Voice] = [
        "vedic-lam": voice(f0: 64, onset: onsetL, vowel: vowelA, tail: nasalM),
        "vedic-vam": voice(f0: 68, onset: onsetV, vowel: vowelA, tail: nasalM),
        "vedic-ram": voice(f0: 72, onset: onsetR, vowel: vowelA, tail: nasalM),
        "vedic-yam": voice(f0: 76, onset: onsetY, vowel: vowelA, tail: nasalN),
        "vedic-ham": voice(f0: 80, onset: onsetH, vowel: vowelA, tail: nasalM, breath: 1.0),
        "vedic-om": voice(f0: 66, onset: vowelO, vowel: vowelO, tail: nasalM),
    ]

    /// Three detuned singers. Detune and vibrato rates are chosen so each completes whole cycles in 600 s.
    private struct Singer { let detuneHz: Double, vibratoHz: Double, vibratoRad: Double, phase: Double, gain: Double }
    private static let singers = [
        Singer(detuneHz: -0.4, vibratoHz: 4.8, vibratoRad: 0.10, phase: 0.0, gain: 0.8),
        Singer(detuneHz: 0.0, vibratoHz: 5.0, vibratoRad: 0.12, phase: 2.1, gain: 1.0),
        Singer(detuneHz: 0.4, vibratoHz: 5.2, vibratoRad: 0.10, phase: 4.2, gain: 0.8),
    ]

    public static let ids: [String] = ["vedic-lam", "vedic-vam", "vedic-ram", "vedic-yam", "vedic-ham", "vedic-om"]

    public static func fundamentalHz(id: String) -> Double? { voices[id]?.f0 }

    private static func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    private static func gain(_ fs: [Formant], at f: Double) -> Double {
        fs.reduce(0) { $0 + $1.gain * exp(-0.5 * pow((f - $1.f) / $1.sigma, 2)) }
    }

    private static func harmonicCount(_ v: Voice) -> Int { min(28, Int(2200 / v.f0)) }

    /// Raw (un-normalized) harmonic amplitudes at time `t`, periodic in `cycleSec`.
    private static func amplitudes(_ v: Voice, at t: Double) -> [Double] {
        let c = t.truncatingRemainder(dividingBy: cycleSec)
        var i = 0
        while i < v.keys.count - 2 && c >= v.keys[i + 1].t { i += 1 }
        let a = v.keys[i], b = v.keys[i + 1]
        let w = smooth(min(1, max(0, (c - a.t) / (b.t - a.t))))
        let level = a.level * (1 - w) + b.level * w
        let breath = a.breath * (1 - w) + b.breath * w
        return (1...harmonicCount(v)).map { h in
            let f = Double(h) * v.f0
            let formant = gain(a.formants, at: f) * (1 - w) + gain(b.formants, at: f) * w
            // Glottal-like roll-off (soft, round voice); the breathy "H" onset flattens it a little.
            let tilt = pow(Double(h), -1.5 + 0.5 * breath)
            return 0.3 * level * tilt * (0.06 + formant)
        }
    }

    /// Seeded breath noise, one chant cycle long and repeated, so it is periodic with the cycle.
    private static let breathTable: [Float] = {
        let n = Int(cycleSec * MasterRenderer.sampleRate)
        var state: UInt64 = 0x9E3779B97F4A7C15
        var lp = 0.0
        var t = [Double](repeating: 0, count: n)
        for i in 0..<n {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let w = Double(Int64(bitPattern: state) >> 11) / Double(1 << 52)
            lp += 0.35 * (w - lp)
            t[i] = lp
        }
        let rms = (t.reduce(0) { $0 + $1 * $1 } / Double(n)).squareRoot()
        return t.map { Float($0 / max(rms, 1e-9)) }
    }()

    private static func rawFill(_ v: Voice, start: Int, count: Int, into out: UnsafeMutablePointer<Float>, scale: Double) {
        let sr = MasterRenderer.sampleRate
        let block = 512
        let nh = harmonicCount(v)
        var acc = [Double](repeating: 0, count: block)
        var mod = [Double](repeating: 0, count: block)
        var pos = 0
        while pos < count {
            // Blocks are aligned to absolute sample indices so output doesn't depend on `start`.
            let abs0 = start + pos
            let n = min(block - abs0 % block, count - pos)
            let a0 = amplitudes(v, at: Double(abs0) / sr), a1 = amplitudes(v, at: Double(abs0 + n) / sr)
            for i in 0..<n { acc[i] = 0 }
            for singer in singers {
                for i in 0..<n {
                    let t = Double(abs0 + i) / sr
                    mod[i] = singer.vibratoRad * sin(2 * .pi * singer.vibratoHz * t + singer.phase)
                }
                for h in 1...nh {
                    let hz = Double(h) * (v.f0 + singer.detuneHz)
                    let cyc = hz * Double(abs0) / sr
                    let theta = 2 * Double.pi * (cyc - cyc.rounded(.down)) + singer.phase * Double(h)
                    let dTheta = 2 * Double.pi * hz / sr
                    let amp0 = a0[h - 1] * singer.gain, dAmp = (a1[h - 1] - a0[h - 1]) * singer.gain / Double(n)
                    let hd = Double(h)
                    for i in 0..<n {
                        acc[i] += (amp0 + dAmp * Double(i)) * sin(theta + dTheta * Double(i) + hd * mod[i])
                    }
                }
            }
            // Breath: aspiration noise tied to the breath amount of the current chant position.
            let bAmt = breathAmount(v, at: Double(abs0) / sr)
            if bAmt > 0 {
                for i in 0..<n { acc[i] += 0.14 * bAmt * Double(breathTable[(abs0 + i) % breathTable.count]) }
            }
            for i in 0..<n { out[pos + i] = Float(acc[i] * scale) }
            pos += n
        }
    }

    /// Always a little air in the voice, more on the breathy "H" onset.
    private static func breathAmount(_ v: Voice, at t: Double) -> Double {
        let c = t.truncatingRemainder(dividingBy: cycleSec)
        var i = 0
        while i < v.keys.count - 2 && c >= v.keys[i + 1].t { i += 1 }
        let a = v.keys[i], b = v.keys[i + 1]
        let w = smooth(min(1, max(0, (c - a.t) / (b.t - a.t))))
        return 0.15 + 1.0 * (a.breath * (1 - w) + b.breath * w)
    }

    private static let scaleLock = NSLock()
    nonisolated(unsafe) private static var scaleCache: [String: Double] = [:]

    /// Gain that brings the voice's peak to `targetPeak`, measured over two chant cycles.
    private static func scale(for id: String, _ v: Voice) -> Double {
        scaleLock.lock(); defer { scaleLock.unlock() }
        if let s = scaleCache[id] { return s }
        let n = Int(2 * cycleSec * MasterRenderer.sampleRate)
        var buf = [Float](repeating: 0, count: n)
        buf.withUnsafeMutableBufferPointer { rawFill(v, start: 0, count: n, into: $0.baseAddress!, scale: 1) }
        let peak = Double(buf.reduce(0) { max($0, abs($1)) })
        let s = peak > 0 ? targetPeak / peak : 1
        scaleCache[id] = s
        return s
    }

    /// Chant, identical in both ears (the sea is a separate optional layer, `SeaAmbience`). Unknown ids produce silence.
    public static func fill(id: String, start: Int, count: Int,
                            left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        guard let v = voices[id] else {
            for i in 0..<count { left[i] = 0; right[i] = 0 }
            return
        }
        rawFill(v, start: start, count: count, into: left, scale: scale(for: id, v))
        for i in 0..<count { right[i] = left[i] }
    }

    public static func render(id: String, durationSec: Double = MasterRenderer.masterDurationSec, to url: URL,
                              progress: ((Double) -> Void)? = nil) throws {
        guard voices[id] != nil else { throw CocoaError(.fileReadUnknown) }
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
            fill(id: id, start: done, count: n, left: ch[0], right: ch[1])
            try file.write(from: buf)
            done += n
            progress?(Double(done) / Double(total))
        }
    }
}

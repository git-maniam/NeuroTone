import AVFoundation
import Foundation

/// Synthesized placeholder for Mozart's Sonata for Two Pianos in D major, K. 448 (public-domain
/// composition), Allegro con spirito. An approximate, original-sounding two-voice sketch of the
/// opening idea: Piano I carries a fanfare-like theme then running eighths, Piano II an Alberti
/// accompaniment. Voices are additive piano-like tones (slightly inharmonic partials, per-partial
/// decay, detuned string pair, hammer thump), Piano I panned left of centre, Piano II right.
///
/// Seamless looping: the score is exactly 8 bars at 128 bpm = 15 s, which divides the 600 s
/// master 40 times. Note tails wrap around the end of the period, so the loop point has no
/// click and no gap; the master is the period repeated.
public enum MozartRenderer {
    public static let id = "mozart-k448"
    public static let bpm = 128.0
    public static let bars = 8
    public static var periodSec: Double { Double(bars) * 4 * 60 / bpm }
    static let peak: Float = 0.5

    private struct Note { let midi: Int; let start: Double; let len: Double; let vel: Double; let pan: Double }  // beats

    private static func score() -> [Note] {
        var notes: [Note] = []
        // Piano I theme; (midi, start in eighths, length in eighths).
        let theme: [(Int, Int, Int)] = [
            (74, 0, 2), (74, 2, 1), (78, 3, 1), (81, 4, 2), (78, 6, 2),
            (79, 8, 2), (76, 10, 1), (79, 11, 1), (78, 12, 4),
            (76, 16, 2), (76, 18, 1), (79, 19, 1), (83, 20, 2), (79, 22, 2),
            (81, 24, 2), (78, 26, 2), (79, 28, 2), (81, 30, 2),
            (74, 32, 1), (76, 33, 1), (78, 34, 1), (79, 35, 1), (81, 36, 1), (79, 37, 1), (78, 38, 1), (76, 39, 1),
            (74, 40, 1), (76, 41, 1), (78, 42, 1), (79, 43, 1), (81, 44, 1), (83, 45, 1), (81, 46, 1), (79, 47, 1),
            (81, 48, 2), (78, 50, 2), (74, 52, 2), (78, 54, 2),
            (73, 56, 2), (74, 58, 6)
        ]
        for (m, s, l) in theme {
            let accent = s % 8 == 0 ? 0.92 : 0.78
            notes.append(Note(midi: m, start: Double(s) / 2, len: Double(l) / 2, vel: accent, pan: 0.38))
        }
        // Piano I octave-doubling on the opening bar gives the fanfare weight.
        notes.append(Note(midi: 62, start: 0, len: 1, vel: 0.8, pan: 0.38))
        // Piano II: Alberti figure (low, high, mid, high) per bar; D, G, A7, A, D, G, A, D.
        let chords: [(Int, Int, Int)] = [(50, 54, 57), (47, 50, 55), (45, 52, 55), (45, 52, 57),
                                         (50, 54, 57), (47, 50, 55), (45, 52, 57), (50, 54, 57)]
        for (bar, c) in chords.enumerated() {
            let pat = [c.0, c.2, c.1, c.2, c.0, c.2, c.1, c.2]
            for (i, m) in pat.enumerated() {
                if bar == bars - 1 && i >= 4 { break }
                notes.append(Note(midi: m, start: Double(bar * 4) + Double(i) / 2, len: 0.5, vel: i % 2 == 0 ? 0.55 : 0.4, pan: 0.62))
            }
        }
        notes.append(Note(midi: 50, start: 30, len: 2, vel: 0.6, pan: 0.62))
        notes.append(Note(midi: 57, start: 30, len: 2, vel: 0.5, pan: 0.62))
        // Piano II echoes the opening motif up an octave in bars 3-4 (a call and answer).
        for (m, s, l) in [(86, 16, 2), (86, 18, 1), (90, 19, 1), (93, 20, 2), (90, 22, 2)] {
            notes.append(Note(midi: m, start: Double(s) / 2, len: Double(l) / 2, vel: 0.35, pan: 0.62))
        }
        return notes
    }

    /// One 15 s stereo period (cached), tails wrapped, peak-normalized to ≈0.5.
    private static let period: (l: [Float], r: [Float]) = {
        let sr = MasterRenderer.sampleRate
        let n = Int((periodSec * sr).rounded())
        var l = [Double](repeating: 0, count: n), r = l
        var seed: UInt64 = 0x4B343438
        let beat = 60 / bpm
        for note in score() {
            let f0 = 440 * pow(2, Double(note.midi - 69) / 12)
            let t0 = note.start * beat, off = note.len * beat
            let total = off + 0.45
            let baseT = min(4.0, 3.2 * pow(220 / f0, 0.35)) * (note.len < 1 ? 0.8 : 1)
            let partials = max(3, min(10, Int(5200 / f0)))
            let sPos = Int(t0 * sr), count = Int(min(total + 1.5, 4.5) * sr)
            let gl = 1 - note.pan, gr = note.pan
            var noise = 0.0
            for i in 0..<count {
                let t = Double(i) / sr
                var v = 0.0
                for k in 1...partials {
                    let kd = Double(k)
                    let f = f0 * kd * (1 + 0.0004 * kd * kd).squareRoot()
                    if f > 9000 { break }
                    let a = pow(kd, -1.15) * (1 + (note.vel - 0.5) * 0.4 * kd / 4)
                    let env = exp(-t / (baseT / (1 + 0.7 * (kd - 1))))
                    v += a * env * (sin(2 * .pi * f * t) + 0.5 * sin(2 * .pi * f * 1.0007 * t + 0.7 * kd))
                }
                // Attack ramp, damper release after key-up.
                var g = min(1, t / 0.004)
                if t > off { g *= exp(-(t - off) / 0.12) }
                if g < 1e-5 && t > off { break }
                // Hammer thump: brief low-passed noise.
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let w = Double(Int64(bitPattern: seed >> 11) % 2000) / 1000 - 1
                noise += 0.25 * (w - noise)
                v = (v + noise * 1.5 * exp(-t / 0.012)) * g * note.vel * 0.12
                let idx = (sPos + i) % n
                l[idx] += v * gl; r[idx] += v * gr
            }
        }
        let pk = max(l.map(abs).max() ?? 0, r.map(abs).max() ?? 0, 1e-9)
        let scale = Double(peak) / pk
        return (l.map { Float($0 * scale) }, r.map { Float($0 * scale) })
    }()

    /// Fills `count` frames starting at absolute frame `start` (the period repeats forever).
    public static func fill(start: Int, count: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        let p = period, n = p.l.count
        var idx = ((start % n) + n) % n
        for i in 0..<count {
            left[i] = p.l[idx]; right[i] = p.r[idx]
            idx += 1; if idx == n { idx = 0 }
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

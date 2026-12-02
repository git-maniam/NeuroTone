import AVFoundation
import Foundation

/// Turns a short spoken syllable (from a macOS speech voice) into a long, deep, choir-like chant pad:
/// random-phase spectral stretch (each ear independently, so the pad is wide), a shift down into the
/// bass register, and a soft room reverb. The result is a WAV that `RecordingImporter` turns into a
/// seamless loop. This is processed synthetic speech, not a recording of a person.
public enum VoiceChant {
    public struct Params {
        public var targetSec = 40.0        // length of the stretched pad before the pitch shift
        public var windowSec = 0.4         // spectral window; longer = smoother, more choir-like
        public var pitchRatio = 0.72       // < 1 lowers pitch (and formants) and lengthens
        public var reverbWet = 0.22
        public var targetPeak = 0.5
        public init() {}
    }

    // MARK: - Decode

    public static func decodeMono(_ url: URL) throws -> (samples: [Float], sampleRate: Double) {
        let file = try AVAudioFile(forReading: url)
        let fmt = file.processingFormat
        guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(file.length)) else {
            throw CocoaError(.fileReadUnknown)
        }
        try file.read(into: buf)
        let n = Int(buf.frameLength), chans = Int(fmt.channelCount)
        var out = [Float](repeating: 0, count: n)
        for c in 0..<chans { let p = buf.floatChannelData![c]; for i in 0..<n { out[i] += p[i] / Float(chans) } }
        return (out, fmt.sampleRate)
    }

    // MARK: - FFT (radix-2, in place)

    private static func fft(_ re: inout [Double], _ im: inout [Double], inverse: Bool) {
        let n = re.count
        var j = 0
        for i in 1..<n {
            var bit = n >> 1
            while j & bit != 0 { j ^= bit; bit >>= 1 }
            j ^= bit
            if i < j { re.swapAt(i, j); im.swapAt(i, j) }
        }
        var len = 2
        while len <= n {
            let ang = 2 * Double.pi / Double(len) * (inverse ? 1 : -1)
            let wr = cos(ang), wi = sin(ang)
            var i = 0
            while i < n {
                var cr = 1.0, ci = 0.0
                for k in 0..<(len / 2) {
                    let a = i + k, b = i + k + len / 2
                    let tr = re[b] * cr - im[b] * ci, ti = re[b] * ci + im[b] * cr
                    re[b] = re[a] - tr; im[b] = im[a] - ti
                    re[a] += tr; im[a] += ti
                    let ncr = cr * wr - ci * wi
                    ci = cr * wi + ci * wr
                    cr = ncr
                }
                i += len
            }
            len <<= 1
        }
        if inverse { for i in 0..<n { re[i] /= Double(n); im[i] /= Double(n) } }
    }

    // MARK: - Stretch

    /// Random-phase spectral stretch: keeps each window's magnitude spectrum and randomizes its phase.
    static func stretch(_ x: [Float], sampleRate: Double, factor: Double, windowSec: Double, seed: UInt64) -> [Float] {
        var n = 1024
        while Double(n) < windowSec * sampleRate { n <<= 1 }
        let hopOut = n / 2
        let hopIn = max(1.0, Double(hopOut) / factor)
        let frames = Int(Double(x.count) / hopIn) + 1
        let window = (0..<n).map { sin(Double.pi * (Double($0) + 0.5) / Double(n)) }   // sin² pairs sum to 1 at 50 %
        var out = [Double](repeating: 0, count: frames * hopOut + n)
        var state = seed &* 6364136223846793005 &+ 1442695040888963407
        func rand() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53)
        }
        var re = [Double](repeating: 0, count: n), im = re
        for f in 0..<frames {
            let start = Int(Double(f) * hopIn)
            for i in 0..<n {
                let k = start + i
                re[i] = k < x.count ? Double(x[k]) * window[i] : 0
                im[i] = 0
            }
            fft(&re, &im, inverse: false)
            // Randomize phase, keep magnitude, and keep the spectrum conjugate-symmetric (real output).
            for i in 0...(n / 2) {
                let mag = (re[i] * re[i] + im[i] * im[i]).squareRoot()
                let ph = (i == 0 || i == n / 2) ? 0 : 2 * Double.pi * rand()
                re[i] = mag * cos(ph); im[i] = mag * sin(ph)
                if i > 0 && i < n / 2 { re[n - i] = re[i]; im[n - i] = -im[i] }
            }
            fft(&re, &im, inverse: true)
            let o = f * hopOut
            for i in 0..<n { out[o + i] += re[i] * window[i] }
        }
        return out.prefix(frames * hopOut).map { Float($0) }
    }

    // MARK: - Pitch shift by resampling, reverb

    static func resample(_ x: [Float], ratio: Double) -> [Float] {
        let count = Int(Double(x.count - 4) / ratio)
        return (0..<max(0, count)).map { i in
            let p = Double(i) * ratio
            let k = Int(p), f = Float(p - Double(k))
            let a = x[k], b = x[k + 1], c = x[k + 2], d = x[max(0, k - 1)]
            // Catmull-Rom interpolation.
            return b + 0.5 * f * (c - d + f * (2 * d - 5 * a + 4 * b - c + f * (3 * (a - b) + c - d)))
        }
    }

    /// Schroeder reverb (4 combs + 2 all-passes), tuned for a soft hall.
    static func reverb(_ x: [Float], sampleRate: Double, wet: Double, seedOffset: Int) -> [Float] {
        let scale = sampleRate / 44100
        let combs = [1557, 1617, 1491, 1422].map { Int(Double($0 + seedOffset * 23) * scale) }
        var wetSig = [Float](repeating: 0, count: x.count)
        for d in combs {
            var buf = [Float](repeating: 0, count: d)
            var lp: Float = 0
            var idx = 0
            for i in 0..<x.count {
                let y = buf[idx]
                lp += 0.35 * (y - lp)                  // damping keeps the tail dark and soft
                buf[idx] = x[i] + lp * 0.88
                idx += 1; if idx == d { idx = 0 }
                wetSig[i] += y * 0.25
            }
        }
        for d in [Int(225 * scale), Int(556 * scale)] {
            var buf = [Float](repeating: 0, count: d)
            var idx = 0
            for i in 0..<x.count {
                let b = buf[idx]
                let v = wetSig[i] + 0.5 * b
                buf[idx] = v
                wetSig[i] = b - 0.5 * v
                idx += 1; if idx == d { idx = 0 }
            }
        }
        let w = Float(wet)
        return (0..<x.count).map { x[$0] * (1 - w) + wetSig[$0] * w * 2 }
    }

    // MARK: - Build

    /// Builds a stereo chant pad from a spoken-syllable file and writes it as a 48 kHz WAV.
    public static func make(utterance: URL, output: URL, params p: Params = Params()) throws {
        let (voice, sr) = try decodeMono(utterance)
        // Trim leading/trailing silence so the stretch spends its length on the voiced syllable.
        let thresh: Float = 0.01 * (voice.map(abs).max() ?? 1)
        let first = voice.firstIndex { abs($0) > thresh } ?? 0
        let last = voice.lastIndex { abs($0) > thresh } ?? voice.count - 1
        let syll = Array(voice[first...max(first + 1, last)])
        let factor = p.targetSec / (Double(syll.count) / sr)

        var channels: [[Float]] = []
        for c in 0..<2 {
            var ch = stretch(syll, sampleRate: sr, factor: factor, windowSec: p.windowSec, seed: UInt64(101 + c * 77))
            ch = resample(ch, ratio: p.pitchRatio)
            ch = reverb(ch, sampleRate: sr, wet: p.reverbWet, seedOffset: c)
            channels.append(ch)
        }
        // Resample to the master rate if the voice file was recorded at another rate.
        if abs(sr - MasterRenderer.sampleRate) > 1 {
            channels = channels.map { resample($0, ratio: sr / MasterRenderer.sampleRate) }
        }
        let n = min(channels[0].count, channels[1].count)
        let peak = channels.map { $0.prefix(n).map(abs).max() ?? 0 }.max() ?? 1
        let g = Float(p.targetPeak) / max(peak, 1e-6)

        let fmt = AVAudioFormat(standardFormatWithSampleRate: MasterRenderer.sampleRate, channels: 2)!
        try? FileManager.default.removeItem(at: output)
        let file = try AVAudioFile(forWriting: output, settings: [AVFormatIDKey: kAudioFormatLinearPCM,
                                                                  AVSampleRateKey: MasterRenderer.sampleRate,
                                                                  AVNumberOfChannelsKey: 2,
                                                                  AVLinearPCMBitDepthKey: 32,
                                                                  AVLinearPCMIsFloatKey: true],
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(n)) else { throw CocoaError(.fileWriteUnknown) }
        buf.frameLength = AVAudioFrameCount(n)
        for c in 0..<2 { for i in 0..<n { buf.floatChannelData![c][i] = channels[c][i] * g } }
        try file.write(from: buf)
    }
}

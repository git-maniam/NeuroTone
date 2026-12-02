import AVFoundation
import Foundation

/// Turns a recorded chant (or any audio file) into a seamless looping master: decode → trim silence →
/// normalize → equal-power crossfade of the tail into the head → ALAC 24-bit/48 kHz stereo .m4a.
public enum RecordingImporter {
    public static let minimumDurationSec = 10.0
    public static let silenceThresholdDB = -50.0
    public static let keepPaddingSec = 0.2

    public struct Report: Sendable {
        public let durationSec: Double
        public let peakBefore: Double
        public let gainApplied: Double
    }

    public enum ImportError: Error, LocalizedError {
        case tooShort(Double)
        case silent
        case decodeFailed(String)
        public var errorDescription: String? {
            switch self {
            case .tooShort(let s): return String(format: "Recording is too short (%.1f s after trimming); at least %.0f s is required.", s, RecordingImporter.minimumDurationSec)
            case .silent: return "Recording is silent."
            case .decodeFailed(let m): return "Could not decode audio: \(m)"
            }
        }
    }

    /// Equal-power crossfade of the last X seconds into the first X seconds. Result length is N - X and
    /// wraps without a click: master[0] continues the signal of in[N-X-1]. X is clamped to 20% of N.
    public static func makeLoop(left: [Float], right: [Float], sampleRate: Double, crossfadeSec: Double) -> (left: [Float], right: [Float]) {
        let n = min(left.count, right.count)
        let x = max(0, min(Int(crossfadeSec * sampleRate), n / 5))
        func loop(_ s: [Float]) -> [Float] {
            guard x > 0 else { return Array(s[0..<n]) }
            var out = [Float](repeating: 0, count: n - x)
            for i in 0..<x {
                let w = Double(i) / Double(x) * Double.pi / 2
                out[i] = Float(Double(s[i]) * sin(w) + Double(s[n - x + i]) * cos(w))
            }
            for i in x..<(n - x) { out[i] = s[i] }
            return out
        }
        return (loop(left), loop(right))
    }

    public static func importFile(input: URL, output: URL, trimSilence: Bool = true, crossfadeSec: Double = 3,
                                  targetPeak: Double = 0.5, progress: ((Double) -> Void)? = nil) throws -> Report {
        let sr = MasterRenderer.sampleRate
        var (l, r) = try decode(input, sampleRate: sr)
        progress?(0.2)
        if trimSilence {
            let thr = Float(pow(10, silenceThresholdDB / 20))
            let first = (0..<l.count).first { abs(l[$0]) > thr || abs(r[$0]) > thr }
            let last = (0..<l.count).last { abs(l[$0]) > thr || abs(r[$0]) > thr }
            guard let f = first, let e = last else { throw ImportError.silent }
            let pad = Int(keepPaddingSec * sr)
            let a = max(0, f - pad), b = min(l.count, e + pad + 1)
            l = Array(l[a..<b]); r = Array(r[a..<b])
        }
        let dur = Double(l.count) / sr
        guard dur >= minimumDurationSec else { throw ImportError.tooShort(dur) }
        var peak: Float = 0
        for i in 0..<l.count { peak = max(peak, abs(l[i]), abs(r[i])) }
        guard peak > 0 else { throw ImportError.silent }
        let gain = Float(targetPeak) / peak
        for i in 0..<l.count { l[i] *= gain; r[i] *= gain }
        progress?(0.4)
        let loop = makeLoop(left: l, right: r, sampleRate: sr, crossfadeSec: crossfadeSec)
        try write(loop.left, loop.right, to: output, progress: { progress?(0.4 + 0.6 * $0) })
        return Report(durationSec: Double(loop.left.count) / sr, peakBefore: Double(peak), gainApplied: Double(gain))
    }

    private static func decode(_ url: URL, sampleRate: Double) throws -> ([Float], [Float]) {
        let file: AVAudioFile
        do { file = try AVAudioFile(forReading: url) } catch { throw ImportError.decodeFailed(error.localizedDescription) }
        let inFmt = file.processingFormat
        let mono = inFmt.channelCount == 1
        guard let outFmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate,
                                         channels: mono ? 1 : 2, interleaved: false),
              let conv = AVAudioConverter(from: inFmt, to: outFmt)
        else { throw ImportError.decodeFailed("unsupported format") }
        let inCap: AVAudioFrameCount = 65_536
        let outCap = AVAudioFrameCount(Double(inCap) * sampleRate / inFmt.sampleRate) + 4096
        guard let inBuf = AVAudioPCMBuffer(pcmFormat: inFmt, frameCapacity: inCap),
              let outBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: outCap)
        else { throw ImportError.decodeFailed("buffer allocation") }
        var l = [Float](), r = [Float]()
        var eof = false
        while true {
            var readError: Error?
            var status: AVAudioConverterOutputStatus = .haveData
            var err: NSError?
            outBuf.frameLength = 0
            status = conv.convert(to: outBuf, error: &err) { _, inStatus in
                if eof { inStatus.pointee = .endOfStream; return nil }
                if file.framePosition >= file.length { eof = true; inStatus.pointee = .endOfStream; return nil }
                do { try file.read(into: inBuf, frameCount: inCap) } catch { readError = error }
                if readError != nil || inBuf.frameLength == 0 { eof = true; inStatus.pointee = .endOfStream; return nil }
                inStatus.pointee = .haveData
                return inBuf
            }
            if let e = readError ?? err { throw ImportError.decodeFailed(e.localizedDescription) }
            if status == .error { throw ImportError.decodeFailed("conversion failed") }
            let n = Int(outBuf.frameLength)
            if n > 0, let ch = outBuf.floatChannelData {
                l.append(contentsOf: UnsafeBufferPointer(start: ch[0], count: n))
                r.append(contentsOf: UnsafeBufferPointer(start: ch[mono ? 0 : 1], count: n))
            }
            if status == .endOfStream || (n == 0 && eof) { break }
        }
        return (l, r)
    }

    private static func write(_ l: [Float], _ r: [Float], to url: URL, progress: ((Double) -> Void)?) throws {
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatAppleLossless,
                                       AVSampleRateKey: MasterRenderer.sampleRate,
                                       AVNumberOfChannelsKey: 2, AVEncoderBitDepthHintKey: 24]
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let chunk = 48_000 * 5
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(chunk))
        else { throw CocoaError(.fileWriteUnknown) }
        var done = 0
        while done < l.count {
            let n = min(chunk, l.count - done)
            buf.frameLength = AVAudioFrameCount(n)
            let ch = buf.floatChannelData!
            l.withUnsafeBufferPointer { ch[0].update(from: $0.baseAddress! + done, count: n) }
            r.withUnsafeBufferPointer { ch[1].update(from: $0.baseAddress! + done, count: n) }
            try file.write(from: buf)
            done += n
            progress?(Double(done) / Double(l.count))
        }
    }
}

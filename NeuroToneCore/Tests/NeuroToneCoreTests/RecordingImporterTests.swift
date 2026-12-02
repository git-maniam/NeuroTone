import XCTest
import AVFoundation
@testable import NeuroToneCore

final class RecordingImporterTests: XCTestCase {
    let sr = 48_000.0

    func sine(_ n: Int, hz: Double = 440, amp: Double = 0.5) -> [Float] {
        (0..<n).map { Float(amp * sin(2 * Double.pi * hz * Double($0) / 48_000)) }
    }

    func maxStep(_ s: [Float]) -> Float {
        (1..<s.count).map { abs(s[$0] - s[$0 - 1]) }.max() ?? 0
    }

    func testLoopLengthAndSeam() {
        let n = Int(12.3456 * sr), x = Int(2 * sr)   // non-whole number of cycles
        let input = sine(n)
        let out = RecordingImporter.makeLoop(left: input, right: input, sampleRate: sr, crossfadeSec: 2)
        XCTAssertEqual(out.left.count, n - x)
        let wrap = abs(out.left[0] - out.left[out.left.count - 1])
        XCTAssertLessThanOrEqual(wrap, maxStep(out.left) * 1.01)
        XCTAssertLessThanOrEqual(wrap, maxStep(input) * 1.01)
    }

    func testEqualPowerCrossfade() {
        let n = 1000
        let a = [Float](repeating: 1, count: n)
        let b = a   // constant signal: output = sin(w)+cos(w)
        let out = RecordingImporter.makeLoop(left: b, right: b, sampleRate: 100, crossfadeSec: 3)   // X = 300, clamped to 200 (20%)
        XCTAssertEqual(out.left.count, n - 200)   // clamped to 200
        XCTAssertEqual(out.left[0], 1, accuracy: 1e-6)
        let mid = 100
        let w = Double(mid) / 200 * Double.pi / 2
        XCTAssertEqual(Double(out.left[mid]), sin(w) + cos(w), accuracy: 1e-5)
        XCTAssertEqual(out.left[300], 1)
        // power sum of weights is constant
        XCTAssertEqual(sin(w) * sin(w) + cos(w) * cos(w), 1, accuracy: 1e-12)
    }

    func testRejectsShortInput() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let wav = dir.appendingPathComponent("short.wav")
        try writeWav(sine(Int(5 * sr)), to: wav)
        XCTAssertThrowsError(try RecordingImporter.importFile(input: wav, output: dir.appendingPathComponent("o.m4a"))) {
            XCTAssertTrue($0 is RecordingImporter.ImportError)
        }
    }

    func testImportFileEndToEnd() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let wav = dir.appendingPathComponent("in.wav")
        let n = Int(15 * sr)
        try writeWav(sine(n, amp: 0.8), to: wav)
        let out = dir.appendingPathComponent("out.m4a")
        let rep = try RecordingImporter.importFile(input: wav, output: out, trimSilence: false, crossfadeSec: 2)
        let f = try AVAudioFile(forReading: out)
        XCTAssertEqual(f.fileFormat.sampleRate, 48_000)
        XCTAssertEqual(f.fileFormat.channelCount, 2)
        XCTAssertEqual(f.fileFormat.settings[AVFormatIDKey] as? UInt32, kAudioFormatAppleLossless)
        let expected = n - Int(2 * sr)
        XCTAssertEqual(Double(f.length), Double(expected), accuracy: 2048)
        XCTAssertEqual(rep.durationSec, Double(expected) / sr, accuracy: 0.05)
        XCTAssertEqual(rep.peakBefore, 0.8, accuracy: 0.01)
        XCTAssertEqual(rep.gainApplied, 0.5 / 0.8, accuracy: 0.02)
    }

    private func writeWav(_ s: [Float], to url: URL) throws {
        let f = try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000.0,
                                                            AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16],
                                commonFormat: .pcmFormatFloat32, interleaved: false)
        let buf = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(s.count))!
        buf.frameLength = AVAudioFrameCount(s.count)
        s.withUnsafeBufferPointer { buf.floatChannelData![0].update(from: $0.baseAddress!, count: s.count) }
        try f.write(from: buf)
    }
}

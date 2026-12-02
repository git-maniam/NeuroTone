import AVFoundation
import XCTest
@testable import NeuroToneCore

final class VedicTests: XCTestCase {
    private func render(_ id: String, start: Int, count: Int) -> [Float] {
        var l = [Float](repeating: 0, count: count), r = l
        VedicRenderer.fill(id: id, start: start, count: count, left: &l, right: &r)
        return l
    }

    func testSixSoundsMatchRenderer() {
        XCTAssertEqual(VedicSound.all.map(\.name), ["Lam", "Vam", "Ram", "Yam", "Ham", "Om"])
        XCTAssertEqual(VedicSound.all.map(\.id), VedicRenderer.ids)
        XCTAssertTrue(VedicSound.all.allSatisfy { $0.evidence == .traditionalChantExperimental })
    }

    func testPurposeAtMostThreeSentencesAndNoBannedWords() {
        for s in VedicSound.all {
            let sentences = s.purpose.split(separator: ".").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            XCTAssertLessThanOrEqual(sentences.count, 3, s.name)
            XCTAssertTrue(s.purpose.hasSuffix("rather than scientific research."), s.name)
            XCTAssertFalse(s.purpose.lowercased().contains("unverified"))
        }
    }

    func testPeakIsAboutHalfScaleAndPitchInChantingRange() {
        for id in VedicRenderer.ids {
            let x = render(id, start: 0, count: 48_000 * 12)
            let peak = x.map(abs).max()!
            XCTAssertLessThanOrEqual(peak, 0.56, id)
            XCTAssertGreaterThan(peak, 0.25, id)   // a detuned choir peaks differently from window to window
            let f0 = VedicRenderer.fundamentalHz(id: id)!
            XCTAssertTrue((60...100).contains(f0), id)   // deep bass
            XCTAssertEqual((f0 * 600).truncatingRemainder(dividingBy: 1), 0, accuracy: 1e-9)
        }
        XCTAssertEqual(600.0.truncatingRemainder(dividingBy: VedicRenderer.cycleSec), 0)
    }

    func testLoopSeamIsContinuous() {
        let total = Int(MasterRenderer.masterDurationSec * MasterRenderer.sampleRate)
        for id in VedicRenderer.ids {
            let tail = render(id, start: total - 2000, count: 2000)
            let head = render(id, start: 0, count: 2000)
            let seam = abs(head[0] - tail[1999])
            let typical = zip(tail.dropFirst(), tail).map { abs($0 - $1) }.max()!
            XCTAssertLessThanOrEqual(seam, typical * 1.05 + 1e-5, id)
            let later = render(id, start: total, count: 2000)
            for i in 0..<2000 { XCTAssertEqual(head[i], later[i], accuracy: 1e-4, id) }
        }
    }

    func testSpectraAreDistinct() {
        // 1 s of sustained vowel (t = 4 s), 20 Hz bins up to 4 kHz, normalized.
        let n = 48_000
        func spectrum(_ id: String) -> [Double] {
            let x = render(id, start: 4 * 48_000, count: n)
            return stride(from: 20.0, to: 4000, by: 20).map { hz in
                var re = 0.0, im = 0.0
                for i in 0..<n { let a = 2 * .pi * hz * Double(i) / 48_000; re += Double(x[i]) * cos(a); im += Double(x[i]) * sin(a) }
                return re * re + im * im
            }
        }
        let specs = VedicRenderer.ids.map { id -> [Double] in
            let s = spectrum(id)
            let m = (s.map { $0 * $0 }.reduce(0, +)).squareRoot()
            return s.map { $0 / m }
        }
        for i in 0..<specs.count {
            for j in (i + 1)..<specs.count {
                let cos = zip(specs[i], specs[j]).map { $0 * $1 }.reduce(0, +)
                XCTAssertLessThan(cos, 0.9, "\(VedicRenderer.ids[i]) vs \(VedicRenderer.ids[j])")
            }
        }
    }

    func testOnsetColoursDifferBetweenSoundsAtSamePitchEnvelope() {
        // Spectral centroid in the first second (consonant onset) must differ across sounds.
        let n = 48_000
        func centroid(_ id: String) -> Double {
            let x = render(id, start: 24_000, count: n)
            var num = 0.0, den = 0.0
            for hz in stride(from: 40.0, to: 4000, by: 40) {
                var re = 0.0, im = 0.0
                for i in 0..<n { let a = 2 * .pi * hz * Double(i) / 48_000; re += Double(x[i]) * cos(a); im += Double(x[i]) * sin(a) }
                let p = re * re + im * im
                num += hz * p; den += p
            }
            return num / den
        }
        let c = VedicRenderer.ids.map(centroid)
        XCTAssertEqual(Set(c.map { Int($0 / 10) }).count, 6, "\(c)")
    }

    func testRenderAndVerifyShortFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("vedic-test-\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: url) }
        try VedicRenderer.render(id: "vedic-om", durationSec: 5, to: url)
        let f = try AVAudioFile(forReading: url)
        XCTAssertEqual(f.processingFormat.sampleRate, 48_000)
        XCTAssertEqual(f.processingFormat.channelCount, 2)
        XCTAssertEqual(Double(f.length), 5 * 48_000, accuracy: 2_048)
        let buf = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length))!
        try f.read(into: buf)
        let ch = buf.floatChannelData![0]
        let peak = (0..<Int(buf.frameLength)).map { abs(ch[$0]) }.max()!
        XCTAssertGreaterThan(peak, 0.3)
        XCTAssertLessThanOrEqual(peak, 0.55)
    }
}

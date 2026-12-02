import XCTest
@testable import NeuroToneCore

final class MozartTests: XCTestCase {
    private func render(start: Int, count: Int) -> (l: [Float], r: [Float]) {
        var l = [Float](repeating: 0, count: count), r = l
        MozartRenderer.fill(start: start, count: count, left: &l, right: &r)
        return (l, r)
    }

    func testPeakAndNotSilent() {
        let (l, r) = render(start: 0, count: 48_000 * 15)
        let peak = max(l.map(abs).max()!, r.map(abs).max()!)
        XCTAssertLessThanOrEqual(peak, 0.5001)
        XCTAssertGreaterThan(peak, 0.45)
        let rms = (l.map { Double($0 * $0) }.reduce(0, +) / Double(l.count)).squareRoot()
        XCTAssertGreaterThan(rms, 0.01)
        XCTAssertNotEqual(l, r)   // two pianos panned apart
    }

    func testPeriodDividesMasterAndSeamIsContinuous() {
        XCTAssertEqual(MasterRenderer.masterDurationSec.truncatingRemainder(dividingBy: MozartRenderer.periodSec), 0, accuracy: 1e-9)
        let total = Int(MasterRenderer.masterDurationSec * MasterRenderer.sampleRate)
        let tail = render(start: total - 2000, count: 2000).l
        let head = render(start: 0, count: 2000).l
        let seam = abs(head[0] - tail[1999])
        let typical = zip(tail.dropFirst(), tail).map { abs($0 - $1) }.max()!
        XCTAssertLessThanOrEqual(seam, typical * 1.5 + 1e-4)
        XCTAssertLessThan(seam, 0.05)
        let later = render(start: total, count: 2000).l
        XCTAssertEqual(head, later)
    }

    func testSessionTextAndMetadata() {
        let s = MozartSession()
        XCTAssertEqual(s.id, "mozart-k448")
        XCTAssertEqual(s.evidence, .weaklyReplicatedScience)
        XCTAssertEqual(s.defaultSessionSec, 900)
        XCTAssertTrue(s.framingText.contains("brief, narrow boost to spatial-reasoning"))
        for text in [s.name, s.framingText, s.assetNote, s.evidence.label] {
            XCTAssertFalse(text.lowercased().contains("unverified"))
            XCTAssertFalse(text.lowercased().contains("contested"))
        }
        XCTAssertTrue(s.assetNote.lowercased().contains("placeholder"))
    }

    func testRenderWritesFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mozart-test.m4a")
        try MozartRenderer.render(durationSec: 20, to: url)
        XCTAssertGreaterThan(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as! Int, 10_000)
        try? FileManager.default.removeItem(at: url)
    }
}

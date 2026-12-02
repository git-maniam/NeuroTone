import XCTest
@testable import NeuroToneCore

final class SeaTests: XCTestCase {
    private func render(start: Int, count: Int) -> (l: [Float], r: [Float]) {
        var l = [Float](repeating: 0, count: count), r = l
        SeaAmbience.fill(start: start, count: count, left: &l, right: &r)
        return (l, r)
    }

    func testIsVeryQuiet() {
        let (l, _) = render(start: 0, count: 48_000 * 30)
        let rms = (l.reduce(0) { $0 + Double($1 * $1) } / Double(l.count)).squareRoot()
        XCTAssertGreaterThan(rms, 0.001)
        XCTAssertLessThan(rms, 0.02)
        XCTAssertLessThan(l.map(abs).max()!, 0.1)
    }

    func testSeamIsContinuousAndPeriodic() {
        let tableLen = Int(SeaAmbience.tableSec * 48_000)
        let tail = render(start: tableLen - 4, count: 4).l
        let head = render(start: tableLen, count: 4).l
        // The wrap step must look like any other step (noise is band-limited, so steps are small).
        let wrapStep = abs(head[0] - tail[3])
        let typical = zip(tail.dropFirst(), tail).map { abs($0 - $1) }.max()!
        XCTAssertLessThan(wrapStep, 0.008)   // ordinary noise steps are up to ~0.004
        XCTAssertLessThan(typical, 0.008)
        let total = Int(MasterRenderer.masterDurationSec * 48_000)
        XCTAssertEqual(render(start: total, count: 100).l, render(start: 0, count: 100).l)
    }

    func testEarsAreDecorrelated() {
        let (l, r) = render(start: 48_000 * 5, count: 48_000)
        let dot = zip(l, r).reduce(0.0) { $0 + Double($1.0 * $1.1) }
        let nl = l.reduce(0.0) { $0 + Double($1 * $1) }.squareRoot()
        let nr = r.reduce(0.0) { $0 + Double($1 * $1) }.squareRoot()
        XCTAssertLessThan(abs(dot / (nl * nr)), 0.3)
    }
}

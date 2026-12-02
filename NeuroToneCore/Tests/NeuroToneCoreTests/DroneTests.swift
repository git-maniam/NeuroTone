import XCTest
@testable import NeuroToneCore

final class DroneTests: XCTestCase {
    private func render(start: Int, count: Int) -> (l: [Float], r: [Float]) {
        var l = [Float](repeating: 0, count: count), r = l
        DroneRenderer.fill(start: start, count: count, left: &l, right: &r)
        return (l, r)
    }

    func testPeakLevelHasHeadroomAndIsNotSilent() {
        let (l, _) = render(start: 0, count: 48_000 * 24)   // two full vowel cycles
        let peak = l.map(abs).max()!
        print("drone peak:", peak)
        XCTAssertLessThanOrEqual(peak, 0.5)
        XCTAssertGreaterThan(peak, 0.3)
    }

    func testIdenticalInBothEarsSoNoBinauralInterference() {
        let (l, r) = render(start: 12_345, count: 48_000)
        XCTAssertEqual(l, r)
    }

    func testLoopSeamIsContinuous() {
        let total = Int(MasterRenderer.masterDurationSec * MasterRenderer.sampleRate)
        let tail = render(start: total - 2000, count: 2000).l
        let head = render(start: 0, count: 2000).l
        // Whole-cycle design: the sample "after" the end equals the first sample, so the step across
        // the seam must look like any other step (no jump).
        let seam = abs(head[0] - tail[1999])
        let typical = zip(tail.dropFirst(), tail).map { abs($0 - $1) }.max()!
        XCTAssertLessThanOrEqual(seam, typical * 1.05 + 1e-5)
        // And the signal one full master later is identical to the start.
        let later = render(start: total, count: 2000).l
        for i in 0..<2000 { XCTAssertEqual(head[i], later[i], accuracy: 1e-4) }
    }

    func testFundamentalDominatesAsDeepBass() {
        let n = 48_000 * 2
        let l = render(start: 0, count: n).l
        func power(at hz: Double) -> Double {
            var re = 0.0, im = 0.0
            for i in 0..<n { let a = 2 * .pi * hz * Double(i) / 48_000; re += Double(l[i]) * cos(a); im += Double(l[i]) * sin(a) }
            return re * re + im * im
        }
        let f0 = power(at: DroneRenderer.fundamentalHz)
        XCTAssertGreaterThan(f0, power(at: 2 * DroneRenderer.fundamentalHz))
        XCTAssertGreaterThan(f0, power(at: 10 * DroneRenderer.fundamentalHz))
        XCTAssertLessThan(DroneRenderer.fundamentalHz, 100)  // deep bass range
    }

    func testCycleDividesMasterEvenly() {
        XCTAssertEqual(600.0.truncatingRemainder(dividingBy: DroneRenderer.cycleSec), 0)
        XCTAssertEqual((DroneRenderer.fundamentalHz * 600).truncatingRemainder(dividingBy: 1), 0, accuracy: 1e-6)
    }
}

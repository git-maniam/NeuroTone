import XCTest
import AVFoundation
@testable import NeuroToneCore

final class VoiceChantTests: XCTestCase {
    private func sine(_ hz: Double, sec: Double, sr: Double = 48_000) -> [Float] {
        (0..<Int(sec * sr)).map { Float(0.5 * sin(2 * .pi * hz * Double($0) / sr)) }
    }

    func testStretchLengthensAndStaysFinite() {
        let x = sine(110, sec: 1)
        let y = VoiceChant.stretch(x, sampleRate: 48_000, factor: 8, windowSec: 0.4, seed: 1)
        XCTAssertEqual(Double(y.count) / 48_000, 8, accuracy: 1.0)
        XCTAssertTrue(y.allSatisfy { $0.isFinite })
        XCTAssertGreaterThan(y.map(abs).max()!, 0.01)
    }

    func testResampleLowersPitchAndLengthens() {
        let x = sine(200, sec: 1)
        let y = VoiceChant.resample(x, ratio: 0.5)
        XCTAssertEqual(Double(y.count), Double(x.count) * 2, accuracy: 10)
        var crossings = 0
        for i in 1..<y.count where y[i - 1] < 0 && y[i] >= 0 { crossings += 1 }
        XCTAssertEqual(Double(crossings) / (Double(y.count) / 48_000), 100, accuracy: 3)
    }

    func testReverbKeepsLengthAndIsFinite() {
        let x = sine(110, sec: 1)
        let y = VoiceChant.reverb(x, sampleRate: 48_000, wet: 0.3, seedOffset: 0)
        XCTAssertEqual(y.count, x.count)
        XCTAssertTrue(y.allSatisfy { $0.isFinite })
    }

    func testSeaAndDroneTogglesAreIndependentDefaults() async {
        await MainActor.run {
            let c = SessionController()
            XCTAssertTrue(c.seaEnabled)
            XCTAssertEqual(c.seaMix, SessionController.defaultSeaMix)
            c.seaMix = 5
            XCTAssertEqual(c.seaMix, 1)
            XCTAssertFalse(c.droneEnabled)
        }
    }

    func testStandaloneTrackIdsMatchRendererAndMasterNames() {
        XCTAssertEqual(StandaloneTrack.vedic.map(\.id), VedicRenderer.ids)
        XCTAssertEqual(Set(StandaloneTrack.all.map(\.id)).count, StandaloneTrack.all.count)
        XCTAssertEqual(StandaloneTrack.mozart.masterFileName, "mozart-k448.m4a")
    }
}

import XCTest
@testable import NeuroToneCore

final class VisualsTests: XCTestCase {
    func testNoFlashingEvenWithWorstCaseInput() {
        // Features and beat slam between extremes every frame; output must still change slowly.
        var m = ReactivityMapper(intensity: 1)
        let dt = 1.0 / 60
        var prev = m.step(features: AudioFeatures(), beatHz: 1, dt: dt)
        var maxDelta: Float = 0
        for i in 0..<3000 {
            let hi = i % 2 == 0
            let f = AudioFeatures(rms: hi ? 1 : 0, low: hi ? 1 : 0, mid: hi ? 0 : 1, high: 0)
            let p = m.step(features: f, beatHz: hi ? 40 : 0.5, dt: dt)
            maxDelta = max(maxDelta, abs(p.brightness - prev.brightness))
            XCTAssertTrue((0.85...1.0).contains(p.brightness))
            XCTAssertLessThan(abs(p.zoom - prev.zoom), 0.01)
            prev = p
        }
        XCTAssertLessThan(maxDelta, 0.005)
    }

    func testReactivityZeroKeepsBrightnessConstant() {
        var m = ReactivityMapper(intensity: 0)
        let a = m.step(features: AudioFeatures(rms: 1), beatHz: 10, dt: 0.016)
        let b = m.step(features: AudioFeatures(rms: 0), beatHz: 10, dt: 0.016)
        XCTAssertEqual(a.brightness, b.brightness)
    }

    func testFasterBeatDriftsFaster() {
        func rotation(beat: Double) -> Float {
            var m = ReactivityMapper(); var p = FractalParams()
            for _ in 0..<600 { p = m.step(features: AudioFeatures(), beatHz: beat, dt: 1.0 / 60) }
            return p.rotation
        }
        XCTAssertGreaterThan(rotation(beat: 25), rotation(beat: 2))
    }

    func testAnalyzerSeesSineAmplitudeAndBand() {
        let n = SpectrumAnalyzer.size
        let samples = (0..<n).map { Float(0.5 * sin(2 * .pi * 300 * Double($0) / 48_000)) }
        let f = SpectrumAnalyzer().analyze(samples, count: n)
        XCTAssertEqual(f.rms, 0.354, accuracy: 0.01)
        XCTAssertGreaterThan(f.mid, 0.8)   // 300 Hz is in the 250 Hz–2 kHz band
        XCTAssertEqual(f.low + f.mid + f.high, 1, accuracy: 1e-3)
    }

    func testPresetBeatProgression() {
        let focus = PresetLibrary.load().first { $0.id == "focus" }!
        XCTAssertEqual(focus.beatHz(atMasterTime: 0), 14, accuracy: 1e-9)
        XCTAssertEqual(focus.beatHz(atMasterTime: 150), 16, accuracy: 1e-9)
        XCTAssertEqual(focus.beatHz(atMasterTime: 500), 18, accuracy: 1e-9)
    }
}

import MetalKit
final class FractalRendererTests: XCTestCase {
    func testShaderCompilesAndPipelineBuilds() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "No Metal device")
        let view = MTKView(frame: CGRect(x: 0, y: 0, width: 64, height: 64))
        XCTAssertNotNil(FractalRenderer(view: view), "Metal shader failed to compile or pipeline failed")
    }
}

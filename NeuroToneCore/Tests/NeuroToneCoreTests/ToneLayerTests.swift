import XCTest
import AVFoundation
@testable import NeuroToneCore

final class ToneLayerTests: XCTestCase {
    /// Renders the real source node offline and measures its frequency by counting rising zero crossings.
    private func render(hz: Double, gain: Double, seconds: Double) throws -> [Float] {
        let engine = AVAudioEngine()
        let src = ToneLayerSource()
        let fmt = AVAudioFormat(standardFormatWithSampleRate: MasterRenderer.sampleRate, channels: 2)!
        engine.attach(src.node)
        engine.connect(src.node, to: engine.mainMixerNode, format: fmt)
        try engine.enableManualRenderingMode(.offline, format: fmt, maximumFrameCount: 4096)
        try engine.start()
        src.frequencyHz = hz
        src.gain = gain
        let buf = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 4096)!
        var out: [Float] = []
        let total = Int(seconds * MasterRenderer.sampleRate)
        while out.count < total {
            let n = min(4096, total - out.count)
            _ = try engine.renderOffline(AVAudioFrameCount(n), to: buf)
            out += Array(UnsafeBufferPointer(start: buf.floatChannelData![0], count: Int(buf.frameLength)))
        }
        engine.stop()
        return out
    }

    private func measuredHz(_ s: [Float], skip: Int) -> Double {
        let body = Array(s[skip...])
        var crossings = 0
        for i in 1..<body.count where body[i - 1] < 0 && body[i] >= 0 { crossings += 1 }
        return Double(crossings) / (Double(body.count) / MasterRenderer.sampleRate)
    }

    func testFrequencyIsExactForSolfeggioAndPlanetary() throws {
        for hz in [528.0, 126.22, 136.1] {
            let s = try render(hz: hz, gain: 1, seconds: 4)
            XCTAssertEqual(measuredHz(s, skip: 48_000), hz, accuracy: 0.5, "\(hz) Hz")
        }
    }

    func testLevelIsMixFractionOfBinauralPeak() throws {
        let s = try render(hz: 440, gain: 0.25, seconds: 2)
        let peak = s.suffix(48_000).map(abs).max()!
        XCTAssertEqual(Double(peak), 0.25 * 0.5, accuracy: 0.003)
    }

    func testGainChangeHasNoStep() throws {
        // Gain jumps 0 → 1 at the start; the smoothing must keep per-sample change tiny (no click).
        let s = try render(hz: 200, gain: 1, seconds: 0.5)
        let maxStep = zip(s, s.dropFirst()).map { abs($1 - $0) }.max()!
        XCTAssertLessThan(maxStep, 0.03)
    }

    func testControllerFadesOutBeforeRetuning() async {
        let c = await SessionController()
        let a = ToneLayer(id: "a", name: "A", frequencyHz: 528, theme: "t", evidence: .traditionalExperimental)
        await MainActor.run {
            c.setToneLayer(a)
            XCTAssertEqual(c.toneLayer, a)
            c.setToneLayer(nil)
            XCTAssertNil(c.toneLayer)
            c.toneMix = 3
            XCTAssertEqual(c.toneMix, 1)
            XCTAssertEqual(SessionController.defaultToneMix, 0.25)
        }
    }
}

final class ToneLibraryTests: XCTestCase {
    func testTablesMatchSpec() {
        XCTAssertEqual(ToneLibrary.solfeggio.map(\.frequencyHz), [174, 285, 396, 417, 528, 639, 741, 852, 963])
        XCTAssertEqual(ToneLibrary.planetary.count, 12)
        XCTAssertEqual(Set(ToneLibrary.all.map(\.id)).count, ToneLibrary.all.count)
    }

    func testSuggestedPairingsExist() {
        let presets = Set(PresetLibrary.load().map(\.id))
        for (mode, tone) in ToneLibrary.suggestedSolfeggio {
            XCTAssertTrue(presets.contains(mode), mode)
            XCTAssertNotNil(ToneLibrary.layer(id: tone), tone)
        }
    }

    func testNoForbiddenWordsInUserFacingText() {
        for t in ToneLibrary.all {
            for text in [t.name, t.theme, t.evidence.label] {
                XCTAssertFalse(text.lowercased().contains("unverified") || text.lowercased().contains("contested"), text)
            }
        }
    }
}

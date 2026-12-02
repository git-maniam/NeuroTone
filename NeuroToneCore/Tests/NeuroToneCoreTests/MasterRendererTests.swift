import XCTest
import AVFoundation
@testable import NeuroToneCore

final class MasterRendererTests: XCTestCase {
    /// Zero-crossing frequency estimate over a frame window (sub-sample interpolated).
    func frequency(_ track: ChannelTrack, startSec: Double, lengthSec: Double) -> Double {
        let sr = MasterRenderer.sampleRate
        let n = Int(lengthSec * sr), start = Int(startSec * sr)
        var l = [Float](repeating: 0, count: n), r = l
        MasterRenderer.fill((track, track), start: start, count: n, left: &l, right: &r)
        var crossings: [Double] = []
        for i in 1..<n where l[i - 1] < 0 && l[i] >= 0 {
            crossings.append(Double(i - 1) + Double(-l[i - 1]) / Double(l[i] - l[i - 1]))
        }
        return Double(crossings.count - 1) / ((crossings.last! - crossings.first!) / sr)
    }

    func testFixedBeatFrequenciesAndDifference() {
        let spec = ToneSpec(carrierHz: 300, beatStartHz: 10, beatTargetHz: 10, progressionSec: 0)
        let t = MasterRenderer.tracks(for: spec)
        XCTAssertEqual(frequency(t.left, startSec: 100, lengthSec: 10), 295, accuracy: 0.1)
        XCTAssertEqual(frequency(t.right, startSec: 100, lengthSec: 10), 305, accuracy: 0.1)
    }

    func testAllPresetsHitTargetBeatAtStartAndEnd() throws {
        let presets = PresetLibrary.load()
        XCTAssertEqual(presets.count, 11)
        for p in presets {
            let t = MasterRenderer.tracks(for: p.toneSpec)
            let startBeat = frequency(t.right, startSec: 0, lengthSec: 2) - frequency(t.left, startSec: 0, lengthSec: 2)
            let endBeat = frequency(t.right, startSec: 590, lengthSec: 10) - frequency(t.left, startSec: 590, lengthSec: 10)
            XCTAssertEqual(startBeat, p.beatStartHz, accuracy: 0.1, p.id)
            XCTAssertEqual(endBeat, p.beatTargetHz, accuracy: 0.1, p.id)
        }
    }

    func testLoopSeamPhaseAligned() {
        for p in PresetLibrary.load() {
            let t = MasterRenderer.tracks(for: p.toneSpec)
            for track in [t.left, t.right] {
                let endPhase = track.phase(at: MasterRenderer.masterDurationSec)
                XCTAssertEqual(endPhase, endPhase.rounded(), accuracy: 1e-6, "\(p.id) seam phase")
            }
        }
    }

    func testChannelsAreIndependent() {
        let spec = ToneSpec(carrierHz: 200, beatStartHz: 8, beatTargetHz: 8, progressionSec: 0)
        var l = [Float](repeating: 0, count: 4800), r = l
        MasterRenderer.fill(MasterRenderer.tracks(for: spec), start: 1000, count: 4800, left: &l, right: &r)
        XCTAssertNotEqual(l, r)
    }

    func testRenderedFileIsLossless24BitStereo48k() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nt-test-\(UUID()).m4a")
        defer { try? FileManager.default.removeItem(at: url) }
        let spec = ToneSpec(carrierHz: 300, beatStartHz: 10, beatTargetHz: 10, progressionSec: 0)
        try MasterRenderer.render(spec: spec, durationSec: 5, to: url)
        let file = try AVAudioFile(forReading: url)
        let asbd = file.fileFormat.streamDescription.pointee
        XCTAssertEqual(asbd.mFormatID, kAudioFormatAppleLossless)
        XCTAssertEqual(file.fileFormat.sampleRate, 48_000)
        XCTAssertEqual(file.fileFormat.channelCount, 2)
        XCTAssertEqual(asbd.mFormatFlags, UInt32(kAppleLosslessFormatFlag_24BitSourceData))
        XCTAssertEqual(file.length, 5 * 48_000)
    }
}

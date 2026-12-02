import XCTest
@testable import NeuroToneCore

final class SessionAndModelTests: XCTestCase {
    func testLoopCountsRoundUpToWholeMasters() {
        XCTAssertEqual(SessionPlan(duration: .thirtyMinutes, fadeInSec: 0, fadeOutSec: 0).loopCount, 3)
        XCTAssertEqual(SessionPlan(duration: .twoHours, fadeInSec: 0, fadeOutSec: 0).loopCount, 12)
        XCTAssertNil(SessionPlan(duration: .infinite, fadeInSec: 0, fadeOutSec: 0).loopCount)
        let odd = SessionPlan(duration: .thirtyMinutes, masterSec: 700, fadeInSec: 0, fadeOutSec: 0)
        XCTAssertEqual(odd.loopCount, 3)           // 1800/700 → 2.57 → 3
        XCTAssertEqual(odd.totalSec, 2100)
    }

    func testEnvelopeFadesInAndOutWithoutClicks() {
        let p = SessionPlan(duration: .thirtyMinutes, fadeInSec: 10, fadeOutSec: 20)
        XCTAssertEqual(p.envelope(at: 0), 0, accuracy: 1e-9)
        XCTAssertEqual(p.envelope(at: 10), 1, accuracy: 1e-9)
        XCTAssertEqual(p.envelope(at: 900), 1, accuracy: 1e-9)
        XCTAssertEqual(p.envelope(at: 1800), 0, accuracy: 1e-9)
        var prev = p.envelope(at: 1780)
        for i in 1...2000 {   // monotonic, tiny steps over the fade-out
            let g = p.envelope(at: 1780 + Double(i) * 0.01)
            XCTAssertLessThanOrEqual(g, prev + 1e-12); XCTAssertLessThan(prev - g, 0.01)
            prev = g
        }
        XCTAssertTrue(p.isFinished(at: 1800))
        XCTAssertFalse(SessionPlan(duration: .infinite, fadeInSec: 0, fadeOutSec: 0).isFinished(at: 1e9))
    }

    func testPresetsLoadWithMetadata() {
        let presets = PresetLibrary.load()
        XCTAssertEqual(Set(presets.map(\.id)), ["sleep", "deep-relaxation", "focus", "cheerfulness", "energy", "power-nap", "meditation", "creativity", "calm-alertness", "anxiety-relief", "memory-consolidation"])
        for p in presets {
            XCTAssertFalse(p.rationale.isEmpty)
            XCTAssertEqual(p.masterAudioAsset.durationSec, 600)
            XCTAssertGreaterThanOrEqual(p.masterAudioAsset.sampleRateHz, 48_000)
            XCTAssertGreaterThanOrEqual(p.masterAudioAsset.bitDepth, 24)
            XCTAssertTrue(PresetLibrary.categoryOrder.contains(p.category))
        }
    }

    func testEvidenceLabelsAreDistinctAndAvoidBannedWords() {
        let labels = EvidenceBasis.allCases.map(\.label)
        XCTAssertEqual(Set(labels).count, labels.count)
        for l in labels {
            XCTAssertFalse(l.lowercased().contains("unverified"))
            XCTAssertFalse(l.lowercased().contains("contested"))
        }
    }

    func testSettingsPersistAcrossInstances() {
        let suite = UserDefaults(suiteName: "nt-test-\(UUID())")!
        let a = SettingsStore(defaults: suite)
        a.volume = 0.42; a.theme = .light; a.loopDuration = .twoHours; a.toggleFavorite("focus"); a.noteUsed("sleep")
        let b = SettingsStore(defaults: suite)
        XCTAssertEqual(b.volume, 0.42); XCTAssertEqual(b.theme, .light)
        XCTAssertEqual(b.loopDuration, .twoHours); XCTAssertEqual(b.favorites, ["focus"])
        XCTAssertEqual(b.recents, ["sleep"])
    }

    func testExperimentalExplainerFlagPersists() {
        let suite = UserDefaults(suiteName: "nt-test-\(UUID())")!
        let a = SettingsStore(defaults: suite)
        XCTAssertFalse(a.experimentalExplainerAccepted)
        a.experimentalExplainerAccepted = true
        XCTAssertTrue(SettingsStore(defaults: suite).experimentalExplainerAccepted)
    }

    func testPowerNapIsFixedLengthWithSoftWakeSwell() {
        let nap = PresetLibrary.load().first { $0.id == "power-nap" }!
        XCTAssertEqual(nap.fixedSessionSec, 1200); XCTAssertEqual(nap.endStyle, .wakeSwell)
        let p = SessionPlan(duration: .twoHours, fadeInSec: nap.fadeInSec, fadeOutSec: nap.fadeOutSec,
                            fixedSeconds: nap.fixedSessionSec, endStyle: .wakeSwell)
        XCTAssertEqual(p.totalSec, 1200)                       // fixed length wins over the picker
        XCTAssertEqual(p.envelope(at: 600), 0.7, accuracy: 1e-9)   // quiet body
        XCTAssertGreaterThan(p.envelope(at: 1190), 0.95)           // swell has risen
        XCTAssertEqual(p.envelope(at: 1200), 0, accuracy: 1e-9)
        var prev = p.envelope(at: 1150); var maxStep = 0.0; var peak = prev
        for i in 1...5000 {                                        // 50 s tail, 10 ms steps
            let g = p.envelope(at: 1150 + Double(i) * 0.01)
            maxStep = max(maxStep, abs(g - prev)); peak = max(peak, g); prev = g
        }
        XCTAssertLessThan(maxStep, 0.01)       // no jumps
        XCTAssertLessThanOrEqual(peak, 1.0)    // never above the user's volume
    }

    func testMemoryProgressionAndDefaults() {
        let m = PresetLibrary.load().first { $0.id == "memory-consolidation" }!
        XCTAssertEqual(m.beatHz(atMasterTime: 0), 10); XCTAssertEqual(m.beatHz(atMasterTime: 300), 6)
    }
}

import XCTest
@testable import NeuroToneCore

@MainActor
final class SessionControllerTests: XCTestCase {
    func testSettingVolumeAndDroneMixDoesNotRecurseAndClamps() {
        let s = SessionController(volume: 0.7)
        var volumes: [Double] = [], drones: [(Bool, Double)] = []
        s.onVolumeChange = { volumes.append($0) }
        s.onDroneChange = { drones.append(($0, $1)) }

        s.volume = 0.3;  XCTAssertEqual(s.volume, 0.3)
        s.volume = 5;    XCTAssertEqual(s.volume, 1)       // clamped without recursing
        s.volume = -2;   XCTAssertEqual(s.volume, 0)
        s.droneMix = 9;  XCTAssertEqual(s.droneMix, 1)
        s.setDrone(enabled: true)
        XCTAssertTrue(s.droneEnabled)
        XCTAssertEqual(volumes.last, 0)
        XCTAssertEqual(drones.last?.0, true)
    }

    func testConfigureDroneAtLaunchDoesNotCrash() {   // regression: AppModel.init crashed here
        let s = SessionController()
        s.configureDrone(enabled: false, mix: 0.4)
        XCTAssertFalse(s.droneEnabled); XCTAssertEqual(s.droneMix, 0.4)
        XCTAssertEqual(s.state, .idle)
    }
}

final class WindowClosePolicyTests: XCTestCase {   // BUG-001
    func testPolicy() {
        XCTAssertEqual(WindowClosePolicy.decide(sessionActive: false, stopOnClose: false), .closeNow)
        XCTAssertEqual(WindowClosePolicy.decide(sessionActive: false, stopOnClose: true), .closeNow)
        XCTAssertEqual(WindowClosePolicy.decide(sessionActive: true, stopOnClose: false), .askUser)
        XCTAssertEqual(WindowClosePolicy.decide(sessionActive: true, stopOnClose: true), .stopThenClose)
    }

    @MainActor func testShutdownAndStopAndWaitLeaveControllerIdle() async {
        let s = SessionController()
        s.shutdown(); XCTAssertEqual(s.state, .idle)
        await s.stopAndWait(); XCTAssertEqual(s.state, .idle)
    }

    func testStopOnWindowCloseDefaultsToAskAndPersists() {
        let suite = UserDefaults(suiteName: "nt-test-\(UUID())")!
        let a = SettingsStore(defaults: suite)
        XCTAssertFalse(a.stopOnWindowClose)
        a.stopOnWindowClose = true
        XCTAssertTrue(SettingsStore(defaults: suite).stopOnWindowClose)
    }
}

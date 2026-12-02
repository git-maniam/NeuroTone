import Foundation

/// What to do when the main window is closed (BUG-001). Pure so it can be tested.
public enum WindowClosePolicy: Equatable, Sendable {
    case closeNow          // nothing playing
    case askUser           // playing: offer "keep playing in the menu bar" or stop
    case stopThenClose     // playing, and the user opted to always stop on close

    public static func decide(sessionActive: Bool, stopOnClose: Bool) -> WindowClosePolicy {
        guard sessionActive else { return .closeNow }
        return stopOnClose ? .stopThenClose : .askUser
    }
}

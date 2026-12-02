import AppKit
import SwiftUI
import NeuroToneCore

/// Guarantees audio never outlives the app (BUG-001): Quit always stops playback first.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var session: SessionController?

    // The menu bar item keeps the app alive after the window closes; Quit is explicit.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let session = Self.session, session.state != .idle else { return .terminateNow }
        Task { @MainActor in
            await session.stopAndWait()
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) { Self.session?.shutdown() }
}

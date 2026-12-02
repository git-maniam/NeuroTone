import SwiftUI
import AppKit

/// Intercepts the main window's close so a playing session can't be orphaned silently (BUG-001).
/// Wraps the existing window delegate and forwards everything except `windowShouldClose`.
struct WindowCloseGuard: NSViewRepresentable {
    let shouldClose: @MainActor () -> Bool

    func makeCoordinator() -> Proxy { Proxy() }

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async { attach(v, context.coordinator) }
        return v
    }

    func updateNSView(_ v: NSView, context: Context) {
        context.coordinator.decide = shouldClose
        DispatchQueue.main.async { attach(v, context.coordinator) }
    }

    private func attach(_ view: NSView, _ proxy: Proxy) {
        guard let window = view.window, window.delegate !== proxy else { return }
        proxy.original = window.delegate
        proxy.decide = shouldClose
        window.delegate = proxy
    }

    final class Proxy: NSObject, NSWindowDelegate {
        weak var original: NSWindowDelegate?
        var decide: @MainActor () -> Bool = { true }

        override func responds(to aSelector: Selector!) -> Bool {
            super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
        }
        override func forwardingTarget(for aSelector: Selector!) -> Any? {
            if let o = original, o.responds(to: aSelector) { return o }
            return super.forwardingTarget(for: aSelector)
        }
        func windowShouldClose(_ sender: NSWindow) -> Bool {
            MainActor.assumeIsolated { decide() }
        }
    }
}

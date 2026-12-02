import SwiftUI
import NeuroToneCore

/// One-time explainer shown before the first experimental selection is applied.
struct ExperimentalExplainerView: View {
    var onAccept: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("About Experimental items").font(.title2.bold())
            Text("Items in this category are labelled Experimental because there is a lack of conclusive scientific proof for them. They fall into three groups:")
            VStack(alignment: .leading, spacing: 8) {
                Text("Traditional or wellness claims: Solfeggio tones and Vedic sounds come from tradition and practice. The benefits attributed to them are not established by research.")
                Text("Findings that did not robustly replicate: the Mozart effect was a real result in one early study, but later work found it weak and often overstated.")
                Text("Math-based items with unproven meaning: planetary tones are computed from orbital cycles. The arithmetic is real, but nothing shows those pitches affect mind or body.")
            }.foregroundStyle(.secondary)
            Text("You may still enjoy them. Treat them as listening experiences, not treatment, and never as a substitute for medical care.")
            HStack {
                Spacer()
                Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction)
                Button("I understand", action: onAccept).keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding(24).frame(width: 520)
    }
}

/// Gates tone selection behind the one-time explainer.
struct ExperimentalGate<Item>: ViewModifier {
    @EnvironmentObject var settings: SettingsStore
    @Binding var pending: Item?
    var apply: (Item) -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            ExperimentalExplainerView(
                onAccept: {
                    settings.experimentalExplainerAccepted = true
                    if let t = pending { apply(t) }
                    pending = nil
                },
                onCancel: { pending = nil })
        }
    }
}

extension View {
    func experimentalGate<Item>(pending: Binding<Item?>, apply: @escaping (Item) -> Void) -> some View {
        modifier(ExperimentalGate(pending: pending, apply: apply))
    }
}

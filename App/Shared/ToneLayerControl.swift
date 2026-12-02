import SwiftUI
import NeuroToneCore

/// Optional steady-pitch layer under any binaural mode. Everything here is the "Experimental" category.
struct ToneLayerControl: View {
    @EnvironmentObject var session: SessionController
    @EnvironmentObject var settings: SettingsStore
    var suggestedId: String?
    @State private var pending: ToneLayer?

    private func choose(_ t: ToneLayer?) {
        if let t, !settings.experimentalExplainerAccepted { pending = t } else { session.setToneLayer(t) }
    }

    private var selection: Binding<String> {
        Binding(get: { session.toneLayer?.id ?? "" },
                set: { choose(ToneLibrary.layer(id: $0)) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ExperimentalHeader()
            Picker("Tone layer", selection: selection) {
                Text("None").tag("")
                Section("Solfeggio Boost (Traditional / Experimental)") {
                    ForEach(ToneLibrary.solfeggio) { Text($0.name).tag($0.id) }
                }
                Section("Planetary Frequency (Math-Based, Experimental Meaning)") {
                    ForEach(ToneLibrary.planetary) { Text("\($0.name) · \($0.hzLabel)").tag($0.id) }
                }
            }
            if let t = session.toneLayer {
                HStack { Text(t.hzLabel).font(.caption.bold()); EvidenceBadge(basis: t.evidence) }
                Text(t.theme + " This association comes from tradition, not research.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text("Level").font(.caption).foregroundStyle(.secondary)
                    Slider(value: $session.toneMix, in: 0...1).accessibilityLabel("Tone layer level")
                }
            } else if let s = suggestedId, let t = ToneLibrary.layer(id: s) {
                Button("Try suggested: \(t.name)") { choose(t) }.buttonStyle(.link).font(.caption)
            }
        }
        .experimentalGate(pending: $pending) { session.setToneLayer($0) }
    }
}

import SwiftUI
import NeuroToneCore

struct DisclaimerView: View {
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    var requiresAcceptance = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Before you begin").font(.title2.bold())
            Text("Binaural beats are not a medical treatment. NeuroTone does not diagnose or treat any condition. If you have epilepsy, a seizure disorder, or a similar condition, consult a doctor before use. Some audio entrainment techniques are contraindicated for photosensitive or audio-sensitive epilepsy.")
            Text("Use stereo headphones: binaural beats do not work over speakers or mono output.")
                .foregroundStyle(.secondary)
            Text("Everything grouped under “Lack of Conclusive Scientific Proof” (Solfeggio frequencies, the Mozart K.448 session, planetary tones and Vedic sounds, arriving in a later release) is offered as an experimental traditional, wellness, astrological or devotional feature, or as a scientific finding that has not robustly replicated. It is distinct from the binaural beat science used elsewhere in the app.")
                .foregroundStyle(.orange)
            HStack {
                Spacer()
                Button(requiresAcceptance ? "I understand" : "Close") {
                    if requiresAcceptance { settings.disclaimerAccepted = true }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding(24).frame(width: 520)
    }
}

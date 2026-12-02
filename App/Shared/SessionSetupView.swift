import SwiftUI
import NeuroToneCore

struct SessionSetupView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var route: OutputRouteMonitor
    @EnvironmentObject var session: SessionController
    @Environment(\.dismiss) private var dismiss
    let preset: BinauralPreset
    @State private var duration: LoopDuration = .oneHour

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(preset.name).font(.title2.bold())
                Spacer()
                Text(preset.band.displayName).padding(.horizontal, 10).padding(.vertical, 3)
                    .background(Capsule().fill(Color.accentColor.opacity(0.2)))
            }
            Text("Beat \(preset.beatLabel) · Carrier \(Int(preset.carrierFrequencyHz)) Hz").foregroundStyle(.secondary)
            Text(preset.rationale).font(.callout)

            if let fixed = preset.fixedSessionSec {
                Text("Fixed length: \(Int(fixed / 60)) min" + (preset.endStyle == .wakeSwell ? ", ending with a gentle wake-up swell" : ""))
                    .font(.callout)
            } else {
                Picker("Duration", selection: $duration) {
                    ForEach(LoopDuration.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Sessions are built from a seamless 10-minute lossless master and end on a loop boundary.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            DroneControl()
            Divider()
            ToneLayerControl(suggestedId: ToneLibrary.suggestedSolfeggio[preset.id])

            if model.settings.showHeadphoneWarning && !route.likelyHeadphones { HeadphoneBanner { } }

            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button { model.start(preset, duration: duration) } label: { Label("Start Session", systemImage: "play.fill") }
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding(22).frame(width: 480)
        .onAppear { duration = preset.defaultLoopDuration }
    }
}

import SwiftUI
import NeuroToneCore

struct TransportControls: View {
    @EnvironmentObject var session: SessionController

    var body: some View {
        HStack(spacing: 18) {
            Button { session.stop() } label: { Image(systemName: "stop.fill") }.accessibilityLabel("Stop")
            Button { session.togglePlayPause() } label: {
                Image(systemName: session.state == .playing ? "pause.fill" : "play.fill")
            }
            .accessibilityLabel(session.state == .playing ? "Pause" : "Play")
            .keyboardShortcut(.space, modifiers: [])
            Divider().frame(height: 18)
            Button { session.volumeStep(-0.05) } label: { Image(systemName: "speaker.minus.fill") }.accessibilityLabel("Volume down")
            Slider(value: $session.volume, in: 0...1).frame(width: 140).accessibilityLabel("Volume")
            Button { session.volumeStep(0.05) } label: { Image(systemName: "speaker.plus.fill") }.accessibilityLabel("Volume up")
        }
        .buttonStyle(.borderless).font(.title3)
    }
}

struct SessionProgress: View {
    @EnvironmentObject var session: SessionController
    var body: some View {
        HStack {
            Text(formatTime(session.elapsed)).monospacedDigit()
            if let total = session.totalSec {
                ProgressView(value: min(session.elapsed, total), total: total)
                Text(formatTime(total)).monospacedDigit()
            } else {
                ProgressView().progressViewStyle(.linear)   // infinite session
                Text("∞")
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Session progress")
        .accessibilityValue("\(formatTime(session.elapsed)) elapsed")
    }
}

struct NowPlayingView: View {
    @EnvironmentObject var session: SessionController
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            if let p = session.preset {
                Text(p.name.uppercased()).font(.title2.weight(.semibold)).tracking(1.5)
                Text("\(p.band.displayName) · \(p.beatLabel) · carrier \(Int(p.carrierFrequencyHz)) Hz").foregroundStyle(.secondary)
            }
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(colors: [.indigo.opacity(0.5), .purple.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(maxWidth: 520, minHeight: 160, maxHeight: 200)
                VStack {
                    switch session.state {
                    case .preparing:
                        ProgressView(value: session.preparingProgress) { Text("Preparing lossless master…") }.frame(width: 260)
                    case .paused: Image(systemName: "pause.circle").font(.system(size: 44))
                    default: Image(systemName: "waveform").font(.system(size: 44))
                    }
                }.foregroundStyle(.white.opacity(0.85))
            }
            SessionProgress().frame(maxWidth: 520)
            TransportControls()
            Text("Fractal visualization arrives in the next milestone.").font(.caption).foregroundStyle(.tertiary)
            Spacer()
        }
        .padding(30)
        .onChange(of: session.state) { s in if s == .idle { model.sidebar = .all } }
    }
}

struct MiniPlayerView: View {
    @EnvironmentObject var session: SessionController
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 14) {
            Button { model.sidebar = .nowPlaying } label: {
                Text(session.preset?.name ?? "").font(.headline)
            }.buttonStyle(.plain)
            SessionProgress()
            TransportControls()
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
    }
}

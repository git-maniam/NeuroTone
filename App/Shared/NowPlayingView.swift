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
        if session.state == .idle {
            Text("Nothing is playing. Pick a mode from the library to start.")
                .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // Scrollable: when this page was taller than the window it stretched the whole split view,
            // pushing the sidebar rows far above the visible area (the "blank left panel" bug).
            ScrollView { content.frame(maxWidth: .infinity) }
        }
    }

    private var content: some View {
        VStack(spacing: 20) {
            Spacer()
            if let t = session.standalone {
                Text(t.name.uppercased()).font(.title2.weight(.semibold)).tracking(1.5)
                Text(t.subtitle).foregroundStyle(.secondary)
                EvidenceBadge(basis: t.evidence)
                Text(t.detail).font(.callout).multilineTextAlignment(.center).frame(maxWidth: 520)
            } else if let p = session.preset {
                Text(p.name.uppercased()).font(.title2.weight(.semibold)).tracking(1.5)
                Text("\(p.band.displayName) · \(p.beatLabel) · carrier \(Int(p.carrierFrequencyHz)) Hz").foregroundStyle(.secondary)
            }
            ZStack {
                VisualizerView(fps: 30)
                    .frame(maxWidth: 520, minHeight: 180, maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .onTapGesture { model.enterFractal() }
                    .accessibilityLabel("Fractal visualization. Activate to enter full screen.")
                VStack {
                    switch session.state {
                    case .preparing:
                        ProgressView(value: session.preparingProgress) { Text("Preparing lossless master…") }.frame(width: 260)
                    case .paused: Image(systemName: "pause.circle").font(.system(size: 44))
                    default: Image(systemName: "waveform").font(.system(size: 44))
                    }
                }.foregroundStyle(.white.opacity(0.85)).shadow(radius: 4)
            }
            SessionProgress().frame(maxWidth: 520)
            TransportControls()
            if session.standalone == nil {
                DroneControl().frame(maxWidth: 520)
                ToneLayerControl().frame(maxWidth: 520)
            } else {
                SeaControl().frame(maxWidth: 520)
            }
            Button { model.enterFractal() } label: { Label("Full Screen", systemImage: "arrow.up.left.and.arrow.down.right") }
                .keyboardShortcut("f", modifiers: [.command, .control])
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
                Text(session.title).font(.headline)
            }.buttonStyle(.plain)
            SessionProgress()
            TransportControls()
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
    }
}

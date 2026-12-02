import SwiftUI
import MetalKit
import NeuroToneCore

/// MTKView host. Visual load stays on the GPU/display-link path, never on the audio engine.
struct FractalView: NSViewRepresentable {
    @EnvironmentObject var session: SessionController
    @EnvironmentObject var settings: SettingsStore
    var fps = 60

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero)
        context.coordinator.renderer = FractalRenderer(view: view)
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        view.preferredFramesPerSecond = fps
        guard let r = context.coordinator.renderer else { return }
        r.palette = settings.fractalPalette
        r.reactivity = settings.fractalReactivity
        let session = session
        r.source = { [session] in (session.features.get(), session.beatForRender.get()) }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var renderer: FractalRenderer? }
}

/// Fractal (or a plain dark screen when disabled in Settings).
struct VisualizerView: View {
    @EnvironmentObject var settings: SettingsStore
    var fps = 60
    var body: some View {
        if settings.fractalsEnabled { FractalView(fps: fps) } else { Color(white: 0.04) }
    }
}

/// Full-screen stage: fractal with controls that auto-hide after 3 s of inactivity.
struct FractalStageView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var session: SessionController
    @State private var overlayVisible = true
    @State private var hideTask: Task<Void, Never>?
    @State private var monitor: Any?

    var body: some View {
        ZStack(alignment: .bottom) {
            VisualizerView().ignoresSafeArea()
            if overlayVisible {
                VStack(spacing: 8) {
                    HStack {
                        Text(session.preset?.name ?? "").font(.headline)
                        Spacer()
                        Button { model.exitFractal() } label: { Label("Exit", systemImage: "arrow.down.right.and.arrow.up.left") }
                            .keyboardShortcut(.cancelAction)
                    }
                    SessionProgress()
                    TransportControls()
                }
                .padding(14).frame(maxWidth: 640)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding(.bottom, 28)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: overlayVisible)
        .onAppear {
            poke()
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .keyDown, .leftMouseDown]) { e in
                poke(); return e
            }
        }
        .onDisappear {
            if let monitor { NSEvent.removeMonitor(monitor) }
            hideTask?.cancel()
        }
        .onExitCommand { model.exitFractal() }
    }

    private func poke() {
        overlayVisible = true
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled { overlayVisible = false; NSCursor.setHiddenUntilMouseMoves(true) }
        }
    }
}

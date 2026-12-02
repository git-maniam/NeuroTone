import SwiftUI
import NeuroToneCore

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var session: SessionController
    @EnvironmentObject var route: OutputRouteMonitor
    @State private var bannerDismissed = false

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } detail: {
            VStack(spacing: 0) {
                if settings.showHeadphoneWarning && !route.likelyHeadphones && !bannerDismissed {
                    HeadphoneBanner { bannerDismissed = true }
                }
                Group {
                    if model.sidebar == .nowPlaying { NowPlayingView() } else { LibraryView() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if session.state != .idle && model.sidebar != .nowPlaying { MiniPlayerView() }
            }
        }
        .background(WindowCloseGuard { confirmClose() })
        .overlay { if model.fractalFullScreen { FractalStageView().background(Color.black) } }
        .sheet(item: $model.setupPreset) { preset in
            SessionSetupView(preset: preset).environmentObject(model)
        }
        .sheet(isPresented: .constant(!settings.disclaimerAccepted)) {
            DisclaimerView().interactiveDismissDisabled()
        }
        .alert("NeuroTone", isPresented: Binding(get: { session.alert != nil }, set: { if !$0 { session.alert = nil } })) {
            Button("OK") { session.alert = nil }
        } message: { Text(session.alert ?? "") }
    }
}

extension RootView {
    /// BUG-001: closing the window must not silently leave audio playing.
    @MainActor func confirmClose() -> Bool {
        switch WindowClosePolicy.decide(sessionActive: session.state != .idle, stopOnClose: settings.stopOnWindowClose) {
        case .closeNow: return true
        case .stopThenClose: session.stop(); return true
        case .askUser:
            let alert = NSAlert()
            alert.messageText = "NeuroTone is still playing"
            alert.informativeText = "Keep playing in the menu bar, or stop the session and close?"
            alert.addButton(withTitle: "Keep Playing")
            alert.addButton(withTitle: "Stop & Close")
            alert.addButton(withTitle: "Cancel")
            switch alert.runModal() {
            case .alertFirstButtonReturn: return true
            case .alertSecondButtonReturn: session.stop(); return true
            default: return false
            }
        }
    }
}

struct SidebarView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var session: SessionController

    var body: some View {
        List(selection: $model.sidebar) {
            if session.state != .idle {
                Label("Now Playing", systemImage: "waveform").tag(SidebarItem.nowPlaying)
            }
            Section("Library") {
                Label("All Modes", systemImage: "square.grid.2x2").tag(SidebarItem.all)
                Label("Favorites", systemImage: "star").tag(SidebarItem.favorites)
                Label("Recent", systemImage: "clock").tag(SidebarItem.recent)
            }
            Section("Modes") {
                ForEach(PresetLibrary.categoryOrder, id: \.self) { c in
                    Label(c, systemImage: icon(c)).tag(SidebarItem.category(c))
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func icon(_ c: String) -> String {
        switch c { case "Rest": return "moon.zzz"; case "Mind": return "brain.head.profile"; default: return "bolt" }
    }
}

struct HeadphoneBanner: View {
    var dismiss: () -> Void
    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
            Text("Headphones not detected. Binaural beats need stereo headphones to work.")
            Spacer()
            Button("Dismiss", action: dismiss).buttonStyle(.link)
        }
        .font(.callout).padding(10)
        .background(Color.orange.opacity(0.18))
        .foregroundStyle(.orange)
        .accessibilityElement(children: .combine)
    }
}

struct LibraryView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: SettingsStore

    var body: some View {
        let items = model.presets(for: model.sidebar)
        ScrollView {
            if items.isEmpty {
                Text("Nothing here yet.").foregroundStyle(.secondary).padding(40)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                    ForEach(items) { p in PresetCard(preset: p) }
                }.padding(20)
            }
        }
        .navigationTitle(title)
    }

    private var title: String {
        switch model.sidebar {
        case .favorites: return "Favorites"
        case .recent: return "Recent"
        case .category(let c): return c
        default: return "NeuroTone"
        }
    }
}

struct PresetCard: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: SettingsStore
    let preset: BinauralPreset

    var body: some View {
        Button { model.setupPreset = preset } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(preset.name).font(.headline)
                    Spacer()
                    Button { settings.toggleFavorite(preset.id) } label: {
                        Image(systemName: settings.favorites.contains(preset.id) ? "star.fill" : "star")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(settings.favorites.contains(preset.id) ? "Remove from favorites" : "Add to favorites")
                }
                Text("\(preset.band.displayName) · \(preset.beatLabel)").font(.subheadline).foregroundStyle(.secondary)
                Text(preset.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(preset.name), \(preset.band.displayName), \(preset.beatLabel)")
    }
}

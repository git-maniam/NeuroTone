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
                    if model.sidebar == .nowPlaying { NowPlayingView() }
                    else if model.sidebar == .experimental { ExperimentalLibraryView() }
                    else { LibraryView() }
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
        .sheet(item: $model.setupTrack) { track in
            StandaloneSetupView(track: track).environmentObject(model)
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

    var body: some View {
        // The Now Playing row is always present: inserting it while it is already selected
        // (start() selects it before the session leaves idle) left the sidebar drawing blank.
        List(selection: $model.sidebar) {
            Label("Now Playing", systemImage: "waveform").tag(SidebarItem.nowPlaying)
            Section("Library") {
                Label("All Modes", systemImage: "square.grid.2x2").tag(SidebarItem.all)
                Label("Favorites", systemImage: "star").tag(SidebarItem.favorites)
                Label("Recent", systemImage: "clock").tag(SidebarItem.recent)
            }
            Section {
                Label("Experimental", systemImage: "exclamationmark.triangle").tag(SidebarItem.experimental)
                    .help("Lack of Conclusive Scientific Proof")
            } header: { Text("Lack of Conclusive Scientific Proof") }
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

struct ExperimentalLibraryView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var session: SessionController
    @State var pending: ToneLayer?
    @State var pendingTrack: StandaloneTrack?

    func select(_ t: ToneLayer) {
        if settings.experimentalExplainerAccepted { apply(t) } else { pending = t }
    }

    /// Applies the tone, then opens setup so the user picks the binaural mode to sit under it.
    private func apply(_ t: ToneLayer) {
        session.setToneLayer(t)
        let suggested = ToneLibrary.suggestedSolfeggio.first { $0.value == t.id }?.key
        model.setupPreset = model.presets.first { $0.id == suggested } ?? model.presets.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Lack of Conclusive Scientific Proof").font(.title3.bold())
                    .help("Lack of Conclusive Scientific Proof")
                ExperimentalHeader()
                group("Solfeggio", ToneLibrary.solfeggio)
                group("Planetary", ToneLibrary.planetary)
                trackGroup("Mozart K.448", [StandaloneTrack.mozart])
                trackGroup("Vedic sounds", StandaloneTrack.vedic)
            }.padding(20)
        }
        .navigationTitle("Experimental")
        .experimentalGate(pending: $pending) { apply($0) }
        .experimentalGate(pending: $pendingTrack) { model.setupTrack = $0 }
    }

    private func group(_ title: String, _ items: [ToneLayer]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                ForEach(items) { t in
                    Button { select(t) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(t.name).font(.headline)
                            Text(t.hzLabel).font(.subheadline).foregroundStyle(.secondary)
                            EvidenceBadge(basis: t.evidence)
                            Text(t.theme).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(t.name), \(t.hzLabel), \(t.evidence.label)")
                }
            }
        }
    }
}

extension ExperimentalLibraryView {
    func trackGroup(_ title: String, _ items: [StandaloneTrack]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                ForEach(items) { t in
                    Button {
                        if settings.experimentalExplainerAccepted { model.setupTrack = t } else { pendingTrack = t }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(t.name).font(.headline)
                            Text(t.subtitle).font(.subheadline).foregroundStyle(.secondary)
                            EvidenceBadge(basis: t.evidence)
                            Text(t.detail).font(.caption).foregroundStyle(.secondary).lineLimit(4)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(t.name), \(t.subtitle), \(t.evidence.label)")
                }
            }
        }
    }
}

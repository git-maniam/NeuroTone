import SwiftUI
import NeuroToneCore

enum SidebarItem: Hashable {
    case nowPlaying, all, favorites, recent, experimental
    case category(String)
}

@MainActor
final class AppModel: ObservableObject {
    let presets = PresetLibrary.load()
    let settings = SettingsStore()
    let session: SessionController
    let route = OutputRouteMonitor()

    @Published var sidebar: SidebarItem? = .all
    @Published var setupPreset: BinauralPreset?
    @Published var fractalFullScreen = false
    @Published var setupTrack: StandaloneTrack?

    func enterFractal() {
        fractalFullScreen = true
        if let w = NSApp.keyWindow ?? NSApp.mainWindow, !w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
    }

    func exitFractal() {
        fractalFullScreen = false
        if let w = NSApp.keyWindow ?? NSApp.mainWindow, w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
    }

    init() {
        session = SessionController(volume: settings.volume)
        AppDelegate.session = session
        session.onVolumeChange = { [settings] v in settings.volume = v }
        session.configureDrone(enabled: settings.omDroneEnabled, mix: settings.omDroneMix)
        session.onDroneChange = { [settings] on, mix in settings.omDroneEnabled = on; settings.omDroneMix = mix }
    }

    func preset(id: String) -> BinauralPreset? { presets.first { $0.id == id } }

    func presets(for item: SidebarItem?) -> [BinauralPreset] {
        switch item {
        case .favorites: return settings.favorites.compactMap(preset(id:))
        case .recent: return settings.recents.compactMap(preset(id:))
        case .category(let c): return presets.filter { $0.category == c }
        default: return presets
        }
    }

    func start(_ preset: BinauralPreset, duration: LoopDuration) {
        settings.noteUsed(preset.id)
        settings.loopDuration = duration
        sidebar = .nowPlaying
        setupPreset = nil
        Task {
            await session.start(preset, duration: duration,
                                fadeInSec: settings.fadeInOverrideSec,
                                fadeOutSec: settings.fadeOutOverrideSec)
        }
    }

    func startStandalone(_ track: StandaloneTrack, duration: LoopDuration?) {
        sidebar = .nowPlaying
        setupTrack = nil
        Task {
            await session.startStandalone(track, duration: duration,
                                          fadeInSec: settings.fadeInOverrideSec ?? 5,
                                          fadeOutSec: settings.fadeOutOverrideSec ?? 10)
        }
    }
}

extension AppTheme {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

func formatTime(_ s: Double) -> String {
    let t = Int(max(0, s))
    return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60)
                     : String(format: "%02d:%02d", t / 60, t % 60)
}
import Foundation

public enum AppTheme: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    public var id: String { rawValue }
    public var label: String { rawValue.capitalized }
}

/// Small UserDefaults-backed store; everything stays local (no backend in v1).
public final class SettingsStore: ObservableObject {
    private let d: UserDefaults

    @Published public var volume: Double { didSet { d.set(volume, forKey: "volume") } }
    @Published public var theme: AppTheme { didSet { d.set(theme.rawValue, forKey: "theme") } }
    @Published public var loopDuration: LoopDuration { didSet { d.set(loopDuration.rawValue, forKey: "loopDuration") } }
    @Published public var lastPresetId: String? { didSet { d.set(lastPresetId, forKey: "lastPresetId") } }
    @Published public var favorites: [String] { didSet { d.set(favorites, forKey: "favorites") } }
    @Published public var recents: [String] { didSet { d.set(recents, forKey: "recents") } }
    @Published public var disclaimerAccepted: Bool { didSet { d.set(disclaimerAccepted, forKey: "disclaimerAccepted") } }
    @Published public var experimentalExplainerAccepted: Bool { didSet { d.set(experimentalExplainerAccepted, forKey: "experimentalExplainerAccepted") } }
    @Published public var showHeadphoneWarning: Bool { didSet { d.set(showHeadphoneWarning, forKey: "showHeadphoneWarning") } }
    @Published public var fadeInOverrideSec: Double? { didSet { d.set(fadeInOverrideSec, forKey: "fadeIn") } }
    @Published public var fadeOutOverrideSec: Double? { didSet { d.set(fadeOutOverrideSec, forKey: "fadeOut") } }

    @Published public var fractalsEnabled: Bool { didSet { d.set(fractalsEnabled, forKey: "fractalsEnabled") } }
    @Published public var fractalPalette: FractalPalette { didSet { d.set(fractalPalette.rawValue, forKey: "fractalPalette") } }
    @Published public var fractalReactivity: Double { didSet { d.set(fractalReactivity, forKey: "fractalReactivity") } }

    @Published public var omDroneEnabled: Bool { didSet { d.set(omDroneEnabled, forKey: "omDroneEnabled") } }
    @Published public var omDroneMix: Double { didSet { d.set(omDroneMix, forKey: "omDroneMix") } }

    /// true = stop playback when the window closes; false = ask (keep playing in the menu bar or stop).
    @Published public var stopOnWindowClose: Bool { didSet { d.set(stopOnWindowClose, forKey: "stopOnWindowClose") } }

    public init(defaults: UserDefaults = .standard) {
        d = defaults
        volume = defaults.object(forKey: "volume") as? Double ?? 0.7
        theme = AppTheme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .dark
        loopDuration = LoopDuration(rawValue: defaults.string(forKey: "loopDuration") ?? "") ?? .oneHour
        lastPresetId = defaults.string(forKey: "lastPresetId")
        favorites = defaults.stringArray(forKey: "favorites") ?? []
        recents = defaults.stringArray(forKey: "recents") ?? []
        disclaimerAccepted = defaults.bool(forKey: "disclaimerAccepted")
        experimentalExplainerAccepted = defaults.bool(forKey: "experimentalExplainerAccepted")
        showHeadphoneWarning = defaults.object(forKey: "showHeadphoneWarning") as? Bool ?? true
        fractalsEnabled = defaults.object(forKey: "fractalsEnabled") as? Bool ?? true
        fractalPalette = FractalPalette(rawValue: defaults.string(forKey: "fractalPalette") ?? "") ?? .aurora
        fractalReactivity = defaults.object(forKey: "fractalReactivity") as? Double ?? 0.6
        stopOnWindowClose = defaults.bool(forKey: "stopOnWindowClose")
        omDroneEnabled = defaults.bool(forKey: "omDroneEnabled")
        omDroneMix = defaults.object(forKey: "omDroneMix") as? Double ?? 0.4
        fadeInOverrideSec = defaults.object(forKey: "fadeIn") as? Double
        fadeOutOverrideSec = defaults.object(forKey: "fadeOut") as? Double
    }

    public func toggleFavorite(_ id: String) {
        if let i = favorites.firstIndex(of: id) { favorites.remove(at: i) } else { favorites.append(id) }
    }

    public func noteUsed(_ id: String) {
        lastPresetId = id
        recents.removeAll { $0 == id }
        recents.insert(id, at: 0)
        if recents.count > 5 { recents.removeLast(recents.count - 5) }
    }
}

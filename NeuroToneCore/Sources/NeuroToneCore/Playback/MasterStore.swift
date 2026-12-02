import Foundation

/// Locates a preset's lossless master: bundled `Masters/<id>.m4a` first, otherwise a cached copy
/// in Application Support, rendering it on first use (development / first-launch fallback).
public final class MasterStore: @unchecked Sendable {
    public static let shared = MasterStore()

    public var cacheDirectory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("NeuroTone/Masters", isDirectory: true)
    }()

    public func bundledURL(for preset: BinauralPreset) -> URL? {
        Bundle.main.url(forResource: preset.id, withExtension: "m4a", subdirectory: "Masters")
    }

    public func cachedURL(for preset: BinauralPreset) -> URL {
        cacheDirectory.appendingPathComponent("\(preset.id)-v\(MasterRenderer.renderVersion).m4a")
    }

    public func prepare(_ preset: BinauralPreset, progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL {
        if let url = bundledURL(for: preset) { return url }
        let url = cachedURL(for: preset)
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let spec = preset.toneSpec
        try await Task.detached(priority: .userInitiated) {
            let tmp = url.appendingPathExtension("part")
            try MasterRenderer.render(spec: spec, to: tmp, progress: progress)
            try? FileManager.default.removeItem(at: url)
            try FileManager.default.moveItem(at: tmp, to: url)
        }.value
        return url
    }

    /// The optional deep OM drone layer master (bundled, else rendered once and cached).
    public func prepareDrone(progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL {
        if let url = Bundle.main.url(forResource: DroneRenderer.id, withExtension: "m4a", subdirectory: "Masters") { return url }
        let url = cacheDirectory.appendingPathComponent("\(DroneRenderer.id)-v\(MasterRenderer.renderVersion).m4a")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try await Task.detached(priority: .userInitiated) {
            let tmp = url.appendingPathExtension("part")
            try DroneRenderer.render(to: tmp, progress: progress)
            try? FileManager.default.removeItem(at: url)
            try FileManager.default.moveItem(at: tmp, to: url)
        }.value
        return url
    }

    /// A standalone track's master (Vedic sounds, Mozart K.448): bundled, else rendered once and cached.
    /// A recording the user imported (see `import-recording`) wins over any synthesized master.
    public var recordingsDirectory: URL {
        cacheDirectory.deletingLastPathComponent().appendingPathComponent("Recordings", isDirectory: true)
    }

    public func prepareStandalone(_ track: StandaloneTrack, progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL {
        let recorded = recordingsDirectory.appendingPathComponent("\(track.id).m4a")
        if FileManager.default.fileExists(atPath: recorded.path) { return recorded }
        if let url = Bundle.main.url(forResource: track.id, withExtension: "m4a", subdirectory: "Masters") { return url }
        let url = cacheDirectory.appendingPathComponent("\(track.id)-v\(MasterRenderer.renderVersion).m4a")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try await Task.detached(priority: .userInitiated) {
            let tmp = url.appendingPathExtension("part")
            try track.render(to: tmp, progress: progress)
            try? FileManager.default.removeItem(at: url)
            try FileManager.default.moveItem(at: tmp, to: url)
        }.value
        return url
    }

    /// The optional quiet sea layer master (bundled, else rendered once and cached).
    public func prepareSea(progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL {
        if let url = Bundle.main.url(forResource: SeaAmbience.id, withExtension: "m4a", subdirectory: "Masters") { return url }
        let url = cacheDirectory.appendingPathComponent("\(SeaAmbience.id)-v\(MasterRenderer.renderVersion).m4a")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try await Task.detached(priority: .userInitiated) {
            let tmp = url.appendingPathExtension("part")
            try SeaAmbience.render(to: tmp, progress: progress)
            try? FileManager.default.removeItem(at: url)
            try FileManager.default.moveItem(at: tmp, to: url)
        }.value
        return url
    }
}

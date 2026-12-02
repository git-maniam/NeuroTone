import AVFoundation
import Foundation
import Combine

/// Owns playback state for one session at a time: play / pause / stop, timer, fades, volume.
@MainActor
public final class SessionController: ObservableObject {
    public enum State: Equatable { case idle, preparing, playing, paused }

    @Published public private(set) var state: State = .idle
    @Published public private(set) var preset: BinauralPreset?
    @Published public private(set) var standalone: StandaloneTrack?
    /// Name of whatever is playing (binaural mode or standalone item).
    public var title: String { preset?.name ?? standalone?.name ?? "" }
    @Published public private(set) var plan: SessionPlan?
    @Published public private(set) var elapsed: Double = 0
    @Published public private(set) var preparingProgress: Double = 0
    @Published public var alert: String?
    @Published public var volume: Double {
        didSet {
            // Re-assigning inside didSet re-enters the @Published setter, so only do it when out of range.
            let c = min(max(volume, 0), 1)
            if c != volume { volume = c; return }
            onVolumeChange?(volume)
        }
    }

    /// Optional deep OM drone layer, mixable under any mode. Off by default.
    @Published public private(set) var droneEnabled = false
    @Published public var droneMix: Double = 0.4 {
        didSet {
            let c = min(max(droneMix, 0), 1)
            if c != droneMix { droneMix = c; return }
            onDroneChange?(droneEnabled, droneMix)
        }
    }
    public var onDroneChange: ((Bool, Double) -> Void)?

    /// Quiet sea bed under standalone chants (Vedic sounds). It reuses the ambient layer slot, which the
    /// OM drone uses for binaural sessions, so the two never play together.
    @Published public var seaEnabled = true
    public static let defaultSeaMix = 0.25
    @Published public var seaMix: Double = SessionController.defaultSeaMix {
        didSet {
            let c = min(max(seaMix, 0), 1)
            if c != seaMix { seaMix = c }
        }
    }

    /// Optional steady-pitch layer (Solfeggio / planetary / Vedic) under the binaural beat. Off when nil.
    @Published public private(set) var toneLayer: ToneLayer?
    public static let defaultToneMix = 0.25
    @Published public var toneMix: Double = SessionController.defaultToneMix {
        didSet {
            let c = min(max(toneMix, 0), 1)
            if c != toneMix { toneMix = c }
        }
    }
    private var toneGain: Double = 0
    private var appliedTone: ToneLayer?
    private var droneGain: Double = 0
    private var droneStarting = false

    public var onVolumeChange: ((Double) -> Void)?
    public var onSessionCompleted: (() -> Void)?

    private let player = LoopingPlayer()
    private let store: MasterStore
    private var timer: Timer?
    private var lastTick: TimeInterval = 0
    private var transport: Double = 1          // short ramp for pause/resume/stop (click-free)
    private var transportTarget: Double = 1
    private var pending: Pending?
    private enum Pending { case pause, stop }
    private let rampSec = 0.12

    public init(volume: Double = 0.7, store: MasterStore = .shared) {
        self.volume = volume
        self.store = store
        player.onConfigurationChange = { [weak self] in
            Task { @MainActor in self?.handleRouteChange() }
        }
    }

    /// Latest audio analysis snapshot (read from the render thread; never blocks audio).
    public var features: AudioFeaturesBox { player.features }
    /// Beat Hz mirrored into a lock-protected box so the render thread never touches main-actor state.
    public let beatForRender = BeatBox()
    public var currentBeatHz: Double {
        guard let preset else { return 4 }
        return preset.beatHz(atMasterTime: elapsed.truncatingRemainder(dividingBy: MasterRenderer.masterDurationSec))
    }

    public var totalSec: Double? { plan?.totalSec }
    public var remainingSec: Double? { totalSec.map { max(0, $0 - elapsed) } }
    public var isActive: Bool { state == .playing || state == .paused }

    public func start(_ preset: BinauralPreset, duration: LoopDuration,
                      fadeInSec: Double? = nil, fadeOutSec: Double? = nil) async {
        let plan = SessionPlan(duration: duration,
                               fadeInSec: fadeInSec ?? preset.fadeInSec,
                               fadeOutSec: fadeOutSec ?? preset.fadeOutSec,
                               fixedSeconds: preset.fixedSessionSec,
                               endStyle: preset.endStyle ?? .fadeOut)
        await begin(preset: preset, track: nil, plan: { _ in plan }) { [store] progress in
            try await store.prepare(preset, progress: progress)
        }
    }

    /// Plays a standalone item (Vedic sound, Mozart K.448) on its own: no beat, no layers.
    /// `duration` nil = the track's default length.
    public func startStandalone(_ track: StandaloneTrack, duration: LoopDuration?,
                                fadeInSec: Double = 5, fadeOutSec: Double = 10) async {
        setToneLayer(nil)
        // The master may be a recording of any length, so the plan is built from the real file length.
        let makePlan: (URL) throws -> SessionPlan = { url in
            let file = try AVAudioFile(forReading: url)
            let masterSec = Double(file.length) / file.fileFormat.sampleRate
            return SessionPlan(duration: duration ?? .infinite, masterSec: masterSec,
                               fadeInSec: fadeInSec, fadeOutSec: fadeOutSec,
                               fixedSeconds: duration == nil ? track.defaultSessionSec : nil)
        }
        await begin(preset: nil, track: track, plan: makePlan) { [store] progress in
            try await store.prepareStandalone(track, progress: progress)
        }
    }

    private func begin(preset: BinauralPreset?, track: StandaloneTrack?, plan makePlan: (URL) throws -> SessionPlan,
                       prepare: (@escaping @Sendable (Double) -> Void) async throws -> URL) async {
        if isActive || state == .preparing { stopNow() }
        self.preset = preset
        self.standalone = track
        state = .preparing
        preparingProgress = 0
        do {
            let url = try await prepare { [weak self] p in
                Task { @MainActor in self?.preparingProgress = p }
            }
            guard state == .preparing else { return }   // cancelled while rendering
            let plan = try makePlan(url)
            self.plan = plan
            elapsed = 0
            transport = 1; transportTarget = 1; pending = nil
            try player.start(url: url, loops: plan.loopCount)
            state = .playing
            droneGain = 0
            startDroneIfNeeded()
            lastTick = ProcessInfo.processInfo.systemUptime
            startTimer()
        } catch {
            alert = "Couldn't start playback: \(error.localizedDescription)"
            stopNow()
        }
    }

    public func pause() {
        guard state == .playing else { return }
        transportTarget = 0; pending = .pause
    }

    public func resume() {
        guard state == .paused else { return }
        pending = nil
        player.resume()
        transportTarget = 1
        lastTick = ProcessInfo.processInfo.systemUptime
        state = .playing
        startTimer()
    }

    public func togglePlayPause() {
        switch state {
        case .playing: pause()
        case .paused: resume()
        default: break
        }
    }

    public func stop() {
        switch state {
        case .playing: transportTarget = 0; pending = .stop
        case .paused: stopNow()
        case .preparing: stopNow()
        case .idle: break
        }
    }

    public func configureDrone(enabled: Bool, mix: Double) { droneEnabled = enabled; droneMix = mix }

    /// Turn the OM drone on/off, including mid-session. Fades in/out over ~2 s.
    public func setDrone(enabled: Bool) {
        droneEnabled = enabled
        onDroneChange?(enabled, droneMix)
        if enabled, isActive { startDroneIfNeeded() }
    }

    /// Select (or clear with nil) the steady-pitch layer, including mid-session. Switching fades the
    /// old tone out, retunes, then fades the new one in, so the binaural beat is never interrupted.
    public func setToneLayer(_ layer: ToneLayer?) { toneLayer = layer }

    /// Whether the ambient layer slot should currently be sounding, and at what level.
    private var layerWanted: Bool { standalone != nil ? seaEnabled : droneEnabled }
    private var layerTarget: Double { layerWanted ? (standalone != nil ? seaMix : droneMix) : 0 }

    /// Called when the sea is toggled on mid-session.
    public func seaToggled() { if seaEnabled, isActive { startDroneIfNeeded() } }

    private func startDroneIfNeeded() {
        guard layerWanted, !droneStarting, !player.isLayerRunning else { return }
        droneStarting = true
        let isSea = standalone != nil
        Task {
            defer { droneStarting = false }
            do {
                let url = isSea ? try await store.prepareSea() : try await store.prepareDrone()
                guard layerWanted, isActive, (standalone != nil) == isSea else { return }
                player.startLayer(url: url)
                if state == .paused { player.pause() }
            } catch { alert = "Couldn't prepare the ambient layer: \(error.localizedDescription)" }
        }
    }

    /// Immediate teardown for app termination (no fade).
    public func shutdown() { stopNow() }

    /// Stops with the short click-free ramp and waits for it to finish (used by Quit).
    public func stopAndWait() async {
        stop()
        for _ in 0..<50 where state != .idle { try? await Task.sleep(nanoseconds: 20_000_000) }
        if state != .idle { stopNow() }
    }

    public func volumeStep(_ delta: Double) { volume += delta }

    private func stopNow() {
        timer?.invalidate(); timer = nil
        player.stop()
        droneGain = 0
        toneGain = 0
        appliedTone = nil
        state = .idle
        elapsed = 0
        plan = nil
        pending = nil
    }

    private func handleRouteChange() {
        guard isActive else { return }
        stopNow()
        alert = "Audio output changed, so the session was stopped. Reconnect your headphones and start again."
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func updateTone(dt: Double) {
        // A different tone first fades the current one out; once silent it is retuned and faded in.
        if toneLayer != appliedTone, toneGain == 0 {
            appliedTone = toneLayer
            if let t = toneLayer { player.toneFrequencyHz = t.frequencyHz }
        }
        let target = (toneLayer != nil && toneLayer == appliedTone) ? toneMix : 0
        let step = dt / 1.5
        if toneGain < target { toneGain = min(target, toneGain + step) }
        else if toneGain > target { toneGain = max(target, toneGain - step) }
        player.toneGain = toneGain
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now - lastTick
        lastTick = now
        guard let plan, state == .playing else { return }

        elapsed += dt
        // Move the transport ramp toward its target.
        let step = dt / rampSec
        if transport < transportTarget { transport = min(transportTarget, transport + step) }
        else if transport > transportTarget { transport = max(transportTarget, transport - step) }

        player.volume = Float(volume * plan.envelope(at: elapsed) * transport)
        // Drone gain glides to its target (≈2 s) so toggling or moving the slider never clicks.
        let droneTarget = layerTarget
        let dStep = dt / 2.0
        if droneGain < droneTarget { droneGain = min(droneTarget, droneGain + dStep) }
        else if droneGain > droneTarget { droneGain = max(droneTarget, droneGain - dStep) }
        player.layerVolume = Float(droneGain)
        if !layerWanted, droneGain == 0, player.isLayerRunning { player.stopLayer() }
        updateTone(dt: dt)
        beatForRender.set(currentBeatHz)

        if transport == 0, let p = pending {
            pending = nil
            switch p {
            case .pause:
                player.pause()
                state = .paused
                timer?.invalidate(); timer = nil
            case .stop:
                stopNow()
            }
        } else if plan.isFinished(at: elapsed) {
            stopNow()
            onSessionCompleted?()
        }
    }
}


public final class BeatBox: @unchecked Sendable {
    private var lock = os_unfair_lock()
    private var value: Double = 4
    public init() {}
    public func set(_ v: Double) { os_unfair_lock_lock(&lock); value = v; os_unfair_lock_unlock(&lock) }
    public func get() -> Double { os_unfair_lock_lock(&lock); defer { os_unfair_lock_unlock(&lock) }; return value }
}

import Foundation
import Combine

/// Owns playback state for one session at a time: play / pause / stop, timer, fades, volume.
@MainActor
public final class SessionController: ObservableObject {
    public enum State: Equatable { case idle, preparing, playing, paused }

    @Published public private(set) var state: State = .idle
    @Published public private(set) var preset: BinauralPreset?
    @Published public private(set) var plan: SessionPlan?
    @Published public private(set) var elapsed: Double = 0
    @Published public private(set) var preparingProgress: Double = 0
    @Published public var alert: String?
    @Published public var volume: Double {
        didSet { volume = min(max(volume, 0), 1); onVolumeChange?(volume) }
    }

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
        if isActive || state == .preparing { stopNow() }
        self.preset = preset
        state = .preparing
        preparingProgress = 0
        let plan = SessionPlan(duration: duration,
                               fadeInSec: fadeInSec ?? preset.fadeInSec,
                               fadeOutSec: fadeOutSec ?? preset.fadeOutSec)
        do {
            let url = try await store.prepare(preset) { [weak self] p in
                Task { @MainActor in self?.preparingProgress = p }
            }
            guard state == .preparing else { return }   // cancelled while rendering
            self.plan = plan
            elapsed = 0
            transport = 1; transportTarget = 1; pending = nil
            try player.start(url: url, loops: plan.loopCount)
            state = .playing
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

    public func volumeStep(_ delta: Double) { volume += delta }

    private func stopNow() {
        timer?.invalidate(); timer = nil
        player.stop()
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

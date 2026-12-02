import AVFoundation

/// Gapless looping of a lossless master via back-to-back `scheduleFile` calls on an AVAudioPlayerNode.
/// No real-time synthesis: audio is streamed from the pre-rendered file.
final class LoopingPlayer {
    let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let queue = DispatchQueue(label: "neurotone.looping")
    private var url: URL?
    private var remaining: Int?     // nil = infinite
    private var generation = 0
    var onConfigurationChange: (() -> Void)?
    let features = AudioFeaturesBox()
    private let analyzer = SpectrumAnalyzer()
    private var observer: NSObjectProtocol?

    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: nil)
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in self?.onConfigurationChange?() }
    }

    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }

    var volume: Float {
        get { engine.mainMixerNode.outputVolume }
        set { engine.mainMixerNode.outputVolume = newValue }
    }

    func start(url: URL, loops: Int?) throws {
        let file = try AVAudioFile(forReading: url)
        engine.disconnectNodeOutput(player)
        engine.connect(player, to: engine.mainMixerNode, format: file.processingFormat)
        queue.sync {
            generation += 1
            self.url = url
            remaining = loops
        }
        volume = 0
        // Analysis tap on the player (pre-volume) so visuals follow the master, not the volume knob.
        player.removeTap(onBus: 0)
        player.installTap(onBus: 0, bufferSize: 1024, format: nil) { [analyzer, features] buf, _ in
            guard let ch = buf.floatChannelData else { return }
            features.set(analyzer.analyze(ch[0], count: Int(buf.frameLength)))
        }
        try engine.start()
        let gen = queue.sync { generation }
        for _ in 0..<2 { scheduleNext(gen) }
        player.play()
    }

    private func scheduleNext(_ gen: Int) {
        queue.async { [weak self] in
            guard let self, gen == self.generation, let url = self.url else { return }
            if let r = self.remaining {
                if r <= 0 { return }
                self.remaining = r - 1
            }
            guard let file = try? AVAudioFile(forReading: url) else { return }
            self.player.scheduleFile(file, at: nil, completionCallbackType: .dataConsumed) { [weak self] _ in
                self?.scheduleNext(gen)
            }
        }
    }

    func pause() { player.pause() }
    func resume() { player.play() }

    func stop() {
        queue.sync { generation += 1; url = nil }
        player.removeTap(onBus: 0)
        player.stop()
        engine.stop()
        features.set(AudioFeatures())
    }
}

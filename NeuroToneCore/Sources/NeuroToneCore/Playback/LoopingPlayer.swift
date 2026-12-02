import AVFoundation

/// One AVAudioPlayerNode that loops a lossless master gaplessly via back-to-back `scheduleFile`
/// calls (no real-time synthesis: audio streams from the pre-rendered file).
final class LoopNode {
    let player = AVAudioPlayerNode()
    private let queue = DispatchQueue(label: "neurotone.loopnode")
    private var url: URL?
    private var remaining: Int?     // nil = infinite
    private var generation = 0

    var isRunning: Bool { queue.sync { url != nil } }

    func begin(url: URL, loops: Int?) {
        let gen: Int = queue.sync { generation += 1; self.url = url; remaining = loops; return generation }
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

    func halt() {
        queue.sync { generation += 1; url = nil }
        player.stop()
    }
}

/// Binaural master (with analysis tap) plus an optional ambient layer (OM drone) on one engine.
final class LoopingPlayer {
    let engine = AVAudioEngine()
    private let main = LoopNode()
    private let layer = LoopNode()
    private let tone = ToneLayerSource()
    var onConfigurationChange: (() -> Void)?
    let features = AudioFeaturesBox()
    private let analyzer = SpectrumAnalyzer()
    private var observer: NSObjectProtocol?

    init() {
        engine.attach(main.player)
        engine.attach(layer.player)
        engine.attach(tone.node)
        let std = AVAudioFormat(standardFormatWithSampleRate: MasterRenderer.sampleRate, channels: 2)
        engine.connect(main.player, to: engine.mainMixerNode, format: std)
        engine.connect(layer.player, to: engine.mainMixerNode, format: std)
        engine.connect(tone.node, to: engine.mainMixerNode, format: std)
        layer.player.volume = 0
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in self?.onConfigurationChange?() }
    }

    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }

    var volume: Float {
        get { engine.mainMixerNode.outputVolume }
        set { engine.mainMixerNode.outputVolume = newValue }
    }

    var layerVolume: Float {
        get { layer.player.volume }
        set { layer.player.volume = newValue }
    }

    var isLayerRunning: Bool { layer.isRunning }

    /// Steady-pitch layer (Solfeggio / planetary / Vedic). `toneGain` is relative to the binaural level.
    var toneFrequencyHz: Double {
        get { tone.frequencyHz }
        set { tone.frequencyHz = newValue }
    }
    var toneGain: Double {
        get { tone.gain }
        set { tone.gain = newValue }
    }

    func start(url: URL, loops: Int?) throws {
        volume = 0
        layer.player.volume = 0
        tone.gain = 0
        // Analysis tap on the player (pre-volume) so visuals follow the master, not the volume knob.
        main.player.removeTap(onBus: 0)
        main.player.installTap(onBus: 0, bufferSize: 1024, format: nil) { [analyzer, features] buf, _ in
            guard let ch = buf.floatChannelData else { return }
            features.set(analyzer.analyze(ch[0], count: Int(buf.frameLength)))
        }
        try engine.start()
        main.begin(url: url, loops: loops)
    }

    /// Starts the ambient layer (infinite loop) at zero volume; the caller ramps `layerVolume`.
    func startLayer(url: URL) {
        guard engine.isRunning, !layer.isRunning else { return }
        layer.player.volume = 0
        layer.begin(url: url, loops: nil)
    }

    func stopLayer() { layer.halt() }

    func pause() { main.player.pause(); if layer.isRunning { layer.player.pause() } }
    func resume() { main.player.play(); if layer.isRunning { layer.player.play() } }

    func stop() {
        main.halt()
        layer.halt()
        main.player.removeTap(onBus: 0)
        engine.stop()
        tone.gain = 0
        features.set(AudioFeatures())
    }
}

import Accelerate
import Foundation

/// Per-window audio analysis used to drive the visualizer (amplitude + coarse spectrum).
public struct AudioFeatures: Sendable, Equatable {
    public var rms: Float = 0        // raw RMS of the master (a 0.5-amplitude sine ≈ 0.35)
    public var low: Float = 0        // fraction of spectral energy < 250 Hz
    public var mid: Float = 0        // 250 Hz – 2 kHz
    public var high: Float = 0       // > 2 kHz
    public init(rms: Float = 0, low: Float = 0, mid: Float = 0, high: Float = 0) {
        self.rms = rms; self.low = low; self.mid = mid; self.high = high
    }
}

/// Thread-safe hand-off from the audio tap thread to the render thread. Never blocks audio.
public final class AudioFeaturesBox: @unchecked Sendable {
    private var lock = os_unfair_lock()
    private var value = AudioFeatures()
    public init() {}
    public func set(_ v: AudioFeatures) { os_unfair_lock_lock(&lock); value = v; os_unfair_lock_unlock(&lock) }
    public func get() -> AudioFeatures { os_unfair_lock_lock(&lock); defer { os_unfair_lock_unlock(&lock) }; return value }
}

public final class SpectrumAnalyzer {
    public static let size = 1024
    private let log2n = vDSP_Length(10)
    private let setup: FFTSetup
    private var window: [Float]
    private var windowed: [Float]
    private var real: [Float]
    private var imag: [Float]
    private var mags: [Float]
    private let sampleRate: Float

    public init(sampleRate: Double = MasterRenderer.sampleRate) {
        self.sampleRate = Float(sampleRate)
        setup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        let n = Self.size
        window = [Float](repeating: 0, count: n)
        vDSP_hann_window(&window, vDSP_Length(n), Int32(vDSP_HANN_NORM))
        windowed = [Float](repeating: 0, count: n)
        real = [Float](repeating: 0, count: n / 2)
        imag = [Float](repeating: 0, count: n / 2)
        mags = [Float](repeating: 0, count: n / 2)
    }

    deinit { vDSP_destroy_fftsetup(setup) }

    public func analyze(_ samples: UnsafePointer<Float>, count: Int) -> AudioFeatures {
        let n = Self.size
        guard count >= n else { return AudioFeatures() }
        var rms: Float = 0
        vDSP_rmsqv(samples, 1, &rms, vDSP_Length(n))
        vDSP_vmul(samples, 1, window, 1, &windowed, 1, vDSP_Length(n))
        real.withUnsafeMutableBufferPointer { r in
            imag.withUnsafeMutableBufferPointer { i in
                var split = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
                windowed.withUnsafeBufferPointer { w in
                    w.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: n / 2) {
                        vDSP_ctoz($0, 2, &split, 1, vDSP_Length(n / 2))
                    }
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&split, 1, &mags, 1, vDSP_Length(n / 2))
            }
        }
        let binHz = sampleRate / Float(n)
        var low: Float = 0, mid: Float = 0, high: Float = 0
        for b in 1..<(n / 2) {   // bin 0 packs DC/Nyquist
            let f = Float(b) * binHz
            if f < 250 { low += mags[b] } else if f < 2000 { mid += mags[b] } else { high += mags[b] }
        }
        let total = low + mid + high
        guard total > 1e-12 else { return AudioFeatures(rms: rms) }
        return AudioFeatures(rms: rms, low: low / total, mid: mid / total, high: high / total)
    }
}

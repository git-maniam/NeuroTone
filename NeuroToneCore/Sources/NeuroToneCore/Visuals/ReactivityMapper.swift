import Foundation
import simd

public enum FractalPalette: String, CaseIterable, Identifiable, Sendable {
    case aurora, ember, ocean, mono
    public var id: String { rawValue }
    public var label: String { rawValue.capitalized }
    public var index: Int32 { Int32(Self.allCases.firstIndex(of: self)!) }
}

public struct FractalParams: Equatable, Sendable {
    public var c = SIMD2<Float>(0.7885, 0)
    public var zoom: Float = 1
    public var rotation: Float = 0
    public var hue: Float = 0
    public var brightness: Float = 0.9
    public init() {}
}

/// Maps audio features + beat frequency to fractal parameters.
///
/// Photosensitivity safety: nothing here modulates luminance at the beat frequency (which can be
/// 25 Hz+). The beat only sets how fast the shape drifts/rotates. Every audio-driven quantity goes
/// through a ~1.5 s low-pass and has a small range, so there is no flashing. Frame-to-frame
/// brightness change is bounded (tested).
public struct ReactivityMapper: Sendable {
    public var intensity: Double          // 0…1 (user "reactivity" setting)
    private var angle = 0.0, rot = 0.0, hue = 0.0, time = 0.0
    private var sRms = 0.0, sLow = 0.0, sMid = 0.0, sBeat = 4.0

    public init(intensity: Double = 0.6) { self.intensity = intensity }

    private static func lowpass(_ s: inout Double, _ target: Double, dt: Double, tau: Double) {
        s += (target - s) * (1 - exp(-dt / tau))
    }

    public mutating func step(features f: AudioFeatures, beatHz: Double, dt rawDt: Double) -> FractalParams {
        let dt = min(max(rawDt, 0), 0.1)
        time += dt
        let k = min(max(intensity, 0), 1)
        Self.lowpass(&sRms, min(1, Double(f.rms) * 3), dt: dt, tau: 1.5)
        Self.lowpass(&sLow, Double(f.low), dt: dt, tau: 1.5)
        Self.lowpass(&sMid, Double(f.mid), dt: dt, tau: 1.5)
        Self.lowpass(&sBeat, min(max(beatHz, 0.5), 40), dt: dt, tau: 3)

        let beatNorm = log(1 + sBeat) / log(41)          // 0…1, slow→fast beats
        rot += dt * (0.015 + 0.10 * beatNorm)
        angle += dt * (0.03 + 0.12 * beatNorm)
        hue += dt * (0.01 + 0.04 * k * sMid)

        var p = FractalParams()
        let radius = 0.7885 + 0.05 * k * (sLow - 0.5)
        p.c = SIMD2(Float(radius * cos(angle)), Float(radius * sin(angle)))
        p.zoom = Float(1.0 + 0.25 * k * sRms + 0.08 * sin(time * 0.05))
        p.rotation = Float(rot)
        p.hue = Float(hue)
        p.brightness = Float(0.85 + 0.15 * k * sRms)
        return p
    }
}

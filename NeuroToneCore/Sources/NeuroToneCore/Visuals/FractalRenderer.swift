import MetalKit
import QuartzCore

/// Metal Julia-set renderer. Runs on the display-link/GPU path, completely separate from the audio
/// render path; it only reads the latest `AudioFeatures` snapshot.
public final class FractalRenderer: NSObject, MTKViewDelegate {
    private struct Uniforms {
        var c: SIMD2<Float>; var zoom: Float; var rotation: Float; var hue: Float
        var brightness: Float; var aspect: Float; var palette: Int32
    }

    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private var mapper = ReactivityMapper()
    private var lastTime = CACurrentMediaTime()

    /// Returns (features, current beat Hz). Set by the app; called once per frame.
    public var source: () -> (AudioFeatures, Double) = { (AudioFeatures(), 4) }
    public var palette: FractalPalette = .aurora
    public var reactivity: Double { get { mapper.intensity } set { mapper.intensity = newValue } }

    public init?(view: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice(), let q = device.makeCommandQueue(),
              let lib = try? device.makeLibrary(source: FractalShader.source, options: nil) else { return nil }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = lib.makeFunction(name: "v_main")
        d.fragmentFunction = lib.makeFunction(name: "f_main")
        d.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let ps = try? device.makeRenderPipelineState(descriptor: d) else { return nil }
        queue = q; pipeline = ps
        super.init()
        view.device = device
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 60
        view.delegate = self
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    public func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = now - lastTime
        lastTime = now
        let (features, beat) = source()
        let p = mapper.step(features: features, beatHz: beat, dt: dt)
        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let cb = queue.makeCommandBuffer(), let enc = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        var u = Uniforms(c: p.c, zoom: p.zoom, rotation: p.rotation, hue: p.hue, brightness: p.brightness,
                         aspect: Float(view.drawableSize.width / max(view.drawableSize.height, 1)),
                         palette: palette.index)
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        cb.present(drawable)
        cb.commit()
    }
}

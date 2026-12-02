enum FractalShader {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
        float2 c; float zoom; float rotation; float hue; float brightness; float aspect; int palette;
    };
    struct VOut { float4 pos [[position]]; float2 uv; };

    vertex VOut v_main(uint vid [[vertex_id]]) {
        float2 p = float2((vid << 1) & 2, vid & 2);
        VOut o; o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0); o.uv = p * 2.0 - 1.0; return o;
    }

    fragment float4 f_main(VOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 p = in.uv; p.x *= u.aspect; p *= 1.6 / u.zoom;
        float cs = cos(u.rotation), sn = sin(u.rotation);
        float2 z = float2(p.x * cs - p.y * sn, p.x * sn + p.y * cs);
        const int maxIter = 110;
        int i = 0;
        for (; i < maxIter; i++) {
            z = float2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y) + u.c;
            if (dot(z, z) > 256.0) break;
        }
        float3 col = float3(0.015, 0.015, 0.03);
        if (i < maxIter) {
            float sm = float(i) + 1.0 - log2(log2(length(z)));
            float t = sm / float(maxIter) * 3.0 + u.hue;
            float3 ph;
            switch (u.palette) {
                case 0: ph = float3(0.00, 0.33, 0.67); break;   // aurora
                case 1: ph = float3(0.00, 0.10, 0.20); break;   // ember
                case 2: ph = float3(0.50, 0.60, 0.70); break;   // ocean
                default: ph = float3(0.0); break;               // mono
            }
            col = u.palette == 3 ? float3(0.5 + 0.5 * cos(6.28318 * t))
                                 : 0.5 + 0.5 * cos(6.28318 * (t + ph));
        }
        return float4(col * u.brightness, 1.0);
    }
    """
}

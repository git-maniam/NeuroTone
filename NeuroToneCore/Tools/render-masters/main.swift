import Foundation
import NeuroToneCore

// usage: render-masters [--out DIR] [preset-id ...]   (default out: ./Resources/Masters, all presets)
var args = Array(CommandLine.arguments.dropFirst())
var out = "Resources/Masters"
if let i = args.firstIndex(of: "--out"), i + 1 < args.count { out = args[i + 1]; args.removeSubrange(i...i + 1) }
let presets = PresetLibrary.load().filter { args.isEmpty || args.contains($0.id) }
let wantDrone = args.isEmpty || args.contains(DroneRenderer.id)
guard !presets.isEmpty || wantDrone else { print("No matching presets"); exit(1) }
let dir = URL(fileURLWithPath: out, isDirectory: true)
for p in presets {
    let url = dir.appendingPathComponent(p.masterAudioAsset.fileName)
    print("Rendering \(p.id) → \(url.path)")
    try MasterRenderer.render(spec: p.toneSpec, to: url)
}
if wantDrone {
    let url = dir.appendingPathComponent("\(DroneRenderer.id).m4a")
    print("Rendering \(DroneRenderer.id) → \(url.path)")
    try DroneRenderer.render(to: url)
}
print("Done")

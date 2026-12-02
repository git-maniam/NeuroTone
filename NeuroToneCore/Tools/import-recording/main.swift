import Foundation
import NeuroToneCore

// usage: import-recording <track-id> <input-file> [--out DIR] [--crossfade SEC] [--no-trim]
var args = Array(CommandLine.arguments.dropFirst())
func take(_ flag: String) -> String? {
    guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
    let v = args[i + 1]; args.removeSubrange(i...i + 1); return v
}
let outDir = take("--out") ?? (NSHomeDirectory() + "/Library/Application Support/NeuroTone/Recordings")
let crossfade = take("--crossfade").flatMap(Double.init) ?? 3
var trim = true
if let i = args.firstIndex(of: "--no-trim") { trim = false; args.remove(at: i) }
let valid = StandaloneTrack.all.map(\.id)
guard args.count == 2 else {
    print("usage: import-recording <track-id> <input-file> [--out DIR] [--crossfade SEC] [--no-trim]\nvalid track ids: \(valid.joined(separator: ", "))")
    exit(2)
}
guard valid.contains(args[0]) else {
    print("Unknown track id '\(args[0])'. Valid ids: \(valid.joined(separator: ", "))")
    exit(1)
}
let dir = URL(fileURLWithPath: outDir, isDirectory: true)
let output = dir.appendingPathComponent("\(args[0]).m4a")
do {
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let rep = try RecordingImporter.importFile(input: URL(fileURLWithPath: args[1]), output: output,
                                               trimSilence: trim, crossfadeSec: crossfade)
    print("Wrote \(output.path)")
    print(String(format: "duration %.2f s, peak before %.4f, gain %.3fx", rep.durationSec, rep.peakBefore, rep.gainApplied))
} catch {
    print("Import failed: \(error.localizedDescription)")
    exit(1)
}

import Foundation
import NeuroToneCore

// usage: make-voice-chants [--voice NAME] [--out DIR] [--pitch RATIO] [--seconds N] [track-id ...]
// Speaks each Vedic syllable with a macOS voice, stretches it into a deep choir-like pad and writes a
// seamless looping master (processed synthetic speech; replace with a real recording when you have one).
var args = Array(CommandLine.arguments.dropFirst())
func take(_ flag: String) -> String? {
    guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
    let v = args[i + 1]; args.removeSubrange(i...i + 1); return v
}
let voice = take("--voice") ?? "Rishi"
let out = take("--out") ?? "Resources/Masters"
var params = VoiceChant.Params()
if let p = take("--pitch"), let v = Double(p) { params.pitchRatio = v }
if let s = take("--seconds"), let v = Double(s) { params.targetSec = v }

let spoken = ["vedic-lam": "Lum", "vedic-vam": "Vum", "vedic-ram": "Rum", "vedic-yam": "Yum", "vedic-ham": "Hum", "vedic-om": "Aum"]
let ids = args.isEmpty ? VedicRenderer.ids : args
let work = FileManager.default.temporaryDirectory.appendingPathComponent("voice-chants-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: work) }

for id in ids {
    guard let word = spoken[id] else { print("Unknown id \(id)"); exit(1) }
    let said = work.appendingPathComponent("\(id)-said.wav"), pad = work.appendingPathComponent("\(id)-pad.wav")
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    p.arguments = ["-v", voice, "-r", "70", "--file-format=WAVE", "--data-format=LEF32@48000", "-o", said.path, "[[pbas 28]] \(word)"]
    try p.run(); p.waitUntilExit()
    guard p.terminationStatus == 0 else { print("say failed for \(id) (voice \(voice))"); exit(1) }
    try VoiceChant.make(utterance: said, output: pad, params: params)
    let dest = URL(fileURLWithPath: out).appendingPathComponent("\(id).m4a")
    let r = try RecordingImporter.importFile(input: pad, output: dest, trimSilence: false, crossfadeSec: 4)
    print(String(format: "%@ → %@  %.1f s, gain %.2f", id, dest.path, r.durationSec, r.gainApplied))
}
print("Done")

import AVFoundation
import Foundation
import NeuroToneCore

// usage: verify-masters [DIR]   — format/bit-depth/length + loop-seam checks. Non-zero exit on failure.
let dir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Resources/Masters", isDirectory: true)
var failures = 0
func fail(_ id: String, _ msg: String) { print("FAIL \(id): \(msg)"); failures += 1 }

for p in PresetLibrary.load() {
    let url = dir.appendingPathComponent(p.masterAudioAsset.fileName)
    guard let file = try? AVAudioFile(forReading: url) else { fail(p.id, "missing or unreadable \(url.path)"); continue }
    let asbd = file.fileFormat.streamDescription.pointee
    if asbd.mFormatID != kAudioFormatAppleLossless { fail(p.id, "not ALAC (lossy or wrong codec)") }
    if asbd.mFormatFlags != UInt32(kAppleLosslessFormatFlag_24BitSourceData) { fail(p.id, "not 24-bit source") }
    if file.fileFormat.sampleRate < 48_000 { fail(p.id, "sample rate \(file.fileFormat.sampleRate) < 48000") }
    if file.fileFormat.channelCount != 2 { fail(p.id, "not stereo") }
    let expected = AVAudioFramePosition(MasterRenderer.masterDurationSec * MasterRenderer.sampleRate)
    if file.length != expected { fail(p.id, "length \(file.length) != \(expected) frames") }

    // Seam: first frame ≈ 0 and last frame is exactly one step before the (zero) wrap phase.
    let fmt = file.processingFormat
    guard let first = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 4),
          let last = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 4) else { continue }
    try? file.read(into: first, frameCount: 4)
    file.framePosition = file.length - 4
    try? file.read(into: last, frameCount: 4)
    let tr = MasterRenderer.tracks(for: p.toneSpec)
    for (ch, track) in [(0, tr.left), (1, tr.right)] {
        let f0 = first.floatChannelData![ch][0], fl = last.floatChannelData![ch][3]
        let expectLast = Float(-MasterRenderer.amplitude * sin(2 * .pi * track.endHz / MasterRenderer.sampleRate))
        if abs(f0) > 1e-4 { fail(p.id, "ch\(ch) first sample \(f0) not at zero phase") }
        if abs(fl - expectLast) > 1e-3 { fail(p.id, "ch\(ch) seam discontinuity: last=\(fl) expected≈\(expectLast)") }
    }
    if failures == 0 { print("OK   \(p.id)") }
}
for t in StandaloneTrack.all {
    let url = dir.appendingPathComponent(t.masterFileName)
    guard let file = try? AVAudioFile(forReading: url) else { fail(t.id, "missing or unreadable \(url.path)"); continue }
    let asbd = file.fileFormat.streamDescription.pointee
    if asbd.mFormatID != kAudioFormatAppleLossless { fail(t.id, "not ALAC") }
    if asbd.mFormatFlags != UInt32(kAppleLosslessFormatFlag_24BitSourceData) { fail(t.id, "not 24-bit source") }
    if file.fileFormat.sampleRate < 48_000 || file.fileFormat.channelCount != 2 { fail(t.id, "not 48k stereo") }
    // Standalone masters may be recordings or processed voice of any length, as long as a loop is worth looping.
    if Double(file.length) / MasterRenderer.sampleRate < 30 { fail(t.id, "shorter than 30 s (\(file.length) frames)") }
    if failures == 0 { print("OK   \(t.id)") }
}
for extra in [SeaAmbience.id, DroneRenderer.id] {
    let url = dir.appendingPathComponent("\(extra).m4a")
    guard let file = try? AVAudioFile(forReading: url) else { fail(extra, "missing or unreadable \(url.path)"); continue }
    if file.length != AVAudioFramePosition(MasterRenderer.masterDurationSec * MasterRenderer.sampleRate) { fail(extra, "wrong length") }
    if failures == 0 { print("OK   \(extra)") }
}
exit(failures == 0 ? 0 : 1)

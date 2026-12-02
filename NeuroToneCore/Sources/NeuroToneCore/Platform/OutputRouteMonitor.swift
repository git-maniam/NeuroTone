import CoreAudio
import Foundation

/// Best-effort check that the default output is probably headphones (binaural beats need stereo
/// headphones). Non-blocking: the UI shows a dismissible banner, never a hard stop.
public final class OutputRouteMonitor: ObservableObject {
    @Published public private(set) var likelyHeadphones = true
    private var timer: Timer?

    public init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
    }

    deinit { timer?.invalidate() }

    public func refresh() {
        let value = Self.detect()
        if value != likelyHeadphones { likelyHeadphones = value }
    }

    static func detect() -> Bool {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device) == noErr
        else { return true }

        var transport: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyTransportType,
                                          mScope: kAudioObjectPropertyScopeGlobal,
                                          mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &transport) == noErr else { return true }
        guard transport == kAudioDeviceTransportTypeBuiltIn else { return true } // BT/USB/etc: assume headphones

        var source: UInt32 = 0
        addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDataSource,
                                          mScope: kAudioDevicePropertyScopeOutput,
                                          mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &source) == noErr else { return false }
        return source == 0x6864706E // 'hdpn'
    }
}

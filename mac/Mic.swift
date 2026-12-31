import CoreAudio
import Foundation

/// True while any process of the app with this bundle ID is recording. Needs no microphone permission.
func isRecording(bundlePrefix: String) -> Bool {
    let system = AudioObjectID(kAudioObjectSystemObject)
    var a = address(kAudioHardwarePropertyProcessObjectList)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr, size > 0 else { return false }
    var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return false }
    return ids.contains { id in
        read(id, kAudioProcessPropertyIsRunningInput, UInt32(0)) == 1
            && ((read(id, kAudioProcessPropertyBundleID, "" as CFString) as String?)?.hasPrefix(bundlePrefix) ?? false)
    }
}

private func address(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    .init(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
}

private func read<T>(_ id: AudioObjectID, _ s: AudioObjectPropertySelector, _ initial: T) -> T? {
    var a = address(s), value = initial, size = UInt32(MemoryLayout<T>.size)
    let ok = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(id, &a, 0, nil, &size, $0) == noErr }
    return ok ? value : nil
}

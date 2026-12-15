import CoreAudio

struct AudioOutputDevice: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let deviceID: AudioDeviceID

    static let systemDefault = AudioOutputDevice(id: "system-default", name: "系统默认输出", deviceID: 0)
}

enum AudioOutputDevices {
    static func available() -> [AudioOutputDevice] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var byteCount: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &byteCount) == noErr,
              byteCount >= UInt32(MemoryLayout<AudioDeviceID>.size) else { return [.systemDefault] }
        let count = Int(byteCount) / MemoryLayout<AudioDeviceID>.size
        var ids = Array(repeating: AudioDeviceID(0), count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &byteCount, &ids) == noErr else { return [.systemDefault] }

        var devices: [AudioOutputDevice] = [.systemDefault]
        for id in ids {
            var streamAddress = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyStreams,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var streamBytes: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streamAddress, 0, nil, &streamBytes) == noErr, streamBytes > 0 else { continue }
            guard let name = stringProperty(device: id, selector: kAudioObjectPropertyName),
                  let uid = stringProperty(device: id, selector: kAudioDevicePropertyDeviceUID) else { continue }
            devices.append(AudioOutputDevice(id: uid, name: name, deviceID: id))
        }
        return devices
    }

    private static func stringProperty(device: AudioDeviceID, selector: AudioObjectPropertySelector) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value = "" as CFString
        var size = UInt32(MemoryLayout<CFString>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, $0)
        }
        return status == noErr ? value as String : nil
    }
}

import CoreAudio
import CoreBluetooth
import IOBluetooth

/// Decides which headphones Quietdot may talk to, and when.
///
/// Two rules. They must be paired with this Mac, so we never touch someone else's pair.
/// And macOS must already be using them for sound: if Quietdot connects first, macOS shows
/// them as connected but never adds them as a sound output.
@MainActor
final class PairedHeadphones {
    /// Devices that weren't the pair playing sound, and what was playing then. They get another
    /// chance when that changes, for example after switching from other headphones.
    private var refused: [UUID: Set<String>] = [:]

    private struct Known { let name: String, address: String }

    /// Paired devices that are a sound output on this Mac right now.
    private var playing: [Known] {
        let outputs = Self.bluetoothOutputs()
        guard !outputs.isEmpty else { return [] }
        return (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).compactMap { device in
            guard let address = device.addressString, Self.contains(address: address, in: outputs) else { return nil }
            return Known(name: device.name ?? "", address: address)
        }
    }

    /// True while macOS uses any paired Bluetooth device for sound.
    var soundIsConnected: Bool { !playing.isEmpty }

    /// First check, before connecting.
    func mayConnect(to peripheral: CBPeripheral) -> Bool {
        guard let name = peripheral.name else { return false }
        let playing = playing
        guard !isRefused(peripheral.identifier, playing: Set(playing.map(\.address))) else { return false }
        // A renamed pair can still announce its factory name, so that is allowed as far as the second check.
        return !playing.isEmpty && (Self.matches(name: name, pairedNames: playing.map(\.name)) || Self.isFactoryName(name))
    }

    enum Answer { case ours, stranger, cannotTell }

    /// Second check, once connected: is this the very pair that is playing sound here?
    /// A stranger is refused together with the list that ruled it out. Reading the list again
    /// could find the pair already back, and then it would be refused for no reason.
    func check(_ id: UUID?, address: String?, name: String?) -> Answer {
        let playing = playing
        var answer = Self.compare(address: address, pairedAddresses: playing.map(\.address))
        if answer == .cannotTell, !Self.matches(name: name ?? "", pairedNames: playing.map(\.name)) { answer = .stranger }
        if answer == .stranger, let id { refuse(id, playing: Set(playing.map(\.address))) }
        return answer
    }

    /// Leave this one alone until what's playing changes.
    func refuse(_ id: UUID?) {
        if let id { refuse(id, playing: Set(playing.map(\.address))) }
    }

    func refuse(_ id: UUID, playing: Set<String>) { refused[id] = playing }
    func isRefused(_ id: UUID, playing: Set<String>) -> Bool { refused[id] == playing }

    // MARK: Plain rules, covered by tests

    nonisolated static func isFactoryName(_ name: String) -> Bool {
        name.hasPrefix("Nothing ") || name.hasPrefix("CMF ") || ["Ear (2)", "Buds Pro", "Neckband Pro"].contains(name)
    }

    nonisolated static func matches(name: String, pairedNames: [String]) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return !name.isEmpty && pairedNames.contains { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == name }
    }

    nonisolated static func plain(_ address: String) -> String { address.lowercased().filter(\.isHexDigit) }

    nonisolated static func compare(address: String?, pairedAddresses: [String]) -> Answer {
        guard let address, plain(address).count == 12 else { return .cannotTell }
        return pairedAddresses.contains { plain($0) == plain(address) } ? .ours : .stranger
    }

    /// macOS names a Bluetooth sound output after its address, such as "AA-BB-CC-DD-EE-FF:output".
    nonisolated static func contains(address: String, in outputs: [String]) -> Bool {
        let address = plain(address)
        return address.count == 12 && outputs.contains { plain(String($0.prefix(17))) == address }
    }

    // MARK: Sound outputs

    /// Only reads the list. Never opens a device or the microphone.
    nonisolated private static func bluetoothOutputs() -> [String] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var list = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == noErr, size > 0 else { return [] }
        var devices = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &list, 0, nil, &size, &devices) == noErr else { return [] }
        return devices.compactMap { device in
            var kind = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyTransportType, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            var transport: UInt32 = 0, transportSize = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(device, &kind, 0, nil, &transportSize, &transport) == noErr,
                  transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE else { return nil }
            var streams = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
            var streamSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(device, &streams, 0, nil, &streamSize) == noErr, streamSize > 0 else { return nil }
            var name = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceUID, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            var uid: Unmanaged<CFString>?, uidSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            guard AudioObjectGetPropertyData(device, &name, 0, nil, &uidSize, &uid) == noErr else { return nil }
            return uid?.takeRetainedValue() as String?
        }
    }
}

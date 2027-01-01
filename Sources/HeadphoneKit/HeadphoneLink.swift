import AppKit
import CoreBluetooth
import Foundation
import HeadphoneShared
import os
@_exported import SwiftNothingEar

/// Holds the one connection to the headphones.
/// `mode` only ever changes when the headphones report it, never when we send a command.
@MainActor
public final class HeadphoneLink: ObservableObject {
    @Published public private(set) var status = "Looking for your headphones"
    @Published public private(set) var model: String?
    /// What the connected pair is and can do.
    @Published public private(set) var product: Product?
    /// For earbuds, the side that runs out first.
    @Published public private(set) var battery: Int?
    @Published public private(set) var buds: Buds?
    @Published public private(set) var mode: NoiseCancellationMode?
    @Published public private(set) var eq: EQPreset?
    /// Nil until the headphones have said.
    @Published public private(set) var earDetection: Bool?
    @Published public private(set) var waiting = false
    /// Only about a change that wasn't confirmed. Connection trouble is in `trouble`.
    @Published public private(set) var problem: String?
    /// Meaningful while not connected.
    @Published public private(set) var trouble = Trouble.searching
    private var failedAttempts = 0
    private var missedChecks = 0
    private var soundWasConnected = false
    /// Called whenever the headphones answer, changed or not.
    public var onAnswer: (() -> Void)?

    private var device: Device!
    private var deviceModel: DeviceModel?
    private let ours = PairedHeadphones()
    private var pending: PendingMode?
    /// The connected pair, as it gave it. Never written to the log.
    private var address: String?
    private var sendCount = 0
    private var searchingSince = Date.now
    private var lastHeard = Date.distantPast
    private var attempt: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    /// The headphones sometimes open and drop the link over and over. Starting again is faster than waiting.
    private static let attemptLimit = Duration.seconds(5)

    /// Called after anything shown on screen may have changed.
    public var onChange: (() -> Void)?

    public init() {
        device = Device(Callback(
            onDiscover: { [weak self] peripheral in
                guard let self, self.ours.mayConnect(to: peripheral) else { return }
                self.device.connect(to: peripheral)
                self.limitAttempt()
            },
            onConnect: { [weak self] in self?.connected($0) },
            onDisconnect: { [weak self] _ in self?.disconnected() },
            onUpdateBattery: { [weak self] in self?.updateBattery($0) },
            onUpdateANCMode: { [weak self] in self?.updateMode($0) },
            onUpdateSpatialAudio: { _ in },
            onUpdateEnhancedBass: { _ in },
            onUpdateEQPreset: { [weak self] in self?.updateEQ($0) },
            onUpdateDeviceSettings: { _ in },
            onUpdateRingBuds: { _ in },
            onError: { [weak self] in self?.failed($0) }
        ))
        device.mayConnect = { [ours] in ours.mayConnect(to: $0) }
        device.onEarDetection = { [weak self] in self?.updateEarDetection($0) }
        TestLog.write("app started, \(TestLog.setup)")
        Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                // Sound first. Without it, stay away so macOS can connect them properly.
                guard self.ours.soundIsConnected else {
                    if self.soundWasConnected {
                        self.soundWasConnected = false
                        TestLog.write("no longer a sound output, letting go")
                        if self.trouble == .notSupported { self.setTrouble(.searching) }
                    }
                    if self.device.connectionStatus == .scanning { self.device.stopScanning() } else if self.device.connectionStatus != .disconnected { self.device.disconnect() }
                    continue
                }
                // Another paired device may still be playing. Ours has to be the one, or macOS can't take it back.
                if self.isConnected, self.ours.check(self.device.currentPeripheralIdentifier, address: self.address, name: self.device.currentPeripheralName) == .stranger {
                    TestLog.write("this pair is no longer a sound output, letting go")
                    self.device.disconnect()
                    continue
                }
                if !self.soundWasConnected { self.soundWasConnected = true; self.searchingSince = .now; TestLog.write("headphones are a sound output") }
                if self.device.connectionStatus == .disconnected { self.device.startScanning() }
                // Searching again means Bluetooth itself is fine.
                if self.device.connectionStatus == .scanning, [.bluetoothOff, .needsPermission, .permissionDenied].contains(self.trouble) {
                    self.setTrouble(.searching)
                }
            }
        }
        // Keeps the battery current and notices a link that has silently died.
        Task { [weak self] in
            while !Task.isCancelled {
                // Changes made on the headphones or a phone are not always announced, so ask.
                try? await Task.sleep(for: .seconds(20))
                guard let self else { return }
                await self.checkLink("routine check")
            }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                TestLog.write("Mac woke up")
                if !self.isConnected { self.searchingSince = .now }
                await self.checkLink("after wake")
            }
        }
    }

    /// Let go of the headphones properly, so the next connection is quick.
    public func disconnect() { device.disconnect() }

    private func limitAttempt() {
        attempt?.cancel()
        attempt = Task { [weak self] in
            try? await Task.sleep(for: Self.attemptLimit)
            guard !Task.isCancelled, let self, !self.isConnected else { return }
            TestLog.write("gave up on this attempt, searching again")
            self.device.disconnect()
        }
    }

    private func checkLink(_ reason: String) async {
        guard isConnected else { return }
        let asked = Date.now
        device.refreshStatus()
        try? await Task.sleep(for: .seconds(3))
        guard isConnected, lastHeard < asked else { missedChecks = 0; return }
        missedChecks += 1
        guard missedChecks >= 2 else { return await checkLink(reason) }
        missedChecks = 0
        TestLog.write("no answer \(reason), reconnecting")
        device.disconnect()
    }

    public var isConnected: Bool { model != nil }

    public var nextMode: NoiseCancellationMode {
        switch mode {
        case .active: .transparent
        case .transparent: .off
        default: .active(.high)
        }
    }

    public func switchMode() { send(nextMode) }

    /// Noise cancellation at the strength the person last used.
    public func setQuiet() { send(.active(lastLevel)) }
    public func setOpen() { send(.transparent) }
    public func setOff() { send(.off) }

    public func setEQ(_ preset: EQPreset) {
        guard isConnected else { return }
        TestLog.write("sent EQ \(preset.displayName)")
        device.setEQPreset(preset)
        askAgain { $0.eq != preset }
    }

    public func setEarDetection(_ on: Bool) {
        guard isConnected else { return }
        TestLog.write("sent ear detection \(on ? "on" : "off")")
        device.setInEarDetection(on)
        askAgain { $0.earDetection != on }
    }

    /// Not every product says when a change has happened, so ask once if there's no word soon.
    private func askAgain(if stillWaiting: @escaping (HeadphoneLink) -> Bool) {
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard let self, self.isConnected, stillWaiting(self) else { return }
            self.device.refreshStatus()
        }
    }

    private func updateEarDetection(_ on: Bool) {
        lastHeard = .now
        let changed = earDetection != on
        earDetection = on
        onAnswer?()
        guard changed else { return }
        onChange?()
        TestLog.write("headphones report ear detection \(on ? "on" : "off")")
    }

    private var lastLevel: NoiseCancellationMode.Active {
        get {
            Strength.pick(saved: UserDefaults.standard.string(forKey: Strength.key(for: deviceModel)),
                          offered: deviceModel.map(NoiseCancellationMode.Active.allSupported) ?? NoiseCancellationMode.Active.allCases)
        }
        set { UserDefaults.standard.set(Strength.name(newValue), forKey: Strength.key(for: deviceModel)) }
    }

    private func updateEQ(_ value: EQPreset?) {
        guard let value else { return }
        lastHeard = .now
        let changed = eq != value
        eq = value
        onAnswer?()
        guard changed else { return }
        onChange?()
        TestLog.write("headphones report EQ \(value.displayName)")
    }

    /// Run with --self-test: switches through every mode three times, then restores the original.
    public func selfTest() async {
        for _ in 0..<40 where mode == nil { try? await Task.sleep(for: .milliseconds(500)) }
        guard let original = mode, let pair = device.currentPeripheralIdentifier else { TestLog.write("self-test: never connected"); return }
        try? await Task.sleep(for: .seconds(2))
        var passed = 0
        let targets: [NoiseCancellationMode] = [.active(.high), .transparent, .off]
        // Another pair may take over halfway. Never test it, or give it the first pair's mode.
        var samePair: Bool { isConnected && device.currentPeripheralIdentifier == pair }
        for target in targets + targets + targets {
            guard samePair else { break }
            if await check(target) { passed += 1 }
        }
        for _ in 0..<40 where !samePair { try? await Task.sleep(for: .milliseconds(500)) }
        var restored = false
        if samePair { restored = await check(original) && samePair }
        TestLog.write("self-test: \(passed)/9 confirmed, original mode restored: \(restored)")
    }

    private func check(_ target: NoiseCancellationMode) async -> Bool {
        send(target)
        for _ in 0..<25 {
            try? await Task.sleep(for: .milliseconds(100))
            if !waiting { break }
        }
        try? await Task.sleep(for: .seconds(1))
        let matched = mode == target && !waiting
        if !matched { TestLog.write("self-test: MISMATCH, wanted \(target.label)") }
        return matched
    }

    private func send(_ target: NoiseCancellationMode) {
        sendCount += 1
        let thisSend = sendCount
        pending = PendingMode(target: target, sentAt: .now, anyStrength: Strength.isUncertain(deviceModel))
        waiting = true
        problem = nil
        TestLog.write("sent \(target.label)")
        device.setNoiseCancellationMode(target)
        askAgain { $0.waiting && $0.sendCount == thisSend }
        Task {
            try? await Task.sleep(for: .seconds(5))
            guard waiting, thisSend == sendCount else { return }
            waiting = false
            guard isConnected else { return }
            problem = "The headphones didn't confirm the change."
            TestLog.write("NOT confirmed within 5s: \(target.label)")
        }
    }

    private func connected(_ result: Result<DeviceInfo, Error>) {
        switch result {
        case .success(let info):
            let answer = ours.check(device.currentPeripheralIdentifier, address: info.bluetoothAddress, name: device.currentPeripheralName)
            guard answer != .stranger else {
                // Someone else's headphones, or a pair of ours that isn't playing here. Let go.
                TestLog.write("not the pair playing sound here, leaving them alone")
                device.disconnect()
                return
            }
            guard let product = Product(info.model) else {
                TestLog.write("\(info.model.displayName) has no noise control, not supported")
                ours.refuse(device.currentPeripheralIdentifier)
                setTrouble(.notSupported)
                device.disconnect()
                return
            }
            self.product = product
            deviceModel = info.model
            TestLog.write(answer == .ours ? "confirmed as paired with this Mac" : "matched by name only")
            address = info.bluetoothAddress
            model = info.model.displayName
            status = "Connected"
            problem = nil
            attempt?.cancel()
            lastHeard = .now
            failedAttempts = 0
            trouble = .searching
            onChange?()
            let took = String(format: "%.1f", Date.now.timeIntervalSince(searchingSince))
            TestLog.write("connected in \(took)s: \(info.model.displayName), firmware \(info.firmwareVersion ?? "unknown")")
        case .failure(let error):
            status = "Looking for your headphones"
            // They were found but won't let us in. Once is common; three in a row needs help.
            failedAttempts += 1
            if failedAttempts >= 3 { setTrouble(.cannotConnect) }
            TestLog.write("connect failed: \(error)")
        }
    }

    private func disconnected() {
        attempt?.cancel()
        searchingSince = .now
        model = nil; product = nil; deviceModel = nil; battery = nil; buds = nil; mode = nil; eq = nil; earDetection = nil; waiting = false
        address = nil; pending = nil; problem = nil
        status = "Looking for your headphones"
        TestLog.write("disconnected")
        onChange?()
    }

    private func updateBattery(_ value: Battery?) {
        guard let value else { return }
        lastHeard = .now
        let percent: Int?, sides: Buds?
        switch value {
        case .single(let level):
            percent = min(max(level.level, 0), 100); sides = nil
        case .budsWithCase(let box, let left, let right):
            let now = Buds(left: left, right: right, box: box)
            percent = now.lowest; sides = now
        }
        guard battery != percent || buds != sides else { return }
        battery = percent
        buds = sides
        onChange?()
        TestLog.write("battery \(sides?.long() ?? percent.map { "\($0)%" } ?? "unknown")")
    }

    private func updateMode(_ value: NoiseCancellationMode?) {
        guard let value else { return }
        lastHeard = .now
        if case .active(let level) = value { lastLevel = level }
        let changed = mode != value
        // A routine check can answer with the old mode just after a tap. Only the mode asked for counts.
        let answered = pending.flatMap { $0.isConfirmed(by: value) ? $0.sentAt : nil }
        mode = value
        if answered != nil { pending = nil; waiting = false }
        if changed || answered != nil { problem = nil }
        onAnswer?()
        guard changed || answered != nil else { return }
        onChange?()
        let note = answered.map { " (\(Int(Date.now.timeIntervalSince($0) * 1000)) ms after send)" } ?? " (changed elsewhere)"
        TestLog.write("headphones report \(value.label)\(note)")
    }

    private func failed(_ error: ConnectionError) {
        // A failed command keeps waiting, so the person is told when it isn't confirmed in time.
        if case .bluetooth = error { waiting = false }
        switch error {
        case .bluetooth(.poweredOff): setTrouble(.bluetoothOff)
        case .bluetooth(.unauthorized): setTrouble(.permissionDenied)
        case .bluetooth(.unavailable):
            // Normal for a moment at launch, or macOS is still asking for permission.
            if CBCentralManager.authorization == .notDetermined { setTrouble(.needsPermission) }
        default:
            TestLog.write("error: \(error)")
        }
    }

    private func setTrouble(_ next: Trouble) {
        guard next != trouble else { return }
        trouble = next
        TestLog.write("trouble: \(next.rawValue)")
        onChange?()
    }
}

/// A mode change the headphones have not confirmed yet.
struct PendingMode {
    let target: NoiseCancellationMode
    let sentAt: Date
    var anyStrength = false

    func isConfirmed(by reported: NoiseCancellationMode) -> Bool {
        if anyStrength, case .active = target, case .active = reported { return true }
        return reported == target
    }
}

extension NoiseCancellationMode {
    public var label: String {
        switch self {
        case .active(let level): "Noise cancellation, \(level.displayName.lowercased())"
        case .transparent: "Transparency"
        case .off: "Off"
        }
    }
}

/// Small local log for finding problems. Never write serial numbers, addresses or device names here.
public enum TestLog {
    private static let system = os.Logger(subsystem: "blog.ryanperera.quietdot", category: "app")
    public static let url = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Logs/Quietdot/quietdot.log")
    /// Which version is running on what kind of Mac. Nothing that says whose.
    static var setup: String {
        #if arch(arm64)
        let chip = "Apple silicon"
        #else
        let chip = "Intel"
        #endif
        let system = ProcessInfo.processInfo.operatingSystemVersion
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        return "version \(version), macOS \(system.majorVersion).\(system.minorVersion).\(system.patchVersion), \(chip)"
    }

    /// About a week or more of normal use. Older lines are dropped.
    static let limit = 256 * 1024

    public static func write(_ line: String) {
        system.info("\(line, privacy: .public)")
        write(line, to: url, limit: limit)
    }

    static func write(_ line: String, to url: URL, limit: Int) {
        let files = FileManager.default, text = Data("\(Date.now.ISO8601Format()) \(line)\n".utf8)
        try? files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !files.fileExists(atPath: url.path) {
            // Only this Mac user may read it.
            files.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        if let size = (try? files.attributesOfItem(atPath: url.path))?[.size] as? Int, size > limit, let old = try? Data(contentsOf: url) {
            let recent = old.suffix(limit / 2), start = recent.firstIndex(of: 0x0A).map { recent.index(after: $0) } ?? recent.startIndex
            try? Data(recent[start...]).write(to: url)
            try? files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: text)
    }
}

import Foundation

public enum NoiseMode: String, Codable, CaseIterable, Sendable {
    case quiet, open, off

    public var word: String {
        switch self { case .quiet: "Quiet"; case .open: "Open"; case .off: "Off" }
    }
    /// What VoiceOver reads. Starts with the word on screen, so Voice Control works too.
    public var spokenName: String {
        switch self {
        case .quiet: "Quiet, noise cancellation"
        case .open: "Open, transparency"
        case .off: "Off"
        }
    }
}

public enum Sound: String, Codable, CaseIterable, Sendable {
    case balanced, moreBass, moreTreble, voice, instrument, immersion, pop, rock, electronic, vocals, classical, advanced

    /// What Headphone (1) offers. Also used before the headphones have said what they are.
    public static let usual: [Sound] = [.balanced, .moreBass, .moreTreble, .voice, .advanced]

    public var word: String {
        switch self {
        case .balanced: "Balanced"
        case .moreBass: "More bass"
        case .moreTreble: "More treble"
        case .voice: "Voice"
        case .instrument: "Instrument"
        case .immersion: "Immersion"
        case .pop: "Pop"
        case .rock: "Rock"
        case .electronic: "Electronic"
        case .vocals: "Vocals"
        case .classical: "Classical"
        case .advanced: "Advanced"
        }
    }

    /// Long words are shortened when there are more than five to fit in one row.
    public func word(among count: Int) -> String {
        guard count > 5 else { return word }
        return switch self { case .moreBass: "Bass"; case .moreTreble: "Treble"; default: word }
    }
}

/// What the background app last heard from the headphones. The widget only ever displays this.
public struct HeadphoneState: Codable, Equatable, Sendable {
    public var connected: Bool
    /// For earbuds, the side that runs out first.
    public var battery: Int?
    /// Only for earbuds.
    public var buds: Buds?
    /// The connected pair, or the last one while not connected. Nil until there has been one.
    public var product: Product?
    public var mode: NoiseMode?
    public var sound: Sound?
    /// Whether the headphones notice being taken off. Nil until they have said.
    public var earDetection: Bool?
    /// Meaningful while not connected.
    public var trouble: Trouble
    /// Goes up each time the headphones confirm a new mode. Drives the pulse.
    public var confirmed: Int

    public init(connected: Bool = false, battery: Int? = nil, buds: Buds? = nil, product: Product? = nil, mode: NoiseMode? = nil, sound: Sound? = nil, earDetection: Bool? = nil, trouble: Trouble = .searching, confirmed: Int = 0) {
        self.connected = connected
        self.battery = battery
        self.buds = buds
        self.product = product
        self.mode = mode
        self.sound = sound
        self.earDetection = earDetection
        self.trouble = trouble
        self.confirmed = confirmed
    }

    public var sounds: [Sound] { product?.sounds ?? Sound.usual }
    public var isLow: Bool { (battery ?? 100) <= Self.lowLevel }
    public static let lowLevel = 15
}

/// Small shared store both the app and the widget may read.
/// It is one named settings file, not an app group, because app groups need an Apple team and the download has none.
public enum SharedStore {
    private static var defaults: UserDefaults? {
        guard let name = Bundle.main.object(forInfoDictionaryKey: "SharedSettings") as? String else { return nil }
        return UserDefaults(suiteName: name)
    }

    public static func load() -> HeadphoneState { load(from: defaults) }

    static func load(from defaults: UserDefaults?) -> HeadphoneState {
        guard let data = defaults?.data(forKey: "state.v3"),
              let state = try? JSONDecoder().decode(HeadphoneState.self, from: data) else { return .init(trouble: .appClosed) }
        return state
    }

    /// True when this replaced something different, including what the widget wrote itself.
    @discardableResult
    public static func save(_ state: HeadphoneState) -> Bool { save(state, in: defaults) }

    @discardableResult
    static func save(_ state: HeadphoneState, in defaults: UserDefaults?) -> Bool {
        guard let defaults, let data = try? JSONEncoder().encode(state) else { return false }
        let replaced = load(from: defaults) != state
        defaults.set(data, forKey: "state.v3")
        return replaced
    }

    /// The app counts every tap it hears, so the widget can tell "app closed" from "headphones slow".
    public static var tapsHeard: Int {
        get { defaults?.integer(forKey: "tapsHeard") ?? 0 }
        set { defaults?.set(newValue, forKey: "tapsHeard") }
    }

    /// Goes up with every answer from the headphones, so a tap can wait for a fresh one.
    public static var answers: Int {
        get { defaults?.integer(forKey: "answers") ?? 0 }
        set { defaults?.set(newValue, forKey: "answers") }
    }
}

/// A tap sent from the widget to the app.
public enum Tap: Equatable, Sendable {
    case mode(NoiseMode)
    case sound(Sound)
    case earDetection(Bool)

    private static let prefix = "blog.ryanperera.quietdot."
    private static let all = NoiseMode.allCases.map(Tap.mode) + Sound.allCases.map(Tap.sound) + [.earDetection(true), .earDetection(false)]
    nonisolated(unsafe) private static var handler: (@MainActor (Tap) -> Void)?

    private var name: String {
        switch self {
        case .mode(let mode): Self.prefix + "mode." + mode.rawValue
        case .sound(let sound): Self.prefix + "sound." + sound.rawValue
        case .earDetection(let on): Self.prefix + "ear." + (on ? "on" : "off")
        }
    }

    public func isDone(in state: HeadphoneState) -> Bool {
        switch self {
        case .mode(let mode): state.mode == mode
        case .sound(let sound): state.sound == sound
        case .earDetection(let on): state.earDetection == on
        }
    }

    /// Sends the tap and waits for the headphones to confirm it, so the widget never shows a guess.
    public func sendAndWait() async {
        // Always send, even if the widget already shows this: it may be out of date.
        let heard = SharedStore.tapsHeard, answers = SharedStore.answers
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true)
        for _ in 0..<100 {
            try? await Task.sleep(for: .milliseconds(20))
            if SharedStore.answers != answers, isDone(in: SharedStore.load()) { return }
        }
        // Nobody picked it up: the app is closed. Say so instead of showing an old mode.
        if SharedStore.tapsHeard == heard {
            let last = SharedStore.load()
            SharedStore.save(HeadphoneState(product: last.product, trouble: .appClosed, confirmed: last.confirmed))
        }
    }

    @MainActor public static func listen(_ action: @escaping @MainActor (Tap) -> Void) {
        handler = action
        for tap in all {
            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(), nil,
                { _, _, name, _, _ in
                    guard let raw = name?.rawValue as String?, let tap = Tap.all.first(where: { $0.name == raw }) else { return }
                    DispatchQueue.main.async { MainActor.assumeIsolated { Tap.handler?(tap) } }
                },
                tap.name as CFString, nil, .deliverImmediately)
        }
    }
}

import HeadphoneShared
import SwiftNothingEar

extension Product {
    /// Nil for products without noise control. The widget is built around that switch, so they aren't supported yet.
    public init?(_ model: DeviceModel) {
        guard model.supportsNoiseCancellation else { return nil }
        let offered = EQPreset.allSupported(by: model).compactMap(Sound.init)
        let shape: Shape, tested: Bool
        switch model {
        case .headphone1: shape = .headphone1; tested = true
        case .headphone1Pro, .headphoneA, .cmfHeadphonePro: shape = .overEar; tested = false
        case .cmfNeckbandPro: shape = .neckband; tested = false
        default: shape = .earbuds; tested = false
        }
        self.init(name: model.displayName, shape: shape, sounds: Sound.allCases.filter(offered.contains), tested: tested)
    }
}

extension Sound {
    public init?(_ preset: EQPreset) {
        guard let match = Sound.allCases.first(where: { $0.preset == preset }) else { return nil }
        self = match
    }

    public var preset: EQPreset {
        switch self {
        case .balanced: .balanced
        case .moreBass: .moreBass
        case .moreTreble: .moreTreble
        case .voice: .voice
        case .instrument: .newInstrument
        case .immersion: .immersionBoost
        case .pop: .pop
        case .rock: .rock
        case .electronic: .electronic
        case .vocals: .enhanceVocals
        case .classical: .classical
        case .advanced: .advanced
        }
    }
}

extension Buds {
    /// A part that isn't connected reports nothing useful, so it is left out rather than shown as empty.
    init(left: BatteryLevel, right: BatteryLevel, box: BatteryLevel) {
        func level(_ part: BatteryLevel) -> Int? { part.isConnected && (0...100).contains(part.level) ? part.level : nil }
        self.init(left: level(left), right: level(right), box: level(box))
    }
}

/// How strong noise cancelling should be: what was last used, if this product has it, otherwise the strongest it has.
enum Strength {
    static func name(_ level: NoiseCancellationMode.Active) -> String {
        switch level { case .low: "low"; case .mid: "mid"; case .high: "high"; case .adaptive: "adaptive" }
    }

    /// Headphone (1) keeps the name it always had, so nobody's choice is lost.
    static func key(for model: DeviceModel?) -> String {
        guard let model else { return "noiseLevel" }
        if case .headphone1 = model { return "noiseLevel" }
        return "noiseLevel." + model.code
    }

    static func pick(saved: String?, offered: [NoiseCancellationMode.Active]) -> NoiseCancellationMode.Active {
        offered.first { name($0) == saved } ?? .high
    }

    /// The library isn't sure which strengths these have, so any strength counts as quiet.
    static func isUncertain(_ model: DeviceModel?) -> Bool {
        switch model { case .cmfBuds, .cmfBuds2a: true; default: false }
    }
}

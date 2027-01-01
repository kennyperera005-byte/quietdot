import Foundation
@testable import HeadphoneKit
@testable import HeadphoneShared
@testable import SwiftNothingEar
import Testing

private let withNoiseControl: [DeviceModel] = [
    .ear1(.black), .ear2(.black), .ear3(.black), .ear3A(.black), .earNote, .ear(.black), .earA(.black),
    .headphone1(.black), .headphone1Pro(.black), .headphoneA(.black),
    .cmfBuds(.black), .cmfBudsNeo(.orange), .cmfBudsPro(.black), .cmfBuds2a(.orange), .cmfBuds2(.orange),
    .cmfBuds2Plus(.blue), .cmfBudsPro2(.black), .cmfNeckbandPro(.black), .cmfHeadphonePro(.darkGrey)
]
private let without: [DeviceModel] = [.earStick, .earOpen(.white), .cmfClipPro(.coral), .cmfSpeakerS(.white), .cmfSpeakerM(.white)]

@Suite struct Products {
    @Test func nineteenAreSupported() {
        #expect(Set(withNoiseControl.map(\.code)).count == 19)
        #expect(withNoiseControl.allSatisfy { Product($0) != nil })
        #expect(without.allSatisfy { Product($0) == nil })
    }

    @Test func onlyHeadphone1IsCalledTested() {
        #expect(withNoiseControl.filter { Product($0)?.tested == true }.map(\.code) == ["B170"])
        #expect(withNoiseControl.filter { Product($0)?.shape == .headphone1 }.map(\.code) == ["B170"], "the photo is of a Headphone (1)")
    }

    @Test(arguments: withNoiseControl) func everySoundShownCanBeSentAndReadBack(model: DeviceModel) throws {
        let sounds = try #require(Product(model)).sounds
        #expect((4...6).contains(sounds.count))
        #expect(Set(sounds.map { $0.word(among: sounds.count) }).count == sounds.count)
        for sound in sounds {
            #expect(Sound(sound.preset) == sound)
            guard sound != .advanced else { continue } // A separate switch on the headphones.
            let value = try #require(sound.preset.rawValue8(for: model))
            #expect(EQPreset.from8BitValue(value, for: model) == sound.preset)
        }
    }

    @Test(arguments: Product.Shape.allCases, ["", "Xray", "Tint"]) func everyPictureIsThere(shape: Product.Shape, look: String) throws {
        let assets = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../App/Shared/Assets.xcassets/\(shape.picture)\(look).imageset")
        let files = try FileManager.default.contentsOfDirectory(atPath: assets.path)
        #expect(files.contains { $0.hasSuffix(".png") })
    }

    @Test func headphone1IsUnchanged() {
        #expect(Product(.headphone1(.black))?.sounds == Sound.usual)
        #expect(Sound.usual.map { $0.word(among: 5) } == ["Balanced", "More bass", "More treble", "Voice", "Advanced"])
        #expect(Strength.key(for: .headphone1(.grey)) == "noiseLevel")
    }

    @Test(arguments: withNoiseControl) func quietUsesAStrengthTheProductHas(model: DeviceModel) {
        let offered = NoiseCancellationMode.Active.allSupported(by: model)
        for saved in [nil, "low", "mid", "high", "adaptive", "nonsense"] {
            #expect(offered.contains(Strength.pick(saved: saved, offered: offered)))
        }
        #expect(Strength.pick(saved: "low", offered: offered) == .low)
    }

    @Test func anyStrengthCountsOnlyWhenAsked() {
        let change = PendingMode(target: .active(.high), sentAt: .now, anyStrength: true)
        #expect(change.isConfirmed(by: .active(.low)) && !change.isConfirmed(by: .off))
        #expect(!PendingMode(target: .off, sentAt: .now, anyStrength: true).isConfirmed(by: .active(.low)))
    }
}

@Suite struct EarbudBattery {
    private func level(_ n: Int, _ on: Bool = true) -> BatteryLevel { BatteryLevel(level: n, isCharging: false, isConnected: on) }

    @Test func theLowerSideCountsAndTheCaseDoesNot() {
        let buds = Buds(left: level(80), right: level(14), box: level(3))
        #expect(buds.lowest == 14 && buds.short == "L 80  R 14" && buds.long() == "left 80%, right 14%, case 3%")
        #expect(HeadphoneState(battery: buds.lowest).isLow)
    }

    @Test func aMissingSideIsNotShownAsEmpty() {
        let one = Buds(left: level(50), right: .disconnected, box: .disconnected)
        #expect(one.lowest == 50 && one.short == "L 50%" && one.long() == "left 50%")
        let none = Buds(left: .disconnected, right: .disconnected, box: level(127))
        #expect(none == Buds() && none.short == nil && none.long() == nil)
    }

    @Test func matchingSidesShowOneNumber() { #expect(Buds(left: 90, right: 90, box: 10).short == "90%") }
}

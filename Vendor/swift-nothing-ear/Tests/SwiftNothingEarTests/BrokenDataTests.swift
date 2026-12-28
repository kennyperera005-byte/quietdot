import XCTest
@testable import SwiftNothingEar

/// Added for Quietdot. Bluetooth data comes from outside, so no message may crash the app.
@MainActor
final class BrokenDataTests: XCTestCase {
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private let commands: [UInt16] = [
        0x404C, 0xE003, 0x401E, 0x6003, 0xE001, 0x4007, 0x4044, 0xE00D, 0x404E, 0x401F, 0x4050, 0x4042, 0x4018,
        0x400E, 0x4041, 0x4017, 0x4020, 0x4006, 0x404F, 0x4002, 0x4072, 0x700F, 0x7010, 0x704F
    ]
    private let models: [DeviceModel?] = [nil, .headphone1(.black), .ear(.black), .earNote, .cmfBuds2(.darkGrey), .cmfSpeakerS(.darkGrey), .headphone1Pro(.black)]

    private func makeDevice(_ model: DeviceModel?) -> Device {
        let device = Device(Callback(
            onDiscover: { _ in }, onConnect: { _ in }, onDisconnect: { _ in }, onUpdateBattery: { _ in },
            onUpdateANCMode: { _ in }, onUpdateSpatialAudio: { _ in }, onUpdateEnhancedBass: { _ in },
            onUpdateEQPreset: { _ in }, onUpdateDeviceSettings: { _ in }, onUpdateRingBuds: { _ in }, onError: { _ in }
        ), initializesBluetooth: false)
        if let model { device.setEffectiveModelOverride(model) }
        return device
    }

    func testRandomMessagesNeverCrash() {
        var dice = Dice(state: 20_261_227)
        for model in models {
            let device = makeDevice(model)
            for command in commands {
                for _ in 0..<250 {
                    let length = Int.random(in: 0...40, using: &dice)
                    var payload = (0..<length).map { _ in UInt8.random(in: 0...255, using: &dice) }
                    // Counts that promise more than is there are the likeliest to go wrong.
                    if !payload.isEmpty, Bool.random(using: &dice) { payload[0] = [0, 1, 2, 3, 8, 127, 255].randomElement(using: &dice)! }
                    device.processResponse(Data([0x55, 0x60, 0x01, UInt8(command & 0xFF), UInt8(command >> 8), UInt8(length), 0, 1] + payload))
                }
            }
        }
    }

    func testImpossibleEqualizerNumbersNeverCrash() {
        func parsed(_ gain: Float, band: Int) -> EQPresetCustom? {
            var payload: [UInt8] = [3, 0, 0, 0, 0]
            for id in 0..<3 {
                let bits = (id == band ? gain : 2).bitPattern
                payload += [UInt8(id)] + (0..<4).map { UInt8((bits >> ($0 * 8)) & 0xFF) } + [UInt8](repeating: 0, count: 8)
            }
            let message: [UInt8] = [0x55, 0x60, 0x01, 0x44, 0x40, UInt8(payload.count), 0, 1] + payload
            makeDevice(.headphone1(.black)).processResponse(Data(message))
            return BluetoothResponse(data: message)?.parseCustomEQPreset()
        }

        for band in 0..<3 {
            for gain in [Float.nan, .infinity, -.infinity] { XCTAssertNil(parsed(gain, band: band)) }
            for (gain, expected) in [(Float.greatestFiniteMagnitude, 6), (-.greatestFiniteMagnitude, -6), (3, 3)] {
                guard let result = parsed(gain, band: band) else { XCTFail("A usable gain was refused"); continue }
                XCTAssertEqual([result.bass, result.mid, result.treble][band], expected)
            }
        }
    }

    func testCutOffAndOversizedMessagesNeverCrash() {
        for model in models {
            let device = makeDevice(model)
            for command in commands {
                let whole: [UInt8] = [0x55, 0x60, 0x01, UInt8(command & 0xFF), UInt8(command >> 8), 24, 0, 1] + [UInt8](repeating: 0xFF, count: 24)
                for end in 0...whole.count { device.processResponse(Data(whole[0..<end])) }
                for claimed in [0, 1, 2, 3, 4, 200, 255] as [UInt8] {
                    var lying = whole; lying[5] = claimed
                    device.processResponse(Data(lying))
                }
            }
        }
    }
}

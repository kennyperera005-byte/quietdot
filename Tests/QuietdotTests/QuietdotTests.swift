import Foundation
@testable import HeadphoneKit
@testable import HeadphoneShared
import Testing

@Suite struct Contrast {
    static func luminance(_ c: Design.RGB) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    static func mix(_ top: Design.RGB, _ strength: Double, over base: Design.RGB) -> Design.RGB {
        .init(top.r * strength + base.r * (1 - strength), top.g * strength + base.g * (1 - strength), top.b * strength + base.b * (1 - strength))
    }

    static func ratio(_ one: Design.RGB, _ two: Design.RGB) -> Double {
        let a = luminance(one), b = luminance(two)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    @Test(arguments: [false, true]) func allTextIsReadable(dark: Bool) {
        let ground = Design.ground(dark: dark), ink = Design.ink(dark: dark)
        #expect(Self.ratio(ink, ground) >= 4.5, "battery and chosen mode")
        #expect(Self.ratio(Self.mix(ink, Design.quiet, over: ground), ground) >= 4.5, "modes and sounds not chosen")
        #expect(Self.ratio(Self.mix(ink, Design.help, over: ground), ground) >= 4.5, "help")
        #expect(Self.ratio(Design.red(dark: dark), ground) >= 4.5, "low battery")
        let track = Self.mix(ink, Design.track, over: ground)
        #expect(Self.ratio(Self.mix(ink, Design.help, over: track), track) >= 4.5, "modes on the sliding control")
        #expect(Self.ratio(ink, track) >= 3, "the pill against its track")
    }
}

@Suite struct Messages {
    @Test(arguments: Trouble.allCases) func everyProblemSaysWhatToDo(trouble: Trouble) {
        #expect(!trouble.title.isEmpty && trouble.title.count <= 16, "too long for the small widget")
        #expect(!trouble.shortHelp.isEmpty && trouble.shortHelp.count <= 20)
        #expect(trouble.help.hasSuffix(".") && trouble.help.count <= 75, "too long for the wide widget")
        #expect(!trouble.steps.isEmpty && trouble.steps.allSatisfy { $0.hasSuffix(".") })
    }

    @Test func settingsLinksOpenSystemSettings() {
        for link in Trouble.allCases.compactMap(\.settingsLink) { #expect(link.scheme == "x-apple.systempreferences") }
        #expect(Trouble.permissionDenied.settingsLink?.absoluteString.contains("Privacy_Bluetooth") == true)
    }
}

@Suite struct Spoken {
    @Test(arguments: NoiseMode.allCases) func voiceControlCanUseTheWordOnScreen(mode: NoiseMode) {
        #expect(mode.spokenName.hasPrefix(mode.word))
    }
}

@Suite struct State {
    @Test func survivesSaving() throws {
        for mode in NoiseMode.allCases {
            for sound in Sound.allCases {
                let state = HeadphoneState(connected: true, battery: 42, buds: Buds(left: 42, box: 9), product: Product(.earNote), mode: mode, sound: sound, earDetection: mode == .open, confirmed: 7)
                #expect(try JSONDecoder().decode(HeadphoneState.self, from: JSONEncoder().encode(state)) == state)
            }
        }
        for trouble in Trouble.allCases {
            let state = HeadphoneState(trouble: trouble)
            #expect(try JSONDecoder().decode(HeadphoneState.self, from: JSONEncoder().encode(state)) == state)
        }
    }

    @Test func lowBatteryStartsAtFifteen() {
        #expect(HeadphoneState(battery: 15).isLow)
        #expect(!HeadphoneState(battery: 16).isLow)
        #expect(!HeadphoneState(battery: nil).isLow)
    }

    @Test func aTapIsOnlyDoneWhenTheHeadphonesAgree() {
        let quiet = HeadphoneState(connected: true, mode: .quiet, sound: .voice)
        #expect(Tap.mode(.quiet).isDone(in: quiet) && !Tap.mode(.open).isDone(in: quiet))
        #expect(Tap.sound(.voice).isDone(in: quiet) && !Tap.sound(.balanced).isDone(in: quiet))
        #expect(!Tap.mode(.quiet).isDone(in: HeadphoneState()))
        let worn = HeadphoneState(connected: true, earDetection: true)
        #expect(Tap.earDetection(true).isDone(in: worn) && !Tap.earDetection(false).isDone(in: worn))
        #expect(!Tap.earDetection(false).isDone(in: HeadphoneState(connected: true)), "unknown is not the same as off")
    }

    @Test func stateSavedByAnOlderVersionStillOpens() throws {
        let old = Data(#"{"connected":true,"battery":42,"mode":"open","sound":"voice","trouble":"searching","confirmed":3}"#.utf8)
        let state = try JSONDecoder().decode(HeadphoneState.self, from: old)
        #expect(state.mode == .open && state.earDetection == nil)
        #expect(state.product == nil && state.buds == nil && state.sounds == Sound.usual)
    }
}

@Suite struct WidgetStore {
    @Test func noticesWhenTheWidgetSaidTheAppWasClosed() throws {
        let name = "quietdot-test-\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let searching = HeadphoneState()
        #expect(SharedStore.save(searching, in: store), "first save replaces the closed state the widget assumes")
        #expect(!SharedStore.save(searching, in: store), "nothing new to show")
        SharedStore.save(HeadphoneState(trouble: .appClosed), in: store)
        #expect(SharedStore.save(searching, in: store), "the widget has to be refreshed")
        #expect(SharedStore.load(from: store) == searching)
    }
}

@Suite struct Confirming {
    @Test func anOldModeDoesNotConfirmAChange() {
        let change = PendingMode(target: .transparent, sentAt: .now)
        #expect(!change.isConfirmed(by: .off))
        #expect(!change.isConfirmed(by: .active(.high)))
        #expect(change.isConfirmed(by: .transparent))
        #expect(!PendingMode(target: .active(.high), sentAt: .now).isConfirmed(by: .active(.low)))
    }
}

@Suite struct OnlyOurHeadphones {
    @Test func nameMustBePaired() {
        let paired = ["Nothing Headphone (1)", "Desk Speaker"]
        #expect(PairedHeadphones.matches(name: "nothing headphone (1) ", pairedNames: paired))
        #expect(!PairedHeadphones.matches(name: "Nothing Ear (a)", pairedNames: paired))
        #expect(!PairedHeadphones.matches(name: "", pairedNames: [""]))
        #expect(!PairedHeadphones.matches(name: "Nothing Headphone (1)", pairedNames: []))
    }

    @Test func anotherDevicePlayingDoesNotKeepOursConnected() {
        let ours = "00:11:22:AA:BB:CC", other = "00-11-22-dd-ee-ff"
        #expect(PairedHeadphones.compare(address: ours, pairedAddresses: ["00-11-22-aa-bb-cc", other]) == .ours)
        #expect(PairedHeadphones.compare(address: ours, pairedAddresses: [other]) == .stranger)
    }

    @MainActor @Test func aRefusedPairIsWelcomeAgainOnceItPlays() {
        let headphones = PairedHeadphones(), id = UUID()
        let without: Set = ["00-11-22-dd-ee-ff"], with = without.union(["00-11-22-aa-bb-cc"])
        headphones.refuse(id, playing: without)
        #expect(headphones.isRefused(id, playing: without))
        #expect(!headphones.isRefused(id, playing: with))
        #expect(!headphones.isRefused(UUID(), playing: without))
    }

    @Test func sameNameButDifferentPairIsAStranger() {
        let paired = ["00-11-22-aa-bb-cc"]
        #expect(PairedHeadphones.compare(address: "00:11:22:AA:BB:CC", pairedAddresses: paired) == .ours)
        #expect(PairedHeadphones.compare(address: "00:11:22:AA:BB:CD", pairedAddresses: paired) == .stranger)
        #expect(PairedHeadphones.compare(address: nil, pairedAddresses: paired) == .cannotTell)
        #expect(PairedHeadphones.compare(address: "??", pairedAddresses: paired) == .cannotTell)
    }
}

@Suite struct SoundFirst {
    @Test func recognisesTheSoundOutputByAddress() {
        #expect(PairedHeadphones.contains(address: "aa-bb-cc-dd-ee-ff", in: ["AA-BB-CC-DD-EE-FF:output"]))
        #expect(!PairedHeadphones.contains(address: "aa-bb-cc-dd-ee-00", in: ["AA-BB-CC-DD-EE-FF:output"]))
        #expect(!PairedHeadphones.contains(address: "aa-bb-cc-dd-ee-ff", in: ["BuiltInSpeakerDevice"]))
        #expect(!PairedHeadphones.contains(address: "", in: [""]))
    }

    @Test func aRenamedPairMayStillUseItsFactoryName() {
        #expect(PairedHeadphones.isFactoryName("Nothing Headphone (1)"))
        #expect(!PairedHeadphones.isFactoryName("Someone's speaker"))
    }
}

@Suite struct LocalLog {
    @Test func staysSmallAndPrivate() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "quietdot-\(UUID().uuidString)/test.log")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        for i in 0..<400 { TestLog.write("line \(i)", to: url, limit: 4096) }
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(text.utf8.count < 4096 + 100)
        #expect(text.contains("line 399") && !text.contains("line 0\n"))
        let mode = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
    }
}

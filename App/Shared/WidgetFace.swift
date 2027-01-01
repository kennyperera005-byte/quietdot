import AppIntents
import HeadphoneShared
import SwiftUI
import WidgetKit

struct SetModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Noise Mode"
    static let isDiscoverable = false
    @Parameter(title: "Mode") var mode: String

    init() {}
    init(_ mode: NoiseMode) { self.mode = mode.rawValue }

    func perform() async throws -> some IntentResult {
        if let mode = NoiseMode(rawValue: mode) { await Tap.mode(mode).sendAndWait() }
        return .result()
    }
}

struct SetSoundIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Equalizer"
    static let isDiscoverable = false
    @Parameter(title: "Equalizer") var sound: String

    init() {}
    init(_ sound: Sound) { self.sound = sound.rawValue }

    func perform() async throws -> some IntentResult {
        if let sound = Sound(rawValue: sound) { await Tap.sound(sound).sendAndWait() }
        return .result()
    }
}

struct SetEarDetectionIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Ear Detection"
    static let isDiscoverable = false
    @Parameter(title: "On") var on: Bool

    init() {}
    init(_ on: Bool) { self.on = on }

    func perform() async throws -> some IntentResult {
        await Tap.earDetection(on).sendAndWait()
        return .result()
    }
}

struct Palette {
    let ground: Color, ink: Color, red: Color

    /// When macOS tints the widget it ignores our colours, so red becomes plain ink.
    init(_ scheme: ColorScheme, tinted: Bool = false) {
        let dark = scheme == .dark
        ground = Color(Design.ground(dark: dark))
        ink = Color(Design.ink(dark: dark))
        red = tinted ? ink : Color(Design.red(dark: dark))
    }
}

extension Color {
    init(_ c: Design.RGB) { self.init(red: c.r, green: c.g, blue: c.b) }
}

/// The widget itself, shared with the app window so both always look the same.
/// Your headphones sit in the middle, and a pill slides between the three modes.
struct WidgetFace: View {
    enum Size { case small, wide, large }
    let state: HeadphoneState
    let size: Size

    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tinted: Bool { rendering != .fullColor }
    private var palette: Palette { Palette(scheme, tinted: tinted) }

    var body: some View {
        Group {
            switch size {
            case .small: smallFace
            case .wide: wideFace
            case .large: largeFace
            }
        }
        .foregroundStyle(palette.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var smallFace: some View {
        ZStack(alignment: .topLeading) {
            if state.connected {
                VStack(spacing: 0) {
                    battery.padding(.top, 14)
                    photo(size: 74).frame(maxHeight: .infinity)
                    modes(size: 13, height: 38).padding(.horizontal, 10).padding(.bottom, 10)
                }
            } else {
                VStack(spacing: 3) {
                    photo(size: 66).padding(.bottom, 8)
                    Text(state.trouble.title).font(.system(size: 16, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(state.trouble.shortHelp).font(.system(size: 12)).opacity(Design.help)
                }
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private var wideFace: some View {
        if state.connected {
            ZStack(alignment: .top) {
                battery.padding(.top, 17).padding(.trailing, 24)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                VStack(spacing: 0) {
                    photo(size: 72).frame(maxHeight: .infinity).padding(.top, 5)
                    modes(size: 15, height: 40).padding(.horizontal, 14)
                    sounds.padding(.horizontal, 24).padding(.bottom, 3)
                }
            }
        } else {
            HStack(spacing: 18) {
                photo(size: 106)
                VStack(alignment: .leading, spacing: 5) {
                    Text(state.trouble.title).font(.system(size: 21, weight: .semibold)).tracking(-0.3)
                    Text(state.trouble.help).font(.system(size: 12.5)).opacity(Design.help)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            .padding(.leading, 20).padding(.trailing, 14)
        }
    }

    @ViewBuilder private var largeFace: some View {
        if state.connected {
            ZStack(alignment: .top) {
                if let box = state.buds?.box {
                    Text("Case \(box)%").font(.system(size: 16, weight: .medium).monospacedDigit())
                        .padding(.top, 22).padding(.leading, 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel("Case battery \(box) percent")
                }
                battery(size: 16).padding(.top, 22).padding(.trailing, 24)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                VStack(spacing: 0) {
                    // Earbuds have more to say along the top, so the picture leaves room for it.
                    photo(size: state.buds == nil ? 142 : 122).frame(maxHeight: .infinity).padding(.top, state.buds == nil ? 12 : 34)
                    modes(size: 18, height: 52).padding(.horizontal, 16)
                    earDetection.padding(.horizontal, 24).frame(height: 54)
                    if state.earDetection == nil { Color.clear.frame(height: 16) }
                    Rectangle().fill(palette.ink.opacity(0.16)).frame(height: 1).padding(.horizontal, 24)
                    sounds(size: 11.2, height: 44).padding(.horizontal, 24).padding(.bottom, 4)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                photo(size: 150).frame(maxWidth: .infinity).padding(.bottom, 14)
                Text(state.trouble.title).font(.system(size: 28, weight: .semibold)).tracking(-0.6)
                Text(state.trouble.help).font(.system(size: 15)).opacity(Design.help)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 26)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Ear detection

    /// Shows what the headphones last said, so it only moves once they agree.
    @ViewBuilder private var earDetection: some View {
        if let on = state.earDetection {
            Button(intent: SetEarDetectionIntent(!on)) {
                HStack(spacing: 10) {
                    Text("Ear detection").font(.system(size: 14, weight: .medium))
                    Spacer()
                    Text(on ? "On" : "Off").font(.system(size: 13)).opacity(tinted ? 0.78 : Design.help)
                    SwitchTrack(isOn: on, palette: palette).widgetAccentable()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(QuietPress(anchor: .leading))
            .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.4), value: on)
            .accessibilityLabel("Ear detection")
            .accessibilityValue(on ? "On" : "Off")
            .accessibilityAddTraits(.isToggle)
        }
    }

    // MARK: Battery

    private var battery: some View { battery(size: 13) }

    private func battery(size: CGFloat) -> some View {
        HStack(spacing: size * 0.42) {
            batteryIcon(height: size * 0.92)
            batteryText
                .font(.system(size: size, weight: state.isLow ? .bold : .medium).monospacedDigit())
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(state.battery ?? 0)))
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenBattery)
        .accessibilityAddTraits(.isStaticText)
    }

    /// Only the side that is low turns red.
    private var batteryText: Text {
        func part(_ words: String, _ level: Int) -> Text {
            Text(words).foregroundStyle(level <= HeadphoneState.lowLevel ? palette.red : palette.ink)
        }
        if let left = state.buds?.left, let right = state.buds?.right, left != right {
            return Text("\(part("L \(left)", left))  \(part("R \(right)", right))")
        }
        guard let battery = state.battery else { return Text(" ") }
        return part(state.buds?.short ?? "\(battery)%", battery)
    }

    private var spokenBattery: String {
        guard let battery = state.battery else { return "Battery unknown" }
        let level = state.buds.flatMap { Buds(left: $0.left, right: $0.right).long(" percent") } ?? "\(battery) percent"
        return "Battery \(level)\(state.isLow ? ", low" : "")"
    }

    /// A battery that fills to the real level, or for earbuds the lower side. Its tip is the red dot.
    private func batteryIcon(height: CGFloat) -> some View {
        let width = height * 1.9, line = max(1.3, height * 0.11), inset = line * 2
        let room = width - inset * 2, level = CGFloat(state.battery ?? 0) / 100
        let tip = height * 0.5
        return HStack(spacing: line) {
            RoundedRectangle(cornerRadius: height * 0.3, style: .continuous)
                .strokeBorder(palette.ink.opacity(tinted ? 0.78 : Design.quiet), lineWidth: line)
                .frame(width: width, height: height)
                .overlay(alignment: .leading) {
                    // Scaled rather than resized, because widgets animate that smoothly.
                    RoundedRectangle(cornerRadius: height * 0.14, style: .continuous)
                        .fill(state.isLow ? palette.red : palette.ink)
                        .frame(width: room, height: height - inset * 2)
                        .scaleEffect(x: max(level, 0.06), anchor: .leading)
                        .opacity(state.battery == nil ? 0 : 1)
                        .padding(.leading, inset)
                }
            Circle().fill(state.mode == .off ? palette.ink.opacity(Design.quiet) : palette.red)
                .frame(width: tip, height: tip)
                .widgetAccentable()
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.8), value: state.battery)
    }

    // MARK: The sliding control

    /// Three choices on one track. A solid pill glides to the mode the headphones confirm.
    /// Widgets can't be dragged, so each choice is a button and the pill does the sliding.
    private func modes(size: CGFloat, height: CGFloat) -> some View {
        let all = NoiseMode.allCases, gap: CGFloat = 3
        let index = CGFloat(state.mode.flatMap(all.firstIndex(of:)) ?? 0)
        return HStack(spacing: 0) {
            ForEach(all, id: \.self) { mode in
                let on = state.mode == mode
                Button(intent: SetModeIntent(mode)) {
                    ZStack {
                        // Two copies that swap, so the colour changes as the pill arrives.
                        Text(mode.word).opacity(on && !tinted ? 0 : on ? 1 : Design.help)
                        Text(mode.word).foregroundStyle(palette.ground).opacity(on && !tinted ? 1 : 0)
                    }
                    .font(.system(size: size, weight: .semibold)).tracking(-size * 0.015)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity).frame(height: height)
                    .contentShape(Rectangle())
                }
                .buttonStyle(QuietPress())
                .accessibilityLabel(mode.spokenName)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityValue(on ? "Selected" : "")
            }
        }
        .padding(.horizontal, gap)
        .background {
            GeometryReader { box in
                let cell = (box.size.width - gap * 2) / CGFloat(all.count)
                Capsule().fill(palette.ink.opacity(Design.track))
                Capsule().fill(palette.ink.opacity(tinted ? 0.3 : 1))
                    .frame(width: cell, height: height - gap * 2)
                    .offset(x: gap + cell * index, y: gap)
                    .opacity(state.mode == nil ? 0 : 1)
                    .widgetAccentable()
            }
            .accessibilityHidden(true)
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.24), value: state.mode)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Noise mode")
    }

    // MARK: Sound

    private var sounds: some View { sounds(size: 11, height: 34) }

    /// The words differ in length, so the gaps between them are equal rather than the words' boxes.
    private func sounds(size: CGFloat, height: CGFloat) -> some View {
        let all = state.sounds, widths = all.map { Self.width(of: $0.word(among: all.count), size: size) }
        return GeometryReader { box in
            let count = widths.count, gap = (box.size.width - widths.reduce(0, +)) / CGFloat(count - 1)
            let chosen = state.sound.flatMap(all.firstIndex(of:)), index = chosen ?? 0
            let start = widths.prefix(index).reduce(0, +) + gap * CGFloat(index)
            ZStack(alignment: .topLeading) {
                // One bar that slides to the chosen sound. Moved by offset, which widgets can animate.
                Capsule().fill(palette.red)
                    .frame(width: size * 1.7, height: 2.5)
                    .offset(x: start + widths[index] / 2 - size * 0.85, y: height / 2 + size * 0.86)
                    .opacity(chosen == nil ? 0 : 1)
                    .widgetAccentable()
                    .accessibilityHidden(true)
                HStack(spacing: 0) {
                    ForEach(Array(all.enumerated()), id: \.element) { i, choice in
                        // Each tap area reaches halfway to its neighbours, and a little past the ends.
                        sound(choice, word: choice.word(among: all.count), size: size, height: height).frame(width: widths[i] + gap)
                    }
                }
                .offset(x: -gap / 2)
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? nil : .spring(duration: 0.65, bounce: 0.3), value: state.sound)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Equalizer")
    }

    /// Measured in the heavier weight, so nothing shifts when a choice turns bold.
    private static func width(of word: String, size: CGFloat) -> CGFloat {
        ceil((word as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: .semibold)]).width)
    }

    private func sound(_ sound: Sound, word: String, size: CGFloat, height: CGFloat) -> some View {
        let on = state.sound == sound
        return Button(intent: SetSoundIntent(sound)) {
            Text(word)
                .font(.system(size: size, weight: on ? .semibold : .regular))
                .opacity(on ? 1 : tinted ? 0.78 : Design.quiet)
                .lineLimit(1).fixedSize()
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .contentShape(Rectangle())
        }
        .buttonStyle(QuietPress())
        .accessibilityLabel(word)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityValue(on ? "Selected" : "")
    }

    // MARK: Headphones

    /// Solid for quiet, x-ray for open, faded for off. Both pictures stay in place and
    /// melt into each other, which is smoother than swapping them.
    private func photo(size: CGFloat) -> some View {
        let xray = state.connected && state.mode == .open
        let faded = !state.connected || state.mode == .off
        let dim = scheme == .dark || tinted ? 0.5 : 0.3
        return ZStack {
            if tinted {
                // macOS keeps only transparency here, so this version carries its detail that way.
                picture("HeadphonesTint", .tint)
            } else {
                picture("Headphones", .solid).brightness(scheme == .dark ? 0.16 : 0)
                    .opacity(xray ? 0 : 1).blur(radius: xray && !reduceMotion ? 7 : 0)
                picture("HeadphonesXray", .xray)
                    .opacity(xray ? 1 : 0).blur(radius: xray || reduceMotion ? 0 : 7)
            }
        }
        .frame(width: size, height: size)
        .opacity(faded ? dim : 1)
        .scaleEffect(reduceMotion ? 1 : faded ? 0.86 : xray ? 1.05 : 1)
        .rotationEffect(.degrees(reduceMotion || !xray ? 0 : -9))
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.8, bounce: 0.45), value: state.mode)
        .background { if state.connected { waves(size: size) } }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.45), value: state.connected)
        .accessibilityHidden(true)
    }

    /// Sound waves around the headphones. Open lets them out, Quiet pulls them in, Off lets them drift away.
    /// The same three circles are always there and only change size and strength, because widgets
    /// animate that. They ignore custom transitions, which left a ring stuck on screen once.
    private func waves(size: CGFloat) -> some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle().stroke(palette.ink, lineWidth: max(1, size * 0.012))
                    .frame(width: size, height: size)
                    .scaleEffect(waveScale(i))
                    .opacity(state.mode == .open ? [0.26, 0.15, 0.08][i] : 0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.2).delay(Double(i) * 0.09), value: state.mode)
            }
        }
        .accessibilityHidden(true)
    }

    private func waveScale(_ i: Int) -> CGFloat {
        switch state.mode {
        case .open: 1.12 + 0.14 * CGFloat(i)
        case .off: 2.1
        default: 0.6
        }
    }

    /// A photo of Headphone (1), or a plain drawing for everything else.
    @ViewBuilder private func picture(_ name: String, _ look: ProductArt.Look) -> some View {
        let shape = state.product?.shape ?? .headphone1
        if shape == .headphone1 {
            Image(name).resizable().interpolation(.high).scaledToFit()
        } else {
            ProductArt(shape: shape, look: look)
        }
    }
}

/// The dot that slides, stretches a little, and turns red when on.
struct SwitchTrack: View {
    let isOn: Bool, palette: Palette
    @Environment(\.dotSwitchPressed) private var pressed

    var body: some View {
        Capsule().strokeBorder(palette.ink.opacity(isOn ? 1 : Design.quiet), lineWidth: 1.8)
            .frame(width: 46, height: 26)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? palette.red : palette.ink.opacity(Design.quiet))
                    .frame(width: pressed ? 22 : 16, height: 16)
                    .padding(5)
            }
    }
}

extension EnvironmentValues {
    @Entry var dotSwitchPressed = false
}

/// Gives a little under the finger, then springs back.
struct QuietPress: ButtonStyle {
    var anchor = UnitPoint.center
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1, anchor: anchor)
            .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.4), value: configuration.isPressed)
    }
}

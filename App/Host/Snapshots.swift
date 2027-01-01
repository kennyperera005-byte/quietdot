#if TOOLS // Only in builds made by scripts/snapshots.sh, never in the app people install.
import HeadphoneKit
import HeadphoneShared
import SwiftUI

/// Draws every widget state to a picture, for checking the design without a desktop.
/// Run the app with: --snapshots /some/file.png
@MainActor
enum Snapshots {
    static func renderIfAsked() {
        let args = CommandLine.arguments
        if args.contains("--accessibility") { printAccessibility(); exit(0) }
        guard let i = args.firstIndex(of: "--snapshots"), args.count > i + 1 else { return }
        let renderer = ImageRenderer(content: args.contains("--products") ? AnyView(ProductSheet()) : args.contains("--large") ? AnyView(LargeSheet()) : AnyView(Sheet()))
        renderer.scale = 2
        if let image = renderer.cgImage {
            try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: args[i + 1]))
        }
        exit(0)
    }

    /// Prints what VoiceOver would find, without needing VoiceOver on.
    private static func printAccessibility() {
        let faces: [(String, HeadphoneState, WidgetFace.Size)] = [
            ("small", .init(connected: true, battery: 12, mode: .quiet, sound: .balanced), .small),
            ("wide", .init(connected: true, battery: 65, mode: .open, sound: .moreBass), .wide),
            ("large", .init(connected: true, battery: 65, mode: .quiet, sound: .moreBass, earDetection: true), .large),
            ("not connected", .init(trouble: .cannotConnect), .wide)
        ]
        // SwiftUI only builds this information when an assistive app is present, so say there is one.
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
        app.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXManualAccessibility"))
        for (name, state, size) in faces { dump(name, WidgetFace(state: state, size: size).frame(width: size == .small ? 164 : 344, height: size == .large ? 344 : 164)) }
        dump("open at login", OpenAtLoginRow().frame(width: 364))
        dump("help", HelpCard(trouble: .cannotConnect).frame(width: 364))
    }

    private static func dump(_ name: String, _ view: some View) {
        print("== \(name)")
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: CGRect(x: -3000, y: -3000, width: 400, height: 300), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.orderBack(nil)
        RunLoop.current.run(until: .now.addingTimeInterval(0.3))
        _ = host.accessibilityChildren()
        RunLoop.current.run(until: .now.addingTimeInterval(0.3))
        walk(host, 0)
        window.orderOut(nil)
    }

    private static func walk(_ element: Any, _ depth: Int) {
        // SwiftUI's own elements answer the older, name-based questions.
        guard let item = element as? NSObject else { return }
        func ask(_ name: String) -> Any? {
            let get = NSSelectorFromString(name)
            return item.responds(to: get) ? item.perform(get)?.takeUnretainedValue() : nil
        }
        let role = ask("accessibilityRole") as? String ?? "-", label = ask("accessibilityLabel") as? String ?? ""
        let title = ask("accessibilityTitle") as? String ?? "", value = ask("accessibilityValue").map { "\($0)" } ?? ""
        if depth < 1 || !label.isEmpty || !title.isEmpty || !value.isEmpty {
            print(String(repeating: "  ", count: depth) + "\(role) label=\"\(label)\" title=\"\(title)\" value=\"\(value)\" [\(type(of: item))]")
        }
        for child in ask("accessibilityChildren") as? [Any] ?? [] { walk(child, depth + 1) }
    }

    /// The switch, on and off, in both appearances.
    private struct Switches: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                Toggle("Open at login, off", isOn: .constant(false))
                Toggle("Open at login, on", isOn: .constant(true))
            }
            .toggleStyle(DotSwitch())
            .padding(20)
        }
    }

    /// One of each kind of product and each list of sounds, in every size and look.
    private struct ProductSheet: View {
        private let states: [HeadphoneState] = {
            let models: [(DeviceModel, NoiseMode, Sound, Buds?)] = [
                (.ear(.black), .quiet, .balanced, Buds(left: 80, right: 76, box: 90)),
                (.cmfBudsPro2(.black), .open, .vocals, Buds(left: 100, right: 95, box: 100)),
                (.cmfBudsNeo(.orange), .off, .immersion, Buds(left: 12, right: 60)),
                (.headphone1Pro(.black), .open, .instrument, nil),
                (.cmfHeadphonePro(.darkGrey), .quiet, .pop, nil),
                (.cmfNeckbandPro(.black), .quiet, .voice, nil),
                (.cmfNeckbandPro(.black), .open, .voice, nil)
            ]
            return models.map { model, mode, sound, buds in
                HeadphoneState(connected: true, battery: buds?.lowest ?? 65, buds: buds, product: Product(model), mode: mode, sound: sound, earDetection: model.supportsInEarDetection ? true : nil)
            } + [HeadphoneState(product: Product(.ear(.black)), trouble: .notSupported)]
        }()
        var body: some View {
            VStack(spacing: 0) {
                ForEach(0..<3) { look in
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(states.indices, id: \.self) { i in
                            VStack(spacing: 14) {
                                face(states[i], .small, look)
                                face(states[i], .wide, look)
                                face(states[i], .large, look)
                            }
                        }
                    }
                    .padding(18)
                    .background([Color(red: 0.76, green: 0.81, blue: 0.82), Color(red: 0.15, green: 0.2, blue: 0.23), Color(red: 0.28, green: 0.38, blue: 0.5)][look])
                    .environment(\.colorScheme, look == 0 ? .light : .dark)
                }
            }
        }
        private func face(_ state: HeadphoneState, _ size: WidgetFace.Size, _ look: Int) -> some View {
            WidgetFace(state: state, size: size).frame(width: size == .small ? 164 : 344, height: size == .large ? 344 : 164)
                .environment(\.widgetRenderingMode, look == 2 ? .accented : .fullColor)
                .grayscale(look == 2 ? 1 : 0)
                .background(look == 2 ? Color.white.opacity(0.12) : Palette(look == 0 ? .light : .dark).ground)
                .clipShape(RoundedRectangle(cornerRadius: 27.9, style: .continuous))
        }
    }

    /// The large widget in every mode, light, dark and tinted.
    private struct LargeSheet: View {
        private let states: [HeadphoneState] = [
            .init(connected: true, battery: 65, mode: .quiet, sound: .balanced, earDetection: true),
            .init(connected: true, battery: 100, mode: .open, sound: .moreBass, earDetection: false),
            .init(connected: true, battery: 12, mode: .off, sound: .advanced, earDetection: true),
            .init(connected: true, battery: 65, mode: .quiet, sound: .voice),
            .init(trouble: .cannotConnect)
        ]
        var body: some View {
            VStack(spacing: 0) {
                ForEach(0..<3) { look in
                    HStack(spacing: 16) {
                        ForEach(states.indices, id: \.self) { i in
                            WidgetFace(state: states[i], size: .large).frame(width: 344, height: 344)
                                .environment(\.widgetRenderingMode, look == 2 ? .accented : .fullColor)
                                .grayscale(look == 2 ? 1 : 0)
                                .background(look == 2 ? Color.white.opacity(0.12) : Palette(look == 0 ? .light : .dark).ground)
                                .clipShape(RoundedRectangle(cornerRadius: 27.9, style: .continuous))
                        }
                    }
                    .padding(18)
                    .background([Color(red: 0.76, green: 0.81, blue: 0.82), Color(red: 0.15, green: 0.2, blue: 0.23), Color(red: 0.28, green: 0.38, blue: 0.5)][look])
                    .environment(\.colorScheme, look == 0 ? .light : .dark)
                }
            }
        }
    }

    private struct Sheet: View {
        private let states: [HeadphoneState] = [
            .init(connected: true, battery: 65, mode: .quiet, sound: .balanced),
            .init(connected: true, battery: 65, mode: .open, sound: .balanced),
            .init(connected: true, battery: 12, mode: .off, sound: .moreTreble),
            .init(trouble: .searching)
        ] + Trouble.allCases.filter { $0 != .searching }.map { HeadphoneState(trouble: $0) }
        var body: some View {
            HStack(spacing: 0) {
                ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
                    VStack(spacing: 16) {
                        ForEach(states.indices, id: \.self) { i in
                            HStack(spacing: 16) { face(states[i], false, scheme); face(states[i], true, scheme) }
                        }
                    }
                    .padding(20)
                    .background(scheme == .dark ? Color(red: 0.15, green: 0.2, blue: 0.23) : Color(red: 0.76, green: 0.81, blue: 0.82))
                }
                VStack {
                    Switches().background(Color(white: 0.95)).environment(\.colorScheme, .light)
                    Switches().background(Color(white: 0.12)).environment(\.colorScheme, .dark)
                    Spacer()
                }
                // Roughly what macOS does when it tints a widget: no ground, one light colour.
                VStack(spacing: 16) {
                    ForEach(states.indices, id: \.self) { i in
                        HStack(spacing: 16) { tinted(states[i], false); tinted(states[i], true) }
                    }
                }
                .padding(20)
                .background(Color(red: 0.28, green: 0.38, blue: 0.5))
            }
        }
        private func tinted(_ state: HeadphoneState, _ wide: Bool) -> some View {
            WidgetFace(state: state, size: wide ? .wide : .small)
                .frame(width: wide ? 344 : 164, height: 164)
                .environment(\.colorScheme, .dark)
                .environment(\.widgetRenderingMode, .accented)
                .grayscale(1)
                .background(.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 27.9, style: .continuous))
        }
        private func face(_ state: HeadphoneState, _ wide: Bool, _ scheme: ColorScheme) -> some View {
            WidgetFace(state: state, size: wide ? .wide : .small)
                .frame(width: wide ? 344 : 164, height: 164)
                .background(Palette(scheme).ground)
                .clipShape(RoundedRectangle(cornerRadius: 27.9, style: .continuous))
                .environment(\.colorScheme, scheme)
        }
    }
}
#endif

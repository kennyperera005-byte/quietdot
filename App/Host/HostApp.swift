import HeadphoneKit
import HeadphoneShared
import SwiftUI
import WidgetKit

/// Holds the connection the widget cannot hold itself. Closing the window leaves it in the menu bar.
@main
struct HostApp: App {
    @NSApplicationDelegateAdaptor(HostDelegate.self) private var delegate
    @StateObject private var bridge = Bridge()

    #if TOOLS
    init() { Snapshots.renderIfAsked() }
    #endif

    var body: some Scene {
        Window("Quietdot", id: "main") {
            HostWindow(link: bridge.link, bridge: bridge)
        }
        .windowResizability(.contentSize)

        MenuBarExtra("Quietdot", image: "MenuIcon") {
            HostMenu(link: bridge.link)
        }
    }
}

final class HostDelegate: NSObject, NSApplicationDelegate {
    private var stopSignal: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Opened by macOS at login: stay out of the way in the menu bar.
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.eventID == kAEOpenApplication
            && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if atLogin {
            // SwiftUI opens the window and Dock icon after this point, so tidy up just after it.
            DispatchQueue.main.async {
                NSApp.windows.filter { $0.canBecomeMain }.forEach { $0.close() }
                NSApp.setActivationPolicy(.accessory)
            }
        } else {
            NSApp.activate()
        }
        // Quit properly when asked to stop from outside, so the headphones are released.
        signal(SIGTERM, SIG_IGN)
        stopSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        stopSignal?.setEventHandler { NSApp.terminate(nil) }
        stopSignal?.resume()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        NotificationCenter.default.post(name: .releaseHeadphones, object: nil)
        // Give the release a moment to reach Bluetooth. Waiting here cannot get stuck.
        RunLoop.current.run(until: .now.addingTimeInterval(0.3))
        return .terminateNow
    }
    /// Opening the app again always brings its window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        sender.setActivationPolicy(.regular)
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct HelpCard: View {
    let trouble: Trouble
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(trouble.steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if trouble.steps.count > 1 { Text("\(i + 1).").monospacedDigit().foregroundStyle(.secondary) }
                    Text(step).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            if let link = trouble.settingsLink {
                Button(trouble.settingsLabel) { openURL(link) }.padding(.top, 4)
            }
        }
    }
}

struct HostWindow: View {
    @ObservedObject var link: HeadphoneLink
    @ObservedObject var bridge: Bridge
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack(spacing: 12) {
                ConnectedTick(done: link.isConnected)
                VStack(alignment: .leading, spacing: 2) {
                    DecodingText(text: link.model ?? link.status).font(.title2.weight(.semibold))
                    Text(link.problem ?? (link.isConnected ? "Connected to this Mac" : link.trouble.title))
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !link.isConnected {
                HelpCard(trouble: link.trouble)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
            }
            if let product = link.product, !product.tested { UntestedNote() }
            WidgetFace(state: bridge.state, size: .wide)
                .frame(width: 364, height: 164)
                .background(Palette(scheme).ground)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.42, bounce: 0.2), value: bridge.state)
            Text("**Quiet** cancels noise, at the strength you last used. **Open** lets you hear what's around you.")
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            if let on = link.earDetection {
                Toggle(isOn: Binding(get: { on }, set: { link.setEarDetection($0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ear detection")
                        Text("Lets your headphones notice when you take them off. This is also in the large widget.")
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(DotSwitch())
            }
            OpenAtLoginRow()
            Text("To add the widget, right-click your desktop, choose Edit Widgets, and search for Quietdot. Keep the app running so it can reach your headphones. You can close this window. Unofficial, not made by Nothing.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(34)
        .frame(width: 432, alignment: .leading)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.4), value: link.isConnected)
    }
}

/// Says plainly that nobody has tried this product with Quietdot yet.
struct UntestedNote: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Not tested yet").fontWeight(.semibold)
            Text("Quietdot has only been tried with Headphone (1), so some things here may not work.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Link("Tell me how it went", destination: URL(string: "https://github.com/kennyperera005-byte/quietdot/issues/new/choose")!)
        }
        .font(.callout)
    }
}

/// A tick that draws itself when the headphones connect.
struct ConnectedTick: View {
    let done: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().strokeBorder(.quaternary, lineWidth: 2)
            Path { p in
                p.move(to: CGPoint(x: 10, y: 18)); p.addLine(to: CGPoint(x: 15.5, y: 23.5)); p.addLine(to: CGPoint(x: 25.5, y: 12))
            }
            .trim(from: 0, to: done ? 1 : 0)
            .stroke(style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 35, height: 35)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: done)
        .accessibilityHidden(true)
    }
}

/// Letters settle into place from left to right when the text changes.
struct DecodingText: View {
    let text: String
    @State private var shown = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(shown.isEmpty ? text : shown)
            .accessibilityLabel(text)
            .task(id: text) {
                guard !reduceMotion else { shown = text; return }
                let letters = Array(text), pool = Array("abcdefghiklmnoprstuvxyz()10")
                for settled in 0...letters.count {
                    shown = String(letters.enumerated().map { $0 < settled || $1 == " " ? $1 : pool.randomElement()! })
                    try? await Task.sleep(for: .milliseconds(22))
                    if Task.isCancelled { return }
                }
                shown = text
            }
    }
}

struct HostMenu: View {
    @ObservedObject var link: HeadphoneLink
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(link.model ?? link.trouble.title)
        if link.product?.tested == false { Text("Not tested yet with Quietdot") }
        if let buds = link.buds?.long() { Text("Battery: \(buds)") } else if let battery = link.battery { Text("\(battery)% battery") }
        if link.isConnected {
            Divider()
            choice("Quiet", on: isQuiet, link.setQuiet)
            choice("Open", on: link.mode == .transparent, link.setOpen)
            choice("Off", on: link.mode == .off, link.setOff)
            if let on = link.earDetection {
                Divider()
                choice("Ear detection", on: on) { link.setEarDetection(!on) }
            }
        }
        Divider()
        Button(link.isConnected ? "Open Quietdot" : "Get help connecting") {
            NSApp.setActivationPolicy(.regular)
            openWindow(id: "main")
            NSApp.activate()
        }
        Button("Show log in Finder") { NSWorkspace.shared.activateFileViewerSelecting([TestLog.url]) }
        Button("Quit") { NSApp.terminate(nil) }
    }

    private var isQuiet: Bool { if case .active = link.mode { true } else { false } }

    private func choice(_ name: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Toggle(name, isOn: Binding(get: { on }, set: { _ in action() }))
    }
}

@MainActor
final class Bridge: ObservableObject {
    let link = HeadphoneLink()
    private var quitObserver: NSObjectProtocol?
    private var releaseObserver: NSObjectProtocol?

    @Published private(set) var state = HeadphoneState()

    init() {
        let last = SharedStore.load()
        save(HeadphoneState(product: last.product, confirmed: last.confirmed))
        link.onChange = { [weak self] in self?.publish() }
        link.onAnswer = { [weak self] in
            self?.publish()
            SharedStore.answers += 1
        }
        Tap.listen { [weak self] tap in self?.handle(tap) }
        releaseObserver = NotificationCenter.default.addObserver(
            forName: .releaseHeadphones, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.link.disconnect() } }
        quitObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.save(HeadphoneState(product: self?.state.product, trouble: .appClosed, confirmed: self?.state.confirmed ?? 0)) }
        }
    }

    private func handle(_ tap: Tap) {
        SharedStore.tapsHeard += 1
        guard link.isConnected else { return publish() }
        TestLog.write("tap received: \(tap)")
        switch tap {
        case .mode(.quiet): link.setQuiet()
        case .mode(.open): link.setOpen()
        case .mode(.off): link.setOff()
        case .sound(let sound): link.setEQ(sound.preset)
        case .earDetection(let on): link.setEarDetection(on)
        }
    }

    private func publish() {
        var next = HeadphoneState(
            connected: link.isConnected, battery: link.battery, buds: link.buds, product: link.product ?? state.product, mode: link.mode.map(NoiseMode.init),
            sound: link.eq.flatMap(Sound.init), earDetection: link.earDetection, trouble: link.trouble, confirmed: state.confirmed)
        if let mode = next.mode, let old = state.mode, mode != old { next.confirmed += 1 }
        save(next)
    }

    private func save(_ next: HeadphoneState) {
        // The widget may have written "app closed" itself, so compare with what it last read too.
        let replaced = SharedStore.save(next)
        guard replaced || next != state else { return }
        if next != state { state = next }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

extension NoiseMode {
    init(_ mode: NoiseCancellationMode) {
        self = switch mode { case .active: .quiet; case .transparent: .open; case .off: .off }
    }
}

extension Notification.Name {
    static let releaseHeadphones = Notification.Name("releaseHeadphones")
}

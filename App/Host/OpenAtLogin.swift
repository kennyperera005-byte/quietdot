import HeadphoneShared
import ServiceManagement
import SwiftUI

/// Off until the person turns it on. macOS is the only record of the choice.
@MainActor
final class OpenAtLogin: ObservableObject {
    @Published private(set) var status = SMAppService.mainApp.status
    @Published private(set) var failed = false

    var isOn: Bool { status == .enabled || status == .requiresApproval }

    func refresh() { status = SMAppService.mainApp.status }

    func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            failed = false
        } catch {
            failed = true
        }
        refresh()
    }

    func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}

struct OpenAtLoginRow: View {
    @StateObject private var login = OpenAtLogin()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(get: { login.isOn }, set: { login.set($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Open at login")
                    Text(note).contentTransition(.opacity).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(DotSwitch())
            if login.status == .requiresApproval || login.failed {
                Button("Open login settings") { login.openSettings() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in login.refresh() }
    }

    private var note: String {
        if login.failed { return "macOS didn't allow the change. You can set it in login settings." }
        if login.status == .requiresApproval { return "One more step: turn on Quietdot in login settings." }
        return "Starts quietly in the menu bar, so your widget keeps working after a restart."
    }
}

/// A switch in the widget's style: a dot that slides, stretches a little, and turns red when on.
struct DotSwitch: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 16) {
                configuration.label
                SwitchTrack(isOn: configuration.isOn, palette: Palette(scheme))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(Press(isOn: configuration.isOn, reduceMotion: reduceMotion))
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }

    private struct Press: ButtonStyle {
        let isOn: Bool, reduceMotion: Bool
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .environment(\.dotSwitchPressed, configuration.isPressed && !reduceMotion)
                .animation(reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.32), value: isOn)
                .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.2), value: configuration.isPressed)
        }
    }
}

import Foundation

/// Why the headphones can't be controlled right now, and what to do about it.
public enum Trouble: String, Codable, CaseIterable, Sendable {
    case searching, appClosed, bluetoothOff, needsPermission, permissionDenied, cannotConnect, notSupported

    /// Short enough for the small widget.
    public var title: String {
        switch self {
        case .searching: "Not connected"
        case .appClosed: "App is closed"
        case .bluetoothOff: "Bluetooth is off"
        case .needsPermission, .permissionDenied: "Allow Bluetooth"
        case .cannotConnect: "Can't connect"
        case .notSupported: "Not supported"
        }
    }

    public var shortHelp: String {
        switch self {
        case .searching: "Connect to this Mac"
        case .appClosed: "Click to open it"
        case .bluetoothOff: "Turn it on"
        case .needsPermission, .permissionDenied: "Click for help"
        case .cannotConnect, .notSupported: "Click for help"
        }
    }

    public var help: String {
        switch self {
        case .searching: "Connect your headphones to this Mac in Bluetooth settings."
        case .appClosed: "Click here to open Quietdot, then keep it running."
        case .bluetoothOff: "Turn on Bluetooth on this Mac."
        case .needsPermission: "macOS is asking if Quietdot can use Bluetooth. Choose Allow."
        case .permissionDenied: "Turn on Quietdot in Bluetooth privacy settings."
        case .cannotConnect: "Another app may be using them. Close Nothing X and ear (web)."
        case .notSupported: "Quietdot only works with products that have noise control."
        }
    }

    /// Longer steps, shown in the app window.
    public var steps: [String] {
        switch self {
        case .searching: [
            "Turn on your headphones.",
            "Connect them in this Mac's Bluetooth settings.",
            "Check you can pick them as the sound output. Quietdot joins once they carry sound."]
        case .appClosed: ["Open Quietdot and keep it running."]
        case .bluetoothOff: ["Turn on Bluetooth in Control Center or System Settings. This will connect by itself."]
        case .needsPermission: ["Look for a message from macOS and choose Allow. The app only uses Bluetooth to talk to your headphones."]
        case .permissionDenied: [
            "Open Bluetooth privacy settings.",
            "Turn on Quietdot in the list.",
            "Quit and reopen this app if macOS asks you to."]
        case .cannotConnect: [
            "Close the Nothing X app on your phone.",
            "Close the ear (web) page in your browser.",
            "If it still won't connect, turn your headphones off and on."]
        case .notSupported: ["Quietdot is built around noise control, and this product doesn't have it. That covers Ear (stick), Ear (open), CMF Clip Pro and the CMF speakers."]
        }
    }

    public var settingsLink: URL? {
        switch self {
        case .searching, .bluetoothOff: URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")
        case .permissionDenied: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth")
        default: nil
        }
    }

    public var settingsLabel: String { self == .permissionDenied ? "Open privacy settings" : "Open Bluetooth settings" }
}

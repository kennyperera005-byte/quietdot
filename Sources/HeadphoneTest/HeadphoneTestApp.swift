import HeadphoneKit
import SwiftUI

@main
struct HeadphoneTestApp: App {
    @StateObject private var link = HeadphoneLink()

    var body: some Scene {
        Window("Headphone Test", id: "main") {
            TestView(link: link)
                .task { if CommandLine.arguments.contains("--self-test") { await link.selfTest() } }
        }
        .windowResizability(.contentSize)
    }
}

struct TestView: View {
    @ObservedObject var link: HeadphoneLink

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 6) {
                Text(link.model ?? link.status).font(.title2.weight(.medium))
                Text(link.battery.map { "\($0)% battery" } ?? " ").foregroundStyle(.secondary)
            }
            Text(link.mode?.label ?? "No reading yet").font(.title3)
            Button(link.waiting ? "Waiting for headphones" : "Switch to \(link.nextMode.label)") {
                link.switchMode()
            }
            .controlSize(.extraLarge)
            .buttonStyle(.borderedProminent)
            .disabled(!link.isConnected || link.waiting)
            Text(link.problem ?? (link.isConnected ? " " : link.trouble.help))
                .font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).frame(height: 40)
        }
        .padding(36)
        .frame(width: 400)
    }
}

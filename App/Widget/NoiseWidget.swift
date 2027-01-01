import HeadphoneShared
import SwiftUI
import WidgetKit

struct StateEntry: TimelineEntry {
    let date: Date
    let state: HeadphoneState
}

struct StateProvider: TimelineProvider {
    private static let sample = HeadphoneState(connected: true, battery: 80, mode: .quiet, sound: .balanced, earDetection: true)

    func placeholder(in context: Context) -> StateEntry { StateEntry(date: .now, state: Self.sample) }
    func getSnapshot(in context: Context, completion: @escaping (StateEntry) -> Void) {
        completion(StateEntry(date: .now, state: context.isPreview ? Self.sample : SharedStore.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StateEntry>) -> Void) {
        completion(Timeline(entries: [StateEntry(date: .now, state: SharedStore.load())], policy: .never))
    }
}

struct NoiseWidgetView: View {
    let state: HeadphoneState
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        WidgetFace(state: state, size: family == .systemLarge ? .large : family == .systemMedium ? .wide : .small)
            .containerBackground(Palette(scheme).ground, for: .widget)
    }
}

@main
struct NoiseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NoiseWidget", provider: StateProvider()) { NoiseWidgetView(state: $0.state) }
            .configurationDisplayName("Noise Mode")
            .description("Unofficial. Noise mode, battery and equalizer for Nothing and CMF headphones and earbuds. Only tested with Headphone (1).")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}

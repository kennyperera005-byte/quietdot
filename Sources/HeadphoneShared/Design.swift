import Foundation

/// Colours and strengths used by the widget. Kept here so tests can measure their contrast.
public enum Design {
    public struct RGB: Equatable, Sendable {
        public let r, g, b: Double
        public init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
        public init(_ white: Double) { self.init(white, white, white) }
    }

    public static func ground(dark: Bool) -> RGB { RGB(dark ? 0.04 : 0.953) }
    public static func ink(dark: Bool) -> RGB { RGB(dark ? 0.96 : 0.04) }
    public static func red(dark: Bool) -> RGB { dark ? RGB(1, 0.23, 0.25) : RGB(0.84, 0.10, 0.13) }

    /// How strongly the ink shows, from 0 to 1.
    public static let quiet = 0.62
    public static let help = 0.8
    /// The track behind the sliding pill.
    public static let track = 0.12
}

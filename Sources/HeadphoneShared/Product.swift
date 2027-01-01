import Foundation

/// What the connected pair is and can do, as far as the widget needs to know.
public struct Product: Codable, Equatable, Sendable {
    /// Which picture stands for it. Only Headphone (1) has a photo. The rest are plain drawings of the
    /// kind of product, not of the exact model.
    /// The drawings are made by scripts/draw-products.swift.
    public enum Shape: String, Codable, CaseIterable, Sendable {
        case headphone1, overEar, earbuds, neckband

        /// Name of the picture. "Xray" and "Tint" versions exist too.
        public var picture: String {
            switch self { case .headphone1: "Headphones"; case .overEar: "OverEar"; case .earbuds: "Earbuds"; case .neckband: "Neckband" }
        }
    }

    public var name: String
    public var shape: Shape
    /// The sound presets it offers, in the order shown.
    public var sounds: [Sound]
    /// True only once someone has used Quietdot with this product and it worked.
    public var tested: Bool

    public init(name: String, shape: Shape, sounds: [Sound], tested: Bool) {
        self.name = name
        self.shape = shape
        self.sounds = sounds
        self.tested = tested
    }
}

/// Earbuds report each side and the case. Nil means that part isn't reporting.
public struct Buds: Codable, Equatable, Sendable {
    public var left: Int?, right: Int?, box: Int?

    public init(left: Int? = nil, right: Int? = nil, box: Int? = nil) {
        self.left = left
        self.right = right
        self.box = box
    }

    /// The side that runs out first. The case doesn't count.
    public var lowest: Int? { [left, right].compactMap { $0 }.min() }

    /// Short, for the widget. One number when both sides agree.
    public var short: String? {
        switch (left, right) {
        case let (left?, right?): left == right ? "\(left)%" : "L \(left)  R \(right)"
        case let (left?, nil): "L \(left)%"
        case let (nil, right?): "R \(right)%"
        default: nil
        }
    }

    /// In full, for the menu and VoiceOver.
    public func long(_ unit: String = "%") -> String? {
        let parts = [("left", left), ("right", right), ("case", box)].compactMap { name, level in level.map { "\(name) \($0)\(unit)" } }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

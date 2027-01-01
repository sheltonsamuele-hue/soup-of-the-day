import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255
        )
    }

    static let linen = Color(hex: 0xF6F1E6)
    static let enamel = Color(hex: 0xFDFAF2)
    static let iron = Color(hex: 0x3D3A35)
    static let mutedInk = Color(hex: 0x655E52)
    static let line = Color(hex: 0x8F836D)
    static let sage = Color(hex: 0x59674F)
    static let paleSage = Color(hex: 0xDFE3D3)
    static let broth = Color(hex: 0xC98E54)
}

extension Font {
    static let soupTitle = Font.system(.title, design: .serif)
    static let soupHeading = Font.system(.title3, design: .serif)
}

enum Mood { case awake, happy, asleep }

extension GraphicsContext {
    private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(color))
    }

    private func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ color: Color) {
        fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(color))
    }

    /// One ingredient, about 26 points wide, centered on a point.
    func draw(_ ingredient: Ingredient, at p: CGPoint) {
        let x = p.x, y = p.y
        switch ingredient {
        case .carrot:
            oval(x, y, 12, 8, Color(hex: 0xC9774A))
            oval(x, y - 1, 5, 3, Color(hex: 0xE0A173))
        case .onion:
            oval(x, y, 13, 8, Color(hex: 0xE9D9B8))
            stroke(Path(ellipseIn: CGRect(x: x - 8, y: y - 4.5, width: 16, height: 9)),
                   with: .color(Color(hex: 0xC4A98A)), lineWidth: 1.6)
        case .potato:
            box(x - 11, y - 7, 22, 14, 4, Color(hex: 0xD9B978))
            box(x - 11, y - 7, 22, 6, 3, Color(hex: 0xECD5A0))
        case .herb:
            var leaf = Path()
            leaf.move(to: CGPoint(x: x - 14, y: y))
            leaf.addCurve(to: CGPoint(x: x + 14, y: y), control1: CGPoint(x: x - 7, y: y - 10), control2: CGPoint(x: x + 7, y: y - 10))
            leaf.addCurve(to: CGPoint(x: x - 14, y: y), control1: CGPoint(x: x + 7, y: y + 8), control2: CGPoint(x: x - 7, y: y + 8))
            fill(leaf, with: .color(Color(hex: 0x7F8F6B)))
            var vein = Path()
            vein.move(to: CGPoint(x: x - 10, y: y))
            vein.addLine(to: CGPoint(x: x + 10, y: y))
            stroke(vein, with: .color(Color(hex: 0x5F6F50)), lineWidth: 1.5)
        case .mushroom:
            var cap = Path()
            cap.move(to: CGPoint(x: x - 13, y: y))
            cap.addCurve(to: CGPoint(x: x + 13, y: y), control1: CGPoint(x: x - 12, y: y - 14), control2: CGPoint(x: x + 12, y: y - 14))
            cap.closeSubpath()
            fill(cap, with: .color(Color(hex: 0xA98A68)))
            box(x - 5, y, 10, 7, 2, Color(hex: 0xF0E6D4))
        case .tomato:
            oval(x, y, 12, 8, Color(hex: 0xB5533C))
            oval(x - 4, y - 3, 3.5, 2, Color(hex: 0xDD8A72))
        }
    }

    /// The pot's face, centered on a point. Made for a pot about 210 points wide.
    func drawFace(_ mood: Mood, at p: CGPoint) {
        func curve(_ a: (CGFloat, CGFloat), _ c: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat)) {
            var path = Path()
            path.move(to: CGPoint(x: p.x + a.0, y: p.y + a.1))
            path.addQuadCurve(to: CGPoint(x: p.x + b.0, y: p.y + b.1), control: CGPoint(x: p.x + c.0, y: p.y + c.1))
            stroke(path, with: .color(.iron), style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
        }
        switch mood {
        case .awake:
            oval(p.x - 26, p.y, 4.2, 4.2, .iron)
            oval(p.x + 26, p.y, 4.2, 4.2, .iron)
            curve((-8, 9), (0, 16), (8, 9))
        case .happy:
            curve((-31, 2), (-25.5, -8), (-20, 2))
            curve((20, 2), (25.5, -8), (31, 2))
            curve((-11, 7), (0, 23), (11, 7))
        case .asleep:
            curve((-32, -1), (-26, 7), (-20, -1))
            curve((20, -1), (26, 7), (32, -1))
            curve((-6, 11), (0, 16), (6, 11))
        }
        oval(p.x - 42, p.y + 13, 9, 5, Color(hex: 0xD99F80).opacity(0.45))
        oval(p.x + 42, p.y + 13, 9, 5, Color(hex: 0xD99F80).opacity(0.45))
    }
}

enum PotLayout {
    /// Where ingredients float, in the kitchen scene's 390 x 480 space.
    static let spots: [CGPoint] = {
        let x: [CGFloat] = [164, 250, 207, 190, 233, 134, 281, 152, 168, 262]
        let y: [CGFloat] = [292, 291, 280, 300, 300, 284, 285, 301, 277, 300]
        return zip(x, y).map { CGPoint(x: $0, y: $1) }
    }()

    /// The newest ingredients, each staying in its own spot as more arrive.
    static func placed(_ items: [Ingredient]) -> [(Ingredient, CGPoint)] {
        items.enumerated().suffix(spots.count).map { ($0.element, spots[$0.offset % spots.count]) }
    }
}

/// The pot on its own, for the widget and the recipe book.
struct PotView: View {
    let items: [Ingredient]
    var mood: Mood? = .awake

    var body: some View {
        Canvas { context, size in
            // Same coordinates as the kitchen scene, cropped to the pot.
            let frame = CGRect(x: 76, y: 258, width: 264, height: 164)
            let scale = min(size.width / frame.width, size.height / frame.height)
            context.translateBy(x: (size.width - frame.width * scale) / 2, y: (size.height - frame.height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -frame.minX, y: -frame.minY)

            for x in [82.0, 296.0] {
                context.stroke(
                    Path(ellipseIn: CGRect(x: x, y: 318, width: 38, height: 28)),
                    with: .color(Color(hex: 0xD6CAB4)), lineWidth: 10
                )
            }
            var pot = Path()
            pot.move(to: CGPoint(x: 103, y: 286))
            pot.addCurve(to: CGPoint(x: 124, y: 412), control1: CGPoint(x: 103, y: 350), control2: CGPoint(x: 112, y: 394))
            pot.addQuadCurve(to: CGPoint(x: 292, y: 412), control: CGPoint(x: 208, y: 424))
            pot.addCurve(to: CGPoint(x: 313, y: 286), control1: CGPoint(x: 304, y: 394), control2: CGPoint(x: 313, y: 350))
            pot.closeSubpath()
            context.fill(pot, with: .linearGradient(
                Gradient(colors: [Color(hex: 0xFBF7EC), Color(hex: 0xEFE8D5), Color(hex: 0xCFC4AE)]),
                startPoint: CGPoint(x: 103, y: 350), endPoint: CGPoint(x: 313, y: 350)
            ))
            context.fill(Path(ellipseIn: CGRect(x: 101, y: 262, width: 214, height: 48)), with: .color(.iron))
            context.fill(Path(ellipseIn: CGRect(x: 109, y: 268, width: 198, height: 36)), with: .color(.broth))
            for (ingredient, spot) in PotLayout.placed(items) { context.draw(ingredient, at: spot) }
            if let mood { context.drawFace(mood, at: CGPoint(x: 206, y: 354)) }
        }
        .accessibilityHidden(true)
    }
}

import SwiftUI

/// The farmhouse kitchen with today's soup, cropped to fit whatever space is left.
struct KitchenScene: View {
    let items: [Ingredient]
    let mood: Mood

    var body: some View {
        Canvas { context, size in
            let scale: CGFloat
            if size.height / size.width > 480.0 / 390 {
                // Tall space: fill the height and center the pot.
                scale = size.height / 480
                let x = min(0, max(size.width - 390 * scale, size.width / 2 - 208 * scale))
                context.translateBy(x: x, y: 0)
            } else {
                // Short space: keep the pot in view and trim the wall above it.
                scale = size.width / 390
                let visible = size.height / scale
                context.translateBy(x: 0, y: -min(480 - visible, 236) * scale)
            }
            context.scaleBy(x: scale, y: scale)
            context.draw(Image("Kitchen"), in: CGRect(x: 0, y: 0, width: 390, height: 480))

            var steam = Path()
            steam.move(to: CGPoint(x: 180, y: 256))
            steam.addCurve(to: CGPoint(x: 180, y: 206), control1: CGPoint(x: 168, y: 238), control2: CGPoint(x: 192, y: 226))
            steam.move(to: CGPoint(x: 222, y: 252))
            steam.addCurve(to: CGPoint(x: 224, y: 202), control1: CGPoint(x: 234, y: 236), control2: CGPoint(x: 212, y: 224))
            context.stroke(steam, with: .color(Color(hex: 0xFFFDF6).opacity(0.75)), style: StrokeStyle(lineWidth: 7, lineCap: .round))

            for (ingredient, spot) in PotLayout.placed(items) { context.draw(ingredient, at: spot) }

            // The front rim sits over the ingredients.
            var rim = Path()
            rim.move(to: CGPoint(x: 102, y: 286))
            rim.addCurve(to: CGPoint(x: 208, y: 312), control1: CGPoint(x: 104, y: 306), control2: CGPoint(x: 156, y: 312))
            rim.addCurve(to: CGPoint(x: 314, y: 286), control1: CGPoint(x: 260, y: 312), control2: CGPoint(x: 312, y: 306))
            context.stroke(rim, with: .color(.iron), lineWidth: 5)
            context.drawFace(mood, at: CGPoint(x: 206, y: 354))
        }
        .clipped()
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel("Soup pot, \(items.count) \(items.count == 1 ? "task" : "tasks") done today")
    }
}

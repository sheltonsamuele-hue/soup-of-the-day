import SwiftUI

extension Color {
    static let linen = Color(red: 0.965, green: 0.945, blue: 0.902)
    static let enamel = Color(red: 0.984, green: 0.969, blue: 0.925)
    static let iron = Color(red: 0.239, green: 0.227, blue: 0.208)
    static let mutedInk = Color(red: 0.396, green: 0.369, blue: 0.322)
    static let sage = Color(red: 0.349, green: 0.404, blue: 0.310)
    static let broth = Color(red: 0.788, green: 0.557, blue: 0.329)
    static let clay = Color(red: 0.66, green: 0.29, blue: 0.17)
}

/// The little pot, drawn in a 120 x 100 space and scaled to fit.
struct PotView: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 120, size.height / 100)
            context.translateBy(x: (size.width - 120 * scale) / 2, y: (size.height - 100 * scale) / 2)
            context.scaleBy(x: scale, y: scale)

            for x in [5.0, 97.0] {
                context.stroke(
                    Path(roundedRect: CGRect(x: x, y: 40, width: 18, height: 16), cornerRadius: 8),
                    with: .color(Color(red: 0.80, green: 0.75, blue: 0.66)), lineWidth: 5
                )
            }
            var body = Path()
            body.move(to: CGPoint(x: 15, y: 26))
            body.addCurve(to: CGPoint(x: 30, y: 92), control1: CGPoint(x: 15, y: 56), control2: CGPoint(x: 20, y: 82))
            body.addQuadCurve(to: CGPoint(x: 90, y: 92), control: CGPoint(x: 60, y: 98))
            body.addCurve(to: CGPoint(x: 105, y: 26), control1: CGPoint(x: 100, y: 82), control2: CGPoint(x: 105, y: 56))
            body.closeSubpath()
            context.fill(body, with: .linearGradient(
                Gradient(colors: [.enamel, Color(red: 0.84, green: 0.79, blue: 0.70)]),
                startPoint: CGPoint(x: 15, y: 50), endPoint: CGPoint(x: 105, y: 50)
            ))
            let ellipse = { (rect: CGRect, color: Color) in
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
            ellipse(CGRect(x: 13, y: 14, width: 94, height: 24), .iron)
            ellipse(CGRect(x: 17, y: 17, width: 86, height: 18), .broth)
            ellipse(CGRect(x: 32, y: 21, width: 12, height: 8), Color(red: 0.79, green: 0.46, blue: 0.29))
            ellipse(CGRect(x: 56, y: 19, width: 14, height: 7), Color(red: 0.50, green: 0.56, blue: 0.42))
            ellipse(CGRect(x: 78, y: 23, width: 10, height: 7), Color(red: 0.79, green: 0.46, blue: 0.29))
            ellipse(CGRect(x: 44, y: 56, width: 4.5, height: 4.5), .iron)
            ellipse(CGRect(x: 71.5, y: 56, width: 4.5, height: 4.5), .iron)
            var smile = Path()
            smile.move(to: CGPoint(x: 54, y: 64))
            smile.addQuadCurve(to: CGPoint(x: 66, y: 64), control: CGPoint(x: 60, y: 70))
            context.stroke(smile, with: .color(.iron), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// What the Home Screen widget shows. The app reuses it as a preview.
struct TaskCard: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PotView().frame(width: 62, height: 52)
            Spacer(minLength: 0)
            Text(title)
                .font(.system(.headline, design: .serif))
                .foregroundStyle(Color.iron)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

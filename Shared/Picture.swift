import SwiftUI

/// A drawing read from the small part of SVG that design/styles.js uses.
struct Picture {
    enum Paint {
        case color(Color)
        case gradient([Gradient.Stop])
    }

    struct Lettering {
        var text: String
        let at: CGPoint
        let size: CGFloat
        let isBold: Bool
        let isHead: Bool
        /// 0 starts at the point, 0.5 is centered on it, and 1 ends there.
        let anchor: CGFloat
        let color: Color
    }

    struct Piece {
        var transform: CGAffineTransform
        var isCrisp = false
        var opacity = 1.0
        var path = Path()
        var fill: Paint?
        var stroke: Color?
        var line = StrokeStyle()
        var lettering: Lettering?
    }

    private(set) var pieces: [Piece] = []
    /// Anything the reader didn't understand. Tests keep this empty.
    private(set) var unknown: Set<String> = []

    init?(svg: String) {
        let reader = PictureReader()
        let parser = XMLParser(data: Data("<svg>\(svg)</svg>".utf8))
        parser.delegate = reader
        guard parser.parse() else { return nil }
        pieces = reader.pieces
        unknown = reader.unknown
    }

    func draw(in context: GraphicsContext, look: Look) {
        for piece in pieces {
            var context = context
            context.concatenate(piece.transform)
            context.opacity *= piece.opacity
            let style = FillStyle(antialiased: !piece.isCrisp)
            switch piece.fill {
            case .color(let color): context.fill(piece.path, with: .color(color), style: style)
            case .gradient(let stops):
                let box = piece.path.boundingRect
                context.fill(piece.path, with: .linearGradient(
                    Gradient(stops: stops), startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.minX, y: box.maxY)
                ), style: style)
            case nil: break
            }
            if let stroke = piece.stroke { context.stroke(piece.path, with: .color(stroke), style: piece.line) }
            if let lettering = piece.lettering {
                let name = lettering.isHead ? look.details.head : lettering.isBold ? look.details.bold : look.details.body
                let text = context.resolve(
                    Text(lettering.text).font(.custom(name, fixedSize: lettering.size)).foregroundStyle(lettering.color)
                )
                let size = text.measure(in: CGSize(width: 1000, height: 1000))
                let origin = CGPoint(
                    x: lettering.at.x - size.width * lettering.anchor, y: lettering.at.y - text.firstBaseline(in: size)
                )
                context.draw(text, in: CGRect(origin: origin, size: size))
            }
        }
    }
}

private final class PictureReader: NSObject, XMLParserDelegate {
    var pieces: [Picture.Piece] = []
    var unknown: Set<String> = []
    private var groups = [Picture.Piece(transform: .identity)]
    private var gradients: [String: [Gradient.Stop]] = [:]
    private var gradientID = ""
    private var lettering: Picture.Lettering?

    func parser(
        _ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
        attributes a: [String: String] = [:]
    ) {
        func number(_ key: String, _ fallback: CGFloat = 0) -> CGFloat {
            guard let text = a[key] else { return fallback }
            guard let value = Double(text) else {
                unknown.insert("\(key)=\(text)")
                return fallback
            }
            return value
        }

        var piece = groups[groups.count - 1]
        if let transform = a["transform"] { piece.transform = read(transform: transform).concatenating(piece.transform) }
        if a["shape-rendering"] == "crispEdges" { piece.isCrisp = true }

        switch name {
        case "svg", "defs": return
        case "g":
            groups.append(piece)
            return
        case "linearGradient":
            gradientID = a["id"] ?? ""
            gradients[gradientID] = []
            return
        case "stop":
            if let shade = color(a["stop-color"]) {
                gradients[gradientID]?.append(Gradient.Stop(color: shade, location: number("offset")))
            }
            return
        case "text":
            let anchors: [String: CGFloat] = ["start": 0, "middle": 0.5, "end": 1]
            lettering = Picture.Lettering(
                text: "", at: CGPoint(x: number("x"), y: number("y")), size: number("font-size", 16),
                isBold: number("font-weight", 400) >= 600, isHead: a["font-family"] != nil,
                anchor: anchors[a["text-anchor"] ?? "start"] ?? 0, color: color(a["fill"]) ?? .black
            )
            return
        case "rect":
            let box = CGRect(x: number("x"), y: number("y"), width: max(0, number("width")), height: max(0, number("height")))
            let radius = min(number("rx"), min(box.width, box.height) / 2)
            piece.path = radius > 0 ? Path(roundedRect: box, cornerRadius: radius, style: .circular) : Path(box)
        case "circle":
            let r = max(0, number("r"))
            piece.path = Path(ellipseIn: CGRect(x: number("cx") - r, y: number("cy") - r, width: r * 2, height: r * 2))
        case "ellipse":
            let rx = number("rx"), ry = number("ry")
            piece.path = Path(ellipseIn: CGRect(x: number("cx") - rx, y: number("cy") - ry, width: rx * 2, height: ry * 2))
        case "path":
            if let path = PathReader.path(a["d"] ?? "") { piece.path = path } else { unknown.insert("path \(a["d"] ?? "")") }
        default:
            unknown.insert(name)
            return
        }

        piece.opacity = number("opacity", 1)
        if let fill = a["fill"], fill.hasPrefix("url(#") {
            piece.fill = gradients[String(fill.dropFirst(5).dropLast())].map { .gradient($0) }
            if piece.fill == nil { unknown.insert(fill) }
        } else {
            piece.fill = color(a["fill"]).map { .color($0) }
        }
        piece.stroke = color(a["stroke"])
        piece.line = StrokeStyle(
            lineWidth: number("stroke-width", 1), lineCap: a["stroke-linecap"] == "round" ? .round : .butt,
            lineJoin: a["stroke-linejoin"] == "round" ? .round : .miter,
            dash: (a["stroke-dasharray"] ?? "").split(separator: " ").compactMap { Double($0).map { CGFloat($0) } }
        )
        pieces.append(piece)
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { lettering?.text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == "g" { groups.removeLast() }
        if name == "text", let text = lettering {
            var piece = groups[groups.count - 1]
            piece.lettering = text
            pieces.append(piece)
            lettering = nil
        }
    }

    private func color(_ text: String?) -> Color? {
        guard let text, text != "none" else { return nil }
        var digits = String(text.dropFirst())
        if digits.count == 3 { digits = digits.map { "\($0)\($0)" }.joined() }
        guard text.hasPrefix("#"), digits.count == 6, let hex = UInt32(digits, radix: 16) else {
            unknown.insert(text)
            return nil
        }
        return Color(hex: hex)
    }

    /// Reads lists such as "translate(20 4) scale(-1 1)". The last one applies to the shape first.
    private func read(transform text: String) -> CGAffineTransform {
        var result = CGAffineTransform.identity
        for part in text.split(separator: ")") {
            let halves = part.split(separator: "(")
            let n = halves.count == 2 ? halves[1].split(whereSeparator: { " ,".contains($0) }).compactMap { Double($0) } : []
            let name = halves.first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            switch (name, n.count) {
            case ("translate", 2): result = result.translatedBy(x: n[0], y: n[1])
            case ("scale", 1): result = result.scaledBy(x: n[0], y: n[0])
            case ("scale", 2): result = result.scaledBy(x: n[0], y: n[1])
            case ("rotate", 1): result = result.rotated(by: n[0] * .pi / 180)
            case ("rotate", 3):
                result = result.translatedBy(x: n[1], y: n[2]).rotated(by: n[0] * .pi / 180).translatedBy(x: -n[1], y: -n[2])
            default: unknown.insert(text)
            }
        }
        return result
    }
}

/// Turns SVG path text into a path.
enum PathReader {
    private enum Token {
        case command(Character)
        case number(CGFloat)
    }

    static func path(_ text: String) -> Path? {
        guard let tokens = tokens(text) else { return nil }
        var path = Path()
        var index = 0
        var at = CGPoint.zero, start = CGPoint.zero
        // The last control point, which smooth curves mirror.
        var cubic: CGPoint?, quad: CGPoint?
        var command: Character?

        func numbers(_ count: Int) -> [CGFloat]? {
            guard index + count <= tokens.count else { return nil }
            var found: [CGFloat] = []
            for token in tokens[index..<index + count] {
                guard case .number(let value) = token else { return nil }
                found.append(value)
            }
            index += count
            return found
        }

        while index < tokens.count {
            if case .command(let next) = tokens[index] {
                command = next
                index += 1
            }
            guard let current = command else { return nil }
            let isRelative = current.isLowercase
            let base = isRelative ? at : .zero
            func point(_ n: [CGFloat], _ i: Int) -> CGPoint { CGPoint(x: base.x + n[i], y: base.y + n[i + 1]) }
            func mirrored(_ control: CGPoint?) -> CGPoint {
                control.map { CGPoint(x: 2 * at.x - $0.x, y: 2 * at.y - $0.y) } ?? at
            }
            var nextCubic: CGPoint?, nextQuad: CGPoint?

            switch Character(current.uppercased()) {
            case "M":
                guard let n = numbers(2) else { return nil }
                at = point(n, 0)
                start = at
                path.move(to: at)
                // More pairs after a move are lines.
                command = isRelative ? "l" : "L"
            case "L":
                guard let n = numbers(2) else { return nil }
                at = point(n, 0)
                path.addLine(to: at)
            case "H":
                guard let n = numbers(1) else { return nil }
                at.x = base.x + n[0]
                path.addLine(to: at)
            case "V":
                guard let n = numbers(1) else { return nil }
                at.y = base.y + n[0]
                path.addLine(to: at)
            case "C":
                guard let n = numbers(6) else { return nil }
                let control = point(n, 2), end = point(n, 4)
                path.addCurve(to: end, control1: point(n, 0), control2: control)
                at = end
                nextCubic = control
            case "S":
                guard let n = numbers(4) else { return nil }
                let control = point(n, 0), end = point(n, 2)
                path.addCurve(to: end, control1: mirrored(cubic), control2: control)
                at = end
                nextCubic = control
            case "Q":
                guard let n = numbers(4) else { return nil }
                let control = point(n, 0), end = point(n, 2)
                path.addQuadCurve(to: end, control: control)
                at = end
                nextQuad = control
            case "T":
                guard let n = numbers(2) else { return nil }
                let control = mirrored(quad), end = point(n, 0)
                path.addQuadCurve(to: end, control: control)
                at = end
                nextQuad = control
            case "A":
                guard let n = numbers(7) else { return nil }
                let end = point(n, 5)
                // Every arc in the drawings is part of a circle.
                addArc(&path, from: at, to: end, radius: n[0], isLarge: n[3] != 0, isClockwise: n[4] != 0)
                at = end
            case "Z":
                path.closeSubpath()
                at = start
                command = nil
            default: return nil
            }
            (cubic, quad) = (nextCubic, nextQuad)
        }
        return path
    }

    private static func addArc(
        _ path: inout Path, from a: CGPoint, to b: CGPoint, radius: CGFloat, isLarge: Bool, isClockwise: Bool
    ) {
        let dx = b.x - a.x, dy = b.y - a.y
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance > 0, radius > 0 else { return path.addLine(to: b) }
        // A radius too small to reach is stretched until it does.
        let r = max(radius, distance / 2)
        let rise = max(0, r * r - distance * distance / 4).squareRoot() * (isLarge == isClockwise ? -1 : 1)
        let center = CGPoint(x: (a.x + b.x) / 2 - dy / distance * rise, y: (a.y + b.y) / 2 + dx / distance * rise)
        let from = atan2(a.y - center.y, a.x - center.x)
        var turn = atan2(b.y - center.y, b.x - center.x) - from
        if isClockwise, turn <= 0 { turn += 2 * .pi }
        if !isClockwise, turn >= 0 { turn -= 2 * .pi }
        path.addRelativeArc(center: center, radius: r, startAngle: .radians(from), delta: .radians(turn))
    }

    private static func tokens(_ text: String) -> [Token]? {
        var tokens: [Token] = []
        let bytes = Array(text.utf8)
        var i = 0
        func isDigit(_ i: Int) -> Bool { i < bytes.count && (48...57).contains(bytes[i]) }
        while i < bytes.count {
            let byte = bytes[i]
            if byte == 32 || byte == 44 || byte == 10 {
                i += 1
            } else if (65...90).contains(byte) || (97...122).contains(byte) {
                tokens.append(.command(Character(UnicodeScalar(byte))))
                i += 1
            } else {
                let start = i
                if byte == 45 || byte == 43 { i += 1 }
                while isDigit(i) { i += 1 }
                if i < bytes.count, bytes[i] == 46 {
                    i += 1
                    while isDigit(i) { i += 1 }
                }
                // Tiny numbers are written like 1e-7.
                if i < bytes.count, bytes[i] == 101 {
                    i += 1
                    if i < bytes.count, bytes[i] == 45 || bytes[i] == 43 { i += 1 }
                    while isDigit(i) { i += 1 }
                }
                guard let value = Double(String(decoding: bytes[start..<i], as: UTF8.self)) else { return nil }
                tokens.append(.number(value))
            }
        }
        return tokens
    }
}

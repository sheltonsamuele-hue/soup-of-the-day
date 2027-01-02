import JavaScriptCore
import SwiftUI

/// Asks design/styles.js for a look's picture or words. The preview page uses the same file, so both always match.
final class Artist {
    static let shared = Artist()

    enum Size {
        /// Today, with a hint of where the next piece goes.
        case live
        /// A finished day.
        case small
        /// A finished day on the shelf, which some looks draw differently.
        case cover
    }

    private let lock = NSLock()
    private let script: JSValue?
    private var pictures: [String: Picture] = [:]

    private init() {
        guard let url = Bundle.main.url(forResource: "styles", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8), let context = JSContext()
        else {
            script = nil
            return
        }
        context.evaluateScript(source)
        script = context.evaluateScript("""
        ({
          scene: (id, c) => SOUP.scene(id, c),
          words: (kind, id, args) => SOUP.STYLES[id][kind](...args)
        })
        """)
    }

    func words(_ kind: String, _ look: Look, _ arguments: [Any]) -> String? {
        lock.withLock { text(script?.invokeMethod("words", withArguments: [kind, look.rawValue, arguments])) }
    }

    func picture(_ look: Look, items: [Ingredient], seed: Int, isAsleep: Bool = false, size: Size = .live,
                 plan: [[String: String]] = []) -> Picture? {
        let names = items.map(\.rawValue)
        let key = "\(look.rawValue) \(names.joined(separator: ",")) \(seed) \(isAsleep) \(size) \(plan.count)"
        return lock.withLock {
            if let known = pictures[key] { return known }
            let options: [String: Any] = [
                "items": names, "seed": seed, "nap": isAsleep, "mini": size != .live, "cover": size == .cover, "plan": plan,
            ]
            guard let svg = text(script?.invokeMethod("scene", withArguments: [look.rawValue, options])),
                  let picture = Picture(svg: svg)
            else { return nil }
            if pictures.count > 60 { pictures = [:] }
            pictures[key] = picture
            return picture
        }
    }

    private func text(_ value: JSValue?) -> String? {
        guard let value, value.isString else { return nil }
        return value.toString()
    }
}

/// A look's picture, filling whatever space it gets. Its background runs on past the edges.
struct SceneView: View {
    static let space = CGSize(width: 390, height: 340)

    let look: Look
    let items: [Ingredient]
    let day: Day
    var isAsleep = false
    var size = Artist.Size.live
    var plan: [[String: String]] = []

    var body: some View {
        let picture = Artist.shared.picture(look, items: items, seed: day.seed, isAsleep: isAsleep, size: size, plan: plan)
        Canvas { context, size in
            let scale = min(size.width / Self.space.width, size.height / Self.space.height)
            context.translateBy(
                x: (size.width - Self.space.width * scale) / 2, y: (size.height - Self.space.height * scale) / 2
            )
            context.scaleBy(x: scale, y: scale)
            picture?.draw(in: context, look: look)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

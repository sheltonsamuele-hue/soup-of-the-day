import SwiftUI

struct BookView: View {
    @EnvironmentObject private var model: KitchenModel

    private var look: Look { model.look }

    var body: some View {
        SheetPage(title: model.look.details.shelf) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if model.kitchen.pot.items.isEmpty {
                        Text(look.isSoup ? "Finish a task to start today’s soup." : "Finish a task to start today’s.")
                    } else if !look.isSoup {
                        Text("Today so far: \(model.kitchen.pot.items.count) done. It joins the others here when the day ends.")
                    } else {
                        Text("Simmering now: \(model.kitchen.pot.name.lowercased()). It’s added to the book when the day ends.")
                        Button("Serve it now") { model.serve() }.buttonStyle(PlainButton())
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14, alignment: .top)], spacing: 20) {
                        ForEach(model.kitchen.book) { soup in
                            NavigationLink { SoupView(soup: soup) } label: {
                                VStack(spacing: 4) {
                                    DayArt(soup: soup, height: look.isSoup ? 92 : 128)
                                    Text(look.itemName(soup)).lettering(.bold).multilineTextAlignment(.center)
                                    Text("\(soup.day.start().formatted(.dateTime.month(.abbreviated).day())), \(soup.items.count) \(soup.items.count == 1 ? "task" : "tasks")")
                                        .lettering(.small)
                                        .foregroundStyle(Tone.muted)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// A finished day, drawn in the current look.
struct DayArt: View {
    let soup: Soup
    var mood: Mood?
    let height: CGFloat
    @Environment(\.look) private var look

    var body: some View {
        let items = soup.items.map(\.ingredient)
        switch look {
        case .soup: PotView(items: items, mood: mood).frame(height: height)
        case .plain: EmptyView()
        default:
            SceneView(look: look, items: items, day: soup.day, size: .cover)
                .frame(width: height * SceneView.space.width / SceneView.space.height, height: height)
                .clipShape(RoundedRectangle(cornerRadius: min(look.radius, 12)))
        }
    }
}

struct SoupView: View {
    let soup: Soup
    @Environment(\.look) private var look

    var body: some View {
        LookList {
            DayArt(soup: soup, mood: .happy, height: 170)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            ForEach(soup.items) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                    Text(detail(item))
                        .lettering(.small)
                        .foregroundStyle(Tone.muted)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Tone.page)
        .foregroundStyle(Tone.ink)
        .navigationTitle(look.itemName(soup))
    }

    private func detail(_ item: Finished) -> String {
        let first = look.isSoup ? item.ingredient.name : item.at.formatted(date: .omitted, time: .shortened)
        return item.minutes.map { "\(first), \(Wording.duration($0))" } ?? first
    }
}

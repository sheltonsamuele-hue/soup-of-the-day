import SwiftUI

struct BookView: View {
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        SheetPage(title: "Recipe book") {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if model.kitchen.pot.items.isEmpty {
                        Text("Finish a task to start today’s soup.")
                    } else {
                        Text("Simmering now: \(model.kitchen.pot.name.lowercased()). It’s added to the book when the day ends.")
                        Button("Serve it now") { model.serve() }.buttonStyle(PlainButton())
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14, alignment: .top)], spacing: 20) {
                        ForEach(model.kitchen.book) { soup in
                            NavigationLink { SoupView(soup: soup) } label: {
                                VStack(spacing: 4) {
                                    PotView(items: soup.items.map(\.ingredient), mood: nil).frame(height: 92)
                                    Text(soup.name).font(.headline).multilineTextAlignment(.center)
                                    Text("\(soup.day.start().formatted(.dateTime.month(.abbreviated).day())), \(soup.items.count) \(soup.items.count == 1 ? "task" : "tasks")")
                                        .font(.subheadline)
                                        .foregroundStyle(Color.mutedInk)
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

struct SoupView: View {
    let soup: Soup

    var body: some View {
        List {
            PotView(items: soup.items.map(\.ingredient), mood: .happy)
                .frame(height: 150)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            ForEach(soup.items) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                    Text(item.minutes.map { "\(item.ingredient.name), \(Wording.duration($0))" } ?? item.ingredient.name)
                        .font(.subheadline)
                        .foregroundStyle(Color.mutedInk)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.linen)
        .foregroundStyle(Color.iron)
        .navigationTitle(soup.name)
    }
}

import SwiftUI
import UniformTypeIdentifiers

/// Shown when the saved file can't be read, so nothing gets written over it.
struct RecoveryView: View {
    let reason: String

    @EnvironmentObject private var model: KitchenModel
    @State private var isPicking = false
    @State private var isConfirming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PotView(items: [], mood: .asleep).frame(height: 130)
                Text("Your tasks couldn’t be opened").lettering(.title).accessibilityAddTraits(.isHeader)
                Text("Nothing has been changed or deleted. \(reason)")
                Button("Try again") { model.load() }.buttonStyle(SoupButton())
                Button("Restore a backup") { isPicking = true }.buttonStyle(PlainButton())
                Button("Start fresh") { isConfirming = true }.buttonStyle(PlainButton())
            }
            .padding(24)
        }
        .background(Tone.page)
        .foregroundStyle(Tone.ink)
        .modifier(BackupPicker(isPicking: $isPicking))
        .confirmationDialog("Start with an empty list?", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Start fresh") { model.startFresh() }
        } message: {
            Text("The file that couldn’t be opened is kept on this iPhone.")
        }
    }
}

/// Lets someone choose a backup file, then confirms before replacing anything.
struct BackupPicker: ViewModifier {
    @Binding var isPicking: Bool
    @EnvironmentObject private var model: KitchenModel
    @State private var picked: Data?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isPicking, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let isScoped = url.startAccessingSecurityScopedResource()
                    defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    Task {
                        // The question can't appear until the file picker has finished closing.
                        try? await Task.sleep(for: .seconds(0.6))
                        picked = data
                    }
                } catch {
                    model.problem = "Couldn’t open that file: \(error.localizedDescription)"
                }
            }
            .alert("Replace everything in the app?", isPresented: .init(
                get: { picked != nil }, set: { if !$0 { picked = nil } }
            ), presenting: picked) { data in
                Button("Replace", role: .destructive) { model.restore(data) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Your tasks and finished days here are swapped for the ones in the backup.")
            }
    }
}

struct BackupFile: FileDocument {
    static let readableContentTypes = [UTType.json]
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

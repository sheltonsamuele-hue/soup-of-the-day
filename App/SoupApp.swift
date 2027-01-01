import EventKit
import SwiftUI

@main
struct SoupApp: App {
    @StateObject private var model: KitchenModel
    @Environment(\.scenePhase) private var phase
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    init() {
        #if DEBUG
        // Screen tests start from an empty list.
        if ProcessInfo.processInfo.arguments.contains("-startEmpty") {
            let store = KitchenStore.current()
            try? FileManager.default.removeItem(at: store.fileURL)
            try? FileManager.default.removeItem(at: store.directory.appendingPathComponent("task.json"))
        }
        #endif
        _model = StateObject(wrappedValue: KitchenModel())
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let problem = model.loadProblem {
                    RecoveryView(reason: problem)
                } else {
                    HomeView()
                }
            }
            .environmentObject(model)
            .tint(Color.sage)
            .preferredColorScheme(.light)
            .alert("That didn’t work", isPresented: .init(
                get: { model.problem != nil && model.sheet == nil }, set: { if !$0 { model.problem = nil } }
            )) {
                Button("OK") {}
            } message: {
                Text(model.problem ?? "")
            }
            .onChange(of: phase, initial: true) {
                guard phase == .active else { return }
                model.tick()
                model.syncSoon()
            }
            .onReceive(ticker) { _ in model.tick() }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: RunLoop.main)) { _ in
                model.syncSoon()
            }
        }
    }
}

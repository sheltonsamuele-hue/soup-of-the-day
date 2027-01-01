import SwiftUI

struct SoupButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.enamel)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Color.sage, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
    }
}

struct PlainButton: ButtonStyle {
    var isOn = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.iron)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 5)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(isOn ? Color.paleSage : .clear, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(isOn ? Color.iron : Color.line, lineWidth: isOn ? 2 : 1))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct ToastView: View {
    let toast: Toast
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        HStack(spacing: 4) {
            Text(toast.text).frame(maxWidth: .infinity, alignment: .leading)
            if let item = toast.fix {
                Button("Fix time") {
                    model.toast = nil
                    model.sheet = .fix(item, suggestion: item.minutes ?? 15, ranFor: nil)
                }
                .frame(minHeight: 44)
                .padding(.horizontal, 8)
            }
            if let overload = toast.overload {
                Button("Get help") {
                    model.toast = nil
                    model.sheet = .help(overload.task, over: overload.over)
                }
                .frame(minHeight: 44)
                .padding(.horizontal, 8)
            }
            if toast.canUndo {
                Button("Undo") { model.undoLast() }
                    .frame(minHeight: 44)
                    .padding(.horizontal, 8)
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color.linen)
        .tint(Color.linen)
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .frame(minHeight: 52)
        .background(Color.iron, in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 14)
        .task(id: toast.id) {
            UIAccessibility.post(notification: .announcement, argument: toast.text)
            try? await Task.sleep(for: .seconds(toast.canUndo || toast.fix != nil || toast.overload != nil ? 12 : 3.5))
            if !Task.isCancelled, model.toast?.id == toast.id { model.toast = nil }
        }
    }
}

/// The frame every sheet shares: a title, a Close button, and room for messages.
struct SheetPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        NavigationStack {
            content
                .scrollContentBackground(.hidden)
                .background(Color.linen)
                .foregroundStyle(Color.iron)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { model.sheet = nil } }
                }
        }
        .tint(Color.sage)
        .alert("That didn’t work", isPresented: .init(
            get: { model.problem != nil }, set: { if !$0 { model.problem = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(model.problem ?? "")
        }
    }
}

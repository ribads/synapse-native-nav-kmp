import SwiftUI
import UIKit

/// Toolbar items for one screen's chrome. Confirm actions take the confirmation placement, which iOS renders
/// prominently. A close affordance replaces the back button, which the caller hides.
@available(iOS 26.0, *)
struct ChromeToolbar: ToolbarContent {
    let chrome: SNNChrome?
    let entry: any SNNEntry

    var body: some ToolbarContent {
        if chrome?.leading == .close {
            ToolbarItem(placement: .topBarLeading) {
                Button(role: .close) { entry.performLeadingAction() }
            }
        } else if chrome?.leading == .guardedBack {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    entry.performLeadingAction()
                } label: {
                    Label("Back", systemImage: "chevron.backward")
                }
            }
        }

        if let segments = chrome?.segments, segments.count >= 2 {
            let clampedSelection = min(max(chrome?.selectedSegmentIndex ?? 0, 0), segments.count - 1)
            ToolbarItem(placement: .principal) {
                Picker("", selection: Binding(
                    get: { clampedSelection },
                    set: { newIndex in
                        guard newIndex != clampedSelection else { return }
                        entry.performSegmentSelected(newIndex)
                    }
                )) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { index, label in
                        Text(label).tag(index)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
        }

        let standardActions = actions { $0.role != .confirm }
        if !standardActions.isEmpty {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ForEach(standardActions, id: \.identifier) { action in
                    ChromeActionView(action: action, entry: entry)
                }
            }
        }

        let confirmActions = actions { $0.role == .confirm }
        if !confirmActions.isEmpty {
            ToolbarItemGroup(placement: .confirmationAction) {
                ForEach(confirmActions, id: \.identifier) { action in
                    ChromeActionView(action: action, entry: entry)
                }
            }
        }
    }

    private func actions(where matches: (SNNChromeAction) -> Bool) -> [SNNChromeAction] {
        (chrome?.actions ?? []).filter(matches)
    }
}

@available(iOS 26.0, *)
private struct ChromeActionView: View {
    let action: SNNChromeAction
    let entry: any SNNEntry

    var body: some View {
        if action.isLoading {
            ProgressView()
                .accessibilityLabel(Text(action.title))
        } else if let items = action.menuItems {
            Menu {
                ForEach(items, id: \.identifier) { item in
                    Button(role: buttonRole(item.role)) {
                        entry.performAction(item.identifier)
                    } label: {
                        ChromeLabel(title: item.title, sfSymbol: item.sfSymbol, image: item.image, badged: false)
                    }
                    .disabled(!item.enabled)
                }
            } label: {
                ChromeLabel(title: action.title, sfSymbol: action.sfSymbol, image: action.image, badged: false)
            }
            .disabled(!action.enabled)
        } else {
            Button(role: buttonRole(action.role)) {
                entry.performAction(action.identifier)
            } label: {
                ChromeLabel(title: action.title, sfSymbol: action.sfSymbol, image: action.image, badged: action.badged)
            }
            .disabled(!action.enabled)
        }
    }

    private func buttonRole(_ role: SNNChromeRole) -> ButtonRole? {
        switch role {
        case .destructive: .destructive
        case .confirm: .confirm
        case .standard: nil
        }
    }
}

/// The title always travels with the icon: it is the accessibility label, and what the system shows when it moves
/// an item into a menu. The toolbar decides whether to show it.
@available(iOS 26.0, *)
private struct ChromeLabel: View {
    let title: String
    let sfSymbol: String?
    let image: UIImage?
    let badged: Bool

    var body: some View {
        if let sfSymbol {
            Label {
                Text(title)
            } icon: {
                iconWithBadge(Image(systemName: sfSymbol))
            }
        } else if let image {
            Label {
                Text(title)
            } icon: {
                iconWithBadge(Image(uiImage: image).renderingMode(.template))
            }
        } else {
            Text(title)
        }
    }

    @ViewBuilder
    private func iconWithBadge<IconView: View>(_ icon: IconView) -> some View {
        if badged {
            icon.overlay(alignment: .topTrailing) {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)
                    .offset(x: 3, y: -3)
            }
        } else {
            icon
        }
    }
}

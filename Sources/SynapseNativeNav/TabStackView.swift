import SwiftUI

/// One tab's `NavigationStack`. A root without chrome hides the navigation bar, as the screen draws its own header,
/// but still sets `navigationTitle`, which iOS 26 reads to label the floating tab bar.
@available(iOS 26.0, *)
struct TabStackView: View {
    let model: NavigationModel
    let tab: SNNTab

    var body: some View {
        NavigationStack(path: pathBinding) {
            HostedScreenView(
                entry: tab.root,
                chrome: model.chromes[tab.root.uid],
                fallbackTitle: tab.title,
                isRoot: true,
                isTabbed: true
            )
            .navigationDestination(for: RouteEntry.self) { route in
                HostedScreenView(
                    entry: route.entry,
                    chrome: model.chromes[route.entry.uid],
                    fallbackTitle: "",
                    isRoot: false,
                    isTabbed: true
                )
            }
        }
    }

    private var pathBinding: Binding<[RouteEntry]> {
        Binding(
            get: { model.path(for: tab.identifier) },
            set: { newPath in
                model.applyNativePathChange(tabId: tab.identifier, newPath: newPath)
            }
        )
    }
}

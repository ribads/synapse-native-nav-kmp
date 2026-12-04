import SwiftUI

@available(iOS 26.0, *)
struct StackShellView: View {
    let model: StackShellModel

    var body: some View {
        NavigationStack(path: pathBinding) {
            HostedScreenView(
                entry: model.root,
                chrome: model.chromes[model.root.uid],
                fallbackTitle: "",
                isRoot: true,
                isTabbed: false
            )
            .navigationDestination(for: RouteEntry.self) { route in
                HostedScreenView(
                    entry: route.entry,
                    chrome: model.chromes[route.entry.uid],
                    fallbackTitle: "",
                    isRoot: false,
                    isTabbed: false
                )
            }
        }
    }

    private var pathBinding: Binding<[RouteEntry]> {
        Binding(
            get: { model.path },
            set: { newPath in
                model.applyNativePathChange(newPath)
            }
        )
    }
}

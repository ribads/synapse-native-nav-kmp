import SwiftUI
import UIKit

@available(iOS 26.0, *)
struct ModalStackView: View {
    let model: NavigationModel

    var body: some View {
        if let modal = model.modal {
            NavigationStack(path: pathBinding) {
                HostedScreenView(
                    entry: modal.root,
                    chrome: model.chromes[modal.root.uid],
                    fallbackTitle: "",
                    isRoot: true,
                    isTabbed: false,
                    isModal: true
                )
                .navigationDestination(for: RouteEntry.self) { route in
                    HostedScreenView(
                        entry: route.entry,
                        chrome: model.chromes[route.entry.uid],
                        fallbackTitle: "",
                        isRoot: false,
                        isTabbed: false,
                        isModal: true
                    )
                }
            }
            .tint(model.inheritedTintColor.map(Color.init(uiColor:)))
        }
    }

    private var pathBinding: Binding<[RouteEntry]> {
        Binding(
            get: { model.modal?.path ?? [] },
            set: { newPath in
                model.applyNativeModalPathChange(newPath)
            }
        )
    }
}

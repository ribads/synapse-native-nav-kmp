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
            .background(ModalTintBridge(tintColor: model.inheritedTintColor))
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

/// Applies the shell container's UIKit `tintColor` to the modal presentation hierarchy, since UIKit mounts
/// presented controllers directly under the window rather than beneath the presenting container view.
@available(iOS 26.0, *)
private struct ModalTintBridge: UIViewControllerRepresentable {
    let tintColor: UIColor?

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.isUserInteractionEnabled = false
        controller.view.backgroundColor = .clear
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard let tintColor else { return }
        var current: UIViewController? = uiViewController
        while let vc = current {
            if vc.viewIfLoaded?.tintColor != tintColor {
                vc.viewIfLoaded?.tintColor = tintColor
            }
            if vc.presentingViewController != nil { break }
            current = vc.parent
        }
    }
}

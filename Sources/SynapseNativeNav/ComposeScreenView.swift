import SwiftUI
import UIKit

/// Embeds the view controller an entry caches, so SwiftUI re-evaluation never recreates the screen.
@available(iOS 26.0, *)
struct ComposeScreenView: UIViewControllerRepresentable {
    let viewController: UIViewController

    func makeUIViewController(context: Context) -> UIViewController {
        configureScrollEdgeEffects(in: viewController)
        return viewController
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        configureScrollEdgeEffects(in: uiViewController)
    }

    // Keep top Liquid Glass scroll-edge blur soft even when segmented controls occupy `.principal`,
    // and suppress spurious edge effects on Compose's internal input scroll view or non-top edges.
    private func configureScrollEdgeEffects(in controller: UIViewController) {
        controller.loadViewIfNeeded()
        let proxyScrollView = controller.contentScrollView(for: .top)
        if let proxyScrollView {
            proxyScrollView.topEdgeEffect.style = .soft
            proxyScrollView.leftEdgeEffect.isHidden = true
            proxyScrollView.rightEdgeEffect.isHidden = true
            proxyScrollView.bottomEdgeEffect.isHidden = true
        }
        suppressAuxiliaryScrollEffects(in: controller.view, keeping: proxyScrollView)
    }

    private func suppressAuxiliaryScrollEffects(in view: UIView, keeping primary: UIScrollView?) {
        if let scrollView = view as? UIScrollView, scrollView !== primary {
            scrollView.topEdgeEffect.isHidden = true
            scrollView.leftEdgeEffect.isHidden = true
            scrollView.rightEdgeEffect.isHidden = true
            scrollView.bottomEdgeEffect.isHidden = true
        }
        for subview in view.subviews {
            suppressAuxiliaryScrollEffects(in: subview, keeping: primary)
        }
    }
}

import ObjectiveC
import SwiftUI
import UIKit

/// Intercepts `UITabBarController` tab selection for `SNNTabAction` items before UIKit switches `selectedTab`,
/// preventing empty-tab selection while keeping SwiftUI's internal tab coordinator intact for real tabs.
@available(iOS 26.0, *)
struct TabBarControllerBridge: UIViewControllerRepresentable {
    let model: NavigationModel
    let selection: String
    let actionStates: [String: TabActionState]

    func makeCoordinator() -> ForwardingTabBarDelegate {
        ForwardingTabBarDelegate(model: model)
    }

    func makeUIViewController(context: Context) -> BridgeProbeViewController {
        let controller = BridgeProbeViewController()
        controller.onHierarchyUpdated = { [weak coordinator = context.coordinator] probe in
            coordinator?.attachIfNeeded(from: probe)
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: BridgeProbeViewController, context: Context) {
        _ = selection
        _ = actionStates
        context.coordinator.attachIfNeeded(from: uiViewController)
    }
}

@available(iOS 26.0, *)
@MainActor
final class BridgeProbeViewController: UIViewController {
    var onHierarchyUpdated: ((UIViewController) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        if parent != nil {
            onHierarchyUpdated?(self)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        onHierarchyUpdated?(self)
    }
}

@available(iOS 26.0, *)
@MainActor
final class ForwardingTabBarDelegate: NSObject, UITabBarControllerDelegate {
    private let model: NavigationModel
    nonisolated(unsafe) private weak var original: (any UITabBarControllerDelegate)?
    private weak var attachedController: UITabBarController?
    private var searchTabObservations: [ObjectIdentifier: NSKeyValueObservation] = [:]
    private var isSyncScheduled = false

    init(model: NavigationModel) {
        self.model = model
    }

    func attachIfNeeded(from probe: UIViewController) {
        if let tint = probe.view.tintColor, model.inheritedTintColor != tint {
            model.inheritedTintColor = tint
        }
        guard let tabBarController = resolveTabBarController(from: probe) else { return }
        attachedController = tabBarController
        if tabBarController.delegate !== self {
            original = tabBarController.delegate
            tabBarController.delegate = self
        }
        scheduleActionTabSync()
    }

    override func responds(to aSelector: Selector!) -> Bool {
        if super.responds(to: aSelector) { return true }
        return original?.responds(to: aSelector) ?? false
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original, original.responds(to: aSelector) {
            return original
        }
        return super.forwardingTarget(for: aSelector)
    }

    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if let action = resolvedAction(for: tab, in: tabBarController) {
            if model.triggerAction(action.identifier) {
                let style: UIImpactFeedbackGenerator.FeedbackStyle = action.role == .prominent ? .medium : .light
                UIImpactFeedbackGenerator(style: style, view: tabBarController.tabBar).impactOccurred()
            }
            return false
        }
        return original?.tabBarController?(tabBarController, shouldSelectTab: tab) ?? true
    }

    private func scheduleActionTabSync() {
        guard !isSyncScheduled else { return }
        isSyncScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isSyncScheduled = false
            guard let tabBarController = self.attachedController else { return }
            self.applyActionTabSync(in: tabBarController)
        }
    }

    private func applyActionTabSync(in tabBarController: UITabBarController) {
        let resolvedStyle = resolveAuxiliaryOrbStyle(in: tabBarController)
        if model.auxiliaryOrbStyle != resolvedStyle {
            model.auxiliaryOrbStyle = resolvedStyle
        }
        let supportsInProcessDetachment = resolvedStyle == .horizontalBottomOrb && hasInProcessPlatter(in: tabBarController.tabBar)

        let count = min(tabBarController.tabs.count, model.tabBarItems.count)
        var liveSearchIds = Set<ObjectIdentifier>()
        var needsTabBarLayout = false

        for index in 0..<count {
            guard let action = model.tabBarItems[index] as? SNNTabAction else { continue }
            let uikitTab = tabBarController.tabs[index]
            if supportsInProcessDetachment, let searchTab = uikitTab as? UISearchTab {
                let key = ObjectIdentifier(searchTab)
                liveSearchIds.insert(key)
                if !searchTab.automaticallyActivatesSearch {
                    searchTab.automaticallyActivatesSearch = true
                    needsTabBarLayout = true
                }
                if searchTabObservations[key] == nil {
                    searchTabObservations[key] = searchTab.observe(\.automaticallyActivatesSearch, options: [.new]) { [weak self] _, change in
                        guard change.newValue == false else { return }
                        DispatchQueue.main.async { [weak self] in
                            self?.scheduleActionTabSync()
                        }
                    }
                }
            }
            let interactive = model.isActionInteractive(action.identifier)
            if uikitTab.isEnabled != interactive {
                uikitTab.isEnabled = interactive
            }
        }
        if searchTabObservations.count != liveSearchIds.count {
            searchTabObservations = searchTabObservations.filter { liveSearchIds.contains($0.key) }
        }
        if needsTabBarLayout {
            tabBarController.tabBar.setNeedsLayout()
        }
    }

    private func resolveAuxiliaryOrbStyle(in tabBarController: UITabBarController) -> AuxiliaryOrbStyle {
        let bounds = tabBarController.tabBar.bounds
        if bounds.height > bounds.width && bounds.width > 0 {
            return .verticalSideRail
        }
        if tabBarController.traitCollection.horizontalSizeClass == .regular {
            return .compactInlineOrFloatingTopBar
        }
        return .horizontalBottomOrb
    }

    // System-hosted vertical rails (such as iPhone Duo) lend their platter views out via _UITabBarHostedPlatterViewsHandle
    // and have no local _UITabBarItemPlatterView in tabBar.subviews; mutating automaticallyActivatesSearch there double-lends.
    private func hasInProcessPlatter(in tabBar: UITabBar) -> Bool {
        tabBar.subviews.contains { "\(type(of: $0))" == "_UITabBarItemPlatterView" }
    }

    private func resolvedAction(for tab: UITab, in tabBarController: UITabBarController) -> SNNTabAction? {
        if let index = tabBarController.tabs.firstIndex(of: tab),
           index < model.tabBarItems.count,
           let action = model.tabBarItems[index] as? SNNTabAction {
            return action
        }
        return model.tabBarItems.compactMap { $0 as? SNNTabAction }.first { $0.title == tab.title }
    }

    private func resolveTabBarController(from probe: UIViewController) -> UITabBarController? {
        if let direct = probe.tabBarController {
            return direct
        }
        var root: UIViewController = probe
        while let parent = root.parent {
            if let tbc = parent as? UITabBarController { return tbc }
            root = parent
        }
        return findTabBarController(in: root)
    }

    private func findTabBarController(in controller: UIViewController) -> UITabBarController? {
        if let tbc = controller as? UITabBarController { return tbc }
        for child in controller.children {
            if let found = findTabBarController(in: child) { return found }
        }
        return nil
    }
}

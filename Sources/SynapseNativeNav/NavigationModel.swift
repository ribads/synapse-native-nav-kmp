import SwiftUI

@available(iOS 26.0, *)
enum AuxiliaryOrbStyle: Equatable, Sendable {
    case horizontalBottomOrb
    case verticalSideRail
    case compactInlineOrFloatingTopBar
}

@available(iOS 26.0, *)
struct TabActionState: Hashable, Sendable {
    var isEnabled: Bool = true
    var isLoading: Bool = false

    var isInteractive: Bool { isEnabled && !isLoading }
}

@available(iOS 26.0, *)
struct ModalStackState {
    var root: any SNNEntry
    var path: [RouteEntry]
}

/// Observable mirror of the host's navigation state. The host publishes whole per-tab paths, optional modal stack,
/// action interactivity, and each screen's chrome; SwiftUI assigns paths to `NavigationStack` paths and reports
/// user-initiated pops and dismissals back.
@available(iOS 26.0, *)
@MainActor
@Observable
final class NavigationModel: ShellSink {
    let items: [SNNTabItem]
    let tabs: [SNNTab]
    /// Items rendered inside the main tab capsule: non-search tabs and inline actions in declared order.
    let platterTabItems: [SNNTabItem]
    /// Item occupying UIKit's trailing detached Liquid Glass auxiliary orb (`Tab(role: .search)`), either a search tab
    /// or the primary detached action when no search tab claims the slot.
    let auxiliaryTabItem: SNNTabItem?
    /// All items emitted into `TabView` in emission order (`platterTabItems` followed by `auxiliaryTabItem`).
    let tabBarItems: [SNNTabItem]
    let auxiliaryDetachedActionId: String?
    /// Detached actions rendered as floating Liquid Glass orbs above the tab bar when the auxiliary slot is occupied.
    let floatingDetachedActions: [SNNTabAction]

    var selection: String {
        didSet {
            if selection != oldValue && !suppressSelectionReport { host.tabSelected(selection) }
        }
    }
    var paths: [String: [RouteEntry]]
    var chromes: [Int64: SNNChrome] = [:]
    var tabBadges: [String: String] = [:]
    var actionStates: [String: TabActionState] = [:]
    var modal: ModalStackState?
    var inheritedTintColor: UIColor?
    var auxiliaryOrbStyle: AuxiliaryOrbStyle = .horizontalBottomOrb

    private let host: any SNNHost
    private let actionIds: Set<String>
    private var suppressSelectionReport = false

    init(host: any SNNHost, items: [SNNTabItem]) {
        let tabs = items.compactMap { $0 as? SNNTab }
        precondition(!tabs.isEmpty, "The tab bar needs at least one SNNTab")
        let firstSearchTab = tabs.first { $0.isSearch }
        let inlineItems = items.filter { item in
            if let tab = item as? SNNTab, tab === firstSearchTab { return false }
            guard let action = item as? SNNTabAction else { return true }
            return action.placement == .inline
        }
        let detachedActions = items.compactMap { item -> SNNTabAction? in
            guard let action = item as? SNNTabAction, action.placement == .detached else { return nil }
            return action
        }

        let auxiliaryItem: SNNTabItem?
        let auxiliaryActionId: String?
        let floatingActions: [SNNTabAction]
        if let firstSearchTab {
            auxiliaryItem = firstSearchTab
            auxiliaryActionId = nil
            floatingActions = detachedActions
        } else if let firstDetached = detachedActions.first {
            auxiliaryItem = firstDetached
            auxiliaryActionId = firstDetached.identifier
            floatingActions = Array(detachedActions.dropFirst())
        } else {
            auxiliaryItem = nil
            auxiliaryActionId = nil
            floatingActions = detachedActions
        }

        self.host = host
        self.items = items
        self.tabs = tabs
        self.platterTabItems = inlineItems
        self.auxiliaryTabItem = auxiliaryItem
        self.tabBarItems = inlineItems + [auxiliaryItem].compactMap { $0 }
        self.auxiliaryDetachedActionId = auxiliaryActionId
        self.floatingDetachedActions = floatingActions
        self.actionIds = Set(items.compactMap { ($0 as? SNNTabAction)?.identifier })
        self.selection = tabs[0].identifier
        self.paths = Dictionary(uniqueKeysWithValues: tabs.map { ($0.identifier, [RouteEntry]()) })
    }

    var isSelectedTabHidingTabBar: Bool {
        guard let top = paths[selection]?.last?.entry else { return false }
        return top.isFullScreen || top.hidesTabBar
    }

    func path(for tabId: String) -> [RouteEntry] {
        paths[tabId] ?? []
    }

    func actionState(for actionId: String) -> TabActionState {
        actionStates[actionId] ?? TabActionState()
    }

    func isAction(_ itemId: String) -> Bool {
        actionIds.contains(itemId)
    }

    func isActionInteractive(_ actionId: String) -> Bool {
        actionState(for: actionId).isInteractive
    }

    /// The person chose a tab bar item: a tab becomes the selection, an interactive action is reported and leaves
    /// selection unchanged.
    @discardableResult
    func choose(_ itemId: String) -> Bool {
        if actionIds.contains(itemId) {
            return triggerAction(itemId)
        }
        selection = itemId
        return true
    }

    @discardableResult
    func triggerAction(_ actionId: String) -> Bool {
        guard actionIds.contains(actionId), isActionInteractive(actionId) else { return false }
        host.tabActionSelected(actionId)
        return true
    }

    func applyNativePathChange(tabId: String, newPath: [RouteEntry]) {
        paths[tabId] = newPath
        host.nativeStackChanged(forTab: tabId, entries: newPath.map(\.entry))
        pruneChromes()
    }

    func applyNativeModalPathChange(_ newPath: [RouteEntry]) {
        guard modal != nil else { return }
        modal?.path = newPath
        host.nativeModalStackChanged(newPath.map(\.entry))
        pruneChromes()
    }

    func applyNativeModalDismissal() {
        guard modal != nil else { return }
        modal = nil
        pruneChromes()
        host.nativeModalDismissed()
    }

    func pathChanged(tabId: String, entries: [any SNNEntry]) {
        let newPath = entries.map { RouteEntry(entry: $0) }
        if paths[tabId] != newPath {
            paths[tabId] = newPath
            pruneChromes()
        }
    }

    func tabSelectionRequested(tabId: String) {
        if selection != tabId {
            suppressSelectionReport = true
            defer { suppressSelectionReport = false }
            selection = tabId
        }
    }

    func tabBadgeChanged(tabId: String, badge: String?) {
        tabBadges[tabId] = badge
    }

    func actionStateChanged(actionId: String, enabled: Bool, isLoading: Bool) {
        guard actionIds.contains(actionId) else { return }
        let updated = TabActionState(isEnabled: enabled, isLoading: isLoading)
        if actionStates[actionId] != updated {
            actionStates[actionId] = updated
        }
    }

    func modalChanged(root: (any SNNEntry)?, entries: [any SNNEntry]) {
        guard let root else {
            if modal != nil {
                modal = nil
                pruneChromes()
            }
            return
        }
        let newPath = entries.map { RouteEntry(entry: $0) }
        if var existing = modal {
            var mutated = false
            if existing.root.uid != root.uid {
                existing.root = root
                mutated = true
            }
            if existing.path != newPath {
                existing.path = newPath
                mutated = true
            }
            if mutated {
                modal = existing
            }
        } else {
            modal = ModalStackState(root: root, path: newPath)
        }
        pruneChromes()
    }

    func chromeChanged(entryUid: Int64, chrome: SNNChrome?) {
        chromes[entryUid] = chrome
    }

    private func pruneChromes() {
        let pushedUids = paths.values.flatMap { $0.map(\.id) }
        let modalUids = modal.map { [$0.root.uid] + $0.path.map(\.id) } ?? []
        let liveUids = Set(pushedUids + tabs.map(\.root.uid) + modalUids)
        chromes = chromes.filter { liveUids.contains($0.key) }
    }
}

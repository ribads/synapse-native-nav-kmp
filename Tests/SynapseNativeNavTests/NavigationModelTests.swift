import UIKit
import XCTest
@testable import SynapseNativeNav

@MainActor
private final class FakeEntry: NSObject, SNNEntry {
    let uid: Int64
    let isFullScreen: Bool
    let hidesTabBar: Bool
    private let cachedController = UIViewController()

    init(uid: Int64, isFullScreen: Bool = false, hidesTabBar: Bool = false) {
        self.uid = uid
        self.isFullScreen = isFullScreen
        self.hidesTabBar = hidesTabBar
    }

    func viewController() -> UIViewController { cachedController }
    func setContentInsets(top: Double, leading: Double, bottom: Double, trailing: Double) {}
    func performAction(_ actionId: String) {}
    func performLeadingAction() {}
    func performSegmentSelected(_ index: Int) {}
    func performSearchQueryChanged(_ query: String) {}
    func performSearchSubmitted() {}
    func performSearchActiveChanged(_ active: Bool) {}
}

@MainActor
private final class FakeHost: NSObject, SNNHost {
    var reported: [[Int64]] = []
    var selected: [String] = []
    var actions: [String] = []
    var modalPaths: [[Int64]] = []
    var modalDismissals = 0

    func nativeStackChanged(forTab tabId: String, entries: [any SNNEntry]) {
        reported.append(entries.map(\.uid))
    }

    func tabSelected(_ tabId: String) {
        selected.append(tabId)
    }

    func tabActionSelected(_ actionId: String) {
        actions.append(actionId)
    }

    func nativeModalStackChanged(_ entries: [any SNNEntry]) {
        modalPaths.append(entries.map(\.uid))
    }

    func nativeModalDismissed() {
        modalDismissals += 1
    }
}

@available(iOS 26.0, *)
@MainActor
final class NavigationModelTests: XCTestCase {

    private let host = FakeHost()
    private let chrome = SNNChrome(
        title: "Title",
        subtitle: nil,
        titleDisplay: .inline,
        leading: .back,
        actions: [],
        segments: nil,
        selectedSegmentIndex: 0,
        search: nil
    )

    private func tab(_ identifier: String, rootUid: Int64, isSearch: Bool = false) -> SNNTab {
        SNNTab(
            identifier: identifier,
            title: identifier,
            sfSymbol: "house",
            image: nil,
            isSearch: isSearch,
            root: FakeEntry(uid: rootUid)
        )
    }

    private func action(
        _ identifier: String,
        placement: SNNTabActionPlacement = .inline,
        role: SNNTabActionRole = .standard
    ) -> SNNTabAction {
        SNNTabAction(
            identifier: identifier,
            title: identifier,
            sfSymbol: "plus",
            image: nil,
            placement: placement,
            role: role
        )
    }

    private func model() -> NavigationModel {
        NavigationModel(host: host, items: [tab("home", rootUid: 1), action("compose"), tab("memos", rootUid: 2)])
    }

    func testTheFirstTabStartsSelectedWithEmptyPaths() {
        let model = model()

        XCTAssertEqual(model.selection, "home")
        XCTAssertEqual(model.path(for: "home"), [])
        XCTAssertEqual(model.path(for: "memos"), [])
    }

    func testAnActionAheadOfEveryTabDoesNotStartSelected() {
        let model = NavigationModel(host: host, items: [action("compose"), tab("home", rootUid: 1)])

        XCTAssertEqual(model.selection, "home")
    }

    func testChoosingATabSelectsIt() {
        let model = model()

        model.choose("memos")

        XCTAssertEqual(model.selection, "memos")
        XCTAssertEqual(host.selected, ["memos"])
    }

    func testChoosingAnActionReportsItAndKeepsTheSelectedTab() {
        let model = model()

        model.choose("compose")

        XCTAssertEqual(model.selection, "home")
        XCTAssertEqual(host.actions, ["compose"])
        XCTAssertEqual(host.selected, [])
    }

    func testDisabledOrLoadingActionIgnoresTriggers() {
        let model = model()

        model.actionStateChanged(actionId: "compose", enabled: false, isLoading: false)
        XCTAssertFalse(model.choose("compose"))
        XCTAssertEqual(host.actions, [])

        model.actionStateChanged(actionId: "compose", enabled: true, isLoading: true)
        XCTAssertFalse(model.choose("compose"))
        XCTAssertEqual(host.actions, [])

        model.actionStateChanged(actionId: "compose", enabled: true, isLoading: false)
        XCTAssertTrue(model.choose("compose"))
        XCTAssertEqual(host.actions, ["compose"])
    }

    func testDetachedActionUsesTrailingAuxiliarySlotWhenNoSearchTabExists() {
        let model = NavigationModel(
            host: host,
            items: [
                tab("home", rootUid: 1),
                action("sell", placement: .detached, role: .prominent),
                tab("profile", rootUid: 2),
            ]
        )

        XCTAssertEqual(model.auxiliaryDetachedActionId, "sell")
        XCTAssertEqual(model.tabBarItems.map(\.identifier), ["home", "profile", "sell"])
        XCTAssertTrue(model.floatingDetachedActions.isEmpty)
    }

    func testDetachedActionFloatsWhenSearchTabAlreadyOccupiesAuxiliarySlot() {
        let model = NavigationModel(
            host: host,
            items: [
                tab("home", rootUid: 1),
                tab("search", rootUid: 2, isSearch: true),
                action("sell", placement: .detached, role: .prominent),
            ]
        )

        XCTAssertNil(model.auxiliaryDetachedActionId)
        XCTAssertEqual(model.tabBarItems.map(\.identifier), ["home", "search"])
        XCTAssertEqual(model.floatingDetachedActions.map(\.identifier), ["sell"])
    }

    func testModalStackLifecycleAndChromePruning() {
        let model = model()
        model.modalChanged(root: FakeEntry(uid: 50), entries: [FakeEntry(uid: 51)])
        model.chromeChanged(entryUid: 50, chrome: chrome)
        model.chromeChanged(entryUid: 51, chrome: chrome)

        XCTAssertEqual(model.modal?.root.uid, 50)
        XCTAssertEqual(model.modal?.path.map(\.id), [51])
        XCTAssertNotNil(model.chromes[50])
        XCTAssertNotNil(model.chromes[51])

        model.applyNativeModalPathChange([])
        XCTAssertEqual(host.modalPaths, [[]])
        XCTAssertNotNil(model.chromes[50])
        XCTAssertNil(model.chromes[51])

        model.modalChanged(root: nil, entries: [])
        XCTAssertNil(model.modal)
        XCTAssertNil(model.chromes[50])
    }

    func testNativeModalDismissalReportsToHostAndClearsModal() {
        let model = model()
        model.modalChanged(root: FakeEntry(uid: 50), entries: [])

        model.applyNativeModalDismissal()

        XCTAssertNil(model.modal)
        XCTAssertEqual(host.modalDismissals, 1)
    }

    func testOnlyTabsHaveAStack() {
        let model = model()

        XCTAssertEqual(model.tabs.map(\.identifier), ["home", "memos"])
        XCTAssertEqual(model.items.map(\.identifier), ["home", "compose", "memos"])
    }

    func testChoosingATabIsReportedOnce() {
        let model = model()

        model.selection = "memos"
        model.selection = "memos"

        XCTAssertEqual(host.selected, ["memos"])
    }

    func testAPathFromTheHostIsAppliedWithoutEchoingBack() {
        let model = model()

        model.pathChanged(tabId: "home", entries: [FakeEntry(uid: 10)])

        XCTAssertEqual(model.path(for: "home").map(\.id), [10])
        XCTAssertEqual(host.reported, [])
    }

    func testANativePopReportsWhatRemains() {
        let model = model()
        model.pathChanged(tabId: "home", entries: [FakeEntry(uid: 10), FakeEntry(uid: 11)])

        model.applyNativePathChange(tabId: "home", newPath: [RouteEntry(entry: FakeEntry(uid: 10))])

        XCTAssertEqual(model.path(for: "home").map(\.id), [10])
        XCTAssertEqual(host.reported, [[10]])
    }

    func testChromeOutlivesAPushedEntryOnlyWhileItIsOnAPath() {
        let model = model()
        model.pathChanged(tabId: "home", entries: [FakeEntry(uid: 10)])
        model.chromeChanged(entryUid: 10, chrome: chrome)
        XCTAssertNotNil(model.chromes[10])

        model.pathChanged(tabId: "home", entries: [])

        XCTAssertNil(model.chromes[10])
    }

    func testARootsChromeSurvivesPathChanges() {
        let model = model()
        model.chromeChanged(entryUid: 1, chrome: chrome)

        model.pathChanged(tabId: "home", entries: [FakeEntry(uid: 10)])
        model.pathChanged(tabId: "home", entries: [])

        XCTAssertNotNil(model.chromes[1])
    }

    func testSelectionFollowsTheHostWithoutEchoingBack() {
        let model = model()

        model.tabSelectionRequested(tabId: "memos")

        XCTAssertEqual(model.selection, "memos")
        XCTAssertEqual(host.selected, [])
    }

    func testABadgeIsSetAndCleared() {
        let model = model()

        model.tabBadgeChanged(tabId: "memos", badge: "3")
        XCTAssertEqual(model.tabBadges["memos"], "3")

        model.tabBadgeChanged(tabId: "memos", badge: nil)
        XCTAssertNil(model.tabBadges["memos"])
    }

    func testUIKitTabBarDelegateRejectsSelectionOnInlineAndDetachedActionsAcrossRepeatedTaps() throws {
        let shell = SNNShell(items: [
            tab("home", rootUid: 1),
            action("inlineCompose", placement: .inline, role: .standard),
            tab("profile", rootUid: 2),
            action("detachedSell", placement: .detached, role: .prominent),
        ])
        let rootVC = shell.makeViewController(host: host)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = rootVC
        window.makeKeyAndVisible()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        let tbc = try XCTUnwrap(findTabBarController(in: rootVC))
        let delegate = try XCTUnwrap(tbc.delegate)
        let homeUITab = try XCTUnwrap(tbc.tabs.first { $0.title == "home" })
        let inlineUITab = try XCTUnwrap(tbc.tabs.first { $0.title == "inlineCompose" })
        let profileUITab = try XCTUnwrap(tbc.tabs.first { $0.title == "profile" })
        let detachedUITab = try XCTUnwrap(tbc.tabs.first { $0.title == "detachedSell" })

        XCTAssertEqual(tbc.selectedTab, homeUITab)
        XCTAssertFalse(delegate.tabBarController?(tbc, shouldSelectTab: inlineUITab) ?? true)
        XCTAssertFalse(delegate.tabBarController?(tbc, shouldSelectTab: inlineUITab) ?? true)
        XCTAssertFalse(delegate.tabBarController?(tbc, shouldSelectTab: detachedUITab) ?? true)
        XCTAssertEqual(tbc.selectedTab, homeUITab)
        XCTAssertEqual(host.actions, ["inlineCompose", "inlineCompose", "detachedSell"])
        XCTAssertTrue(delegate.tabBarController?(tbc, shouldSelectTab: profileUITab) ?? false)

        shell.setActionState(enabled: true, isLoading: true, forAction: "detachedSell")
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertFalse(detachedUITab.isEnabled)
        XCTAssertFalse(delegate.tabBarController?(tbc, shouldSelectTab: detachedUITab) ?? true)
        XCTAssertEqual(host.actions.count, 3)

        shell.setActionState(enabled: true, isLoading: false, forAction: "detachedSell")
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertTrue(detachedUITab.isEnabled)

        window.isHidden = true
        window.rootViewController = nil
    }

    func testDetachedActionRendersInSeparateAuxiliaryPlatterAndSurvivesTabSwitches() throws {
        let shell = SNNShell(items: [
            tab("home", rootUid: 1),
            tab("search", rootUid: 2),
            action("sell", placement: .detached, role: .prominent),
            tab("inbox", rootUid: 3),
            tab("profile", rootUid: 4),
        ])
        let rootVC = shell.makeViewController(host: host)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = rootVC
        window.makeKeyAndVisible()
        RunLoop.main.run(until: Date().addingTimeInterval(0.25))

        let tbc = try XCTUnwrap(findTabBarController(in: rootVC))
        let searchTab = try XCTUnwrap(tbc.tabs.last as? UISearchTab)
        XCTAssertTrue(searchTab.automaticallyActivatesSearch)

        let mainPlatter = try XCTUnwrap(tbc.tabBar.subviews.first { "\(type(of: $0))" == "_UITabBarItemPlatterView" })
        let auxiliaryView = try XCTUnwrap(
            tbc.tabBar.subviews.first {
                let name = "\(type(of: $0))"
                return name.contains("AuxiliaryView") && !name.contains("Dummy")
            }
        )
        XCTAssertFalse(auxiliaryView.subviews.first?.isHidden ?? true)
        XCTAssertLessThan(mainPlatter.frame.maxX, auxiliaryView.frame.minX)

        shell.selectTab("profile")
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(tbc.selectedTab?.title, "profile")
        XCTAssertTrue(searchTab.automaticallyActivatesSearch)
        XCTAssertFalse(auxiliaryView.subviews.first?.isHidden ?? true)
        XCTAssertLessThan(mainPlatter.frame.maxX, auxiliaryView.frame.minX)

        if let control = findControl(in: auxiliaryView) {
            control.sendActions(for: .primaryActionTriggered)
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            XCTAssertEqual(host.actions, ["sell"])
            XCTAssertEqual(tbc.selectedTab?.title, "profile")
        }

        // Regression for iPhone Duo crash ("View has already been loaned out"): KVO must never re-enter
        // UISearchTab.setAutomaticallyActivatesSearch synchronously during UIKit's borrowed-view update pass.
        searchTab.automaticallyActivatesSearch = false
        XCTAssertFalse(searchTab.automaticallyActivatesSearch)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertTrue(searchTab.automaticallyActivatesSearch)

        window.isHidden = true
        window.rootViewController = nil
    }

    func testProminentBadgePointSizesAndDisplayScale() {
        let detached = action("sell", placement: .detached, role: .prominent)
        let detachedImage = ProminentTabActionBadge.image(
            for: detached,
            slotStyle: .detachedBottomOrb,
            isLoading: false,
            isEnabled: true,
            colorScheme: .light
        )
        XCTAssertEqual(detachedImage.size, CGSize(width: 54, height: 54))
        XCTAssertGreaterThanOrEqual(detachedImage.scale, 3.0)

        let railImage = ProminentTabActionBadge.image(
            for: detached,
            slotStyle: .verticalSideRail,
            isLoading: false,
            isEnabled: true,
            colorScheme: .light
        )
        XCTAssertEqual(railImage.size, CGSize(width: 42, height: 42))
        XCTAssertGreaterThanOrEqual(railImage.scale, 3.0)

        let inline = action("compose", placement: .inline, role: .prominent)
        let inlineImage = ProminentTabActionBadge.image(
            for: inline,
            slotStyle: .inlineSlot,
            isLoading: false,
            isEnabled: true,
            colorScheme: .dark
        )
        XCTAssertEqual(inlineImage.size, CGSize(width: 24, height: 24))
        XCTAssertGreaterThanOrEqual(inlineImage.scale, 3.0)
    }

    private func findTabBarController(in controller: UIViewController) -> UITabBarController? {
        if let tbc = controller as? UITabBarController { return tbc }
        for child in controller.children {
            if let found = findTabBarController(in: child) { return found }
        }
        return nil
    }

    private func findControl(in view: UIView) -> UIControl? {
        if let control = view as? UIControl { return control }
        for subview in view.subviews {
            if let found = findControl(in: subview) { return found }
        }
        return nil
    }
}

import SwiftUI
import UIKit
import XCTest
@testable import SynapseNativeNav

@MainActor
private final class LifecycleTrackingViewController: UIViewController {
    var moveToParentCalls = 0
    var moveToNilParentCalls = 0

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        if parent == nil {
            moveToNilParentCalls += 1
        } else {
            moveToParentCalls += 1
        }
    }
}

@MainActor
private final class SearchTestEntry: NSObject, SNNEntry {
    let uid: Int64
    let isFullScreen = false
    let hidesTabBar = false
    let controller = LifecycleTrackingViewController()
    var lastInsets: (top: Double, leading: Double, bottom: Double, trailing: Double)?

    init(uid: Int64) {
        self.uid = uid
    }

    func viewController() -> UIViewController { controller }
    func setContentInsets(top: Double, leading: Double, bottom: Double, trailing: Double) {
        lastInsets = (top, leading, bottom, trailing)
    }
    func performAction(_ actionId: String) {}
    func performLeadingAction() {}
    func performSegmentSelected(_ index: Int) {}
    func performSearchQueryChanged(_ query: String) {}
    func performSearchSubmitted() {}
    func performSearchActiveChanged(_ active: Bool) {}
}

@MainActor
private final class SearchTestHost: NSObject, SNNStackHost {
    func nativeStackChanged(_ entries: [any SNNEntry]) {}
}

@available(iOS 26.0, *)
@MainActor
final class ChromeSearchTests: XCTestCase {

    func testStaleExternalEchoDoesNotClobberInFlightTyping() {
        var sync = ChromeSearchSync(query: "")

        XCTAssertTrue(sync.onUserQueryChange("b"))
        XCTAssertTrue(sync.onUserQueryChange("bo"))
        XCTAssertTrue(sync.onUserQueryChange("boo"))

        sync.onExternalQuery("b")
        XCTAssertEqual(sync.query, "boo")

        sync.onExternalQuery("boo")
        XCTAssertEqual(sync.query, "boo")
    }

    func testProgrammaticResetOverridesLocalQuery() {
        var sync = ChromeSearchSync(query: "")

        XCTAssertTrue(sync.onUserQueryChange("boots"))
        sync.onExternalQuery("boots")

        sync.onExternalQuery("")
        XCTAssertEqual(sync.query, "")
    }

    func testProgrammaticResetOverridesEvenWhileTypingIsInFlight() {
        var sync = ChromeSearchSync(query: "")

        XCTAssertTrue(sync.onUserQueryChange("b"))
        XCTAssertTrue(sync.onUserQueryChange("bo"))

        sync.onExternalQuery("")
        XCTAssertEqual(sync.query, "")
    }

    func testPresentedStateSuppressesStaleEchoAndAcceptsExternalChanges() {
        var sync = ChromeSearchSync(query: "", isPresented: false)

        XCTAssertTrue(sync.onUserPresentedChange(true))
        XCTAssertTrue(sync.onUserPresentedChange(false))

        sync.onExternalPresented(true)
        XCTAssertFalse(sync.isPresented)

        sync.onExternalPresented(false)
        XCTAssertFalse(sync.isPresented)

        sync.onExternalPresented(true)
        XCTAssertTrue(sync.isPresented)
    }

    func testAttachingSearchAfterInitialFrameDoesNotDetachHostedViewController() {
        let root = SearchTestEntry(uid: 1)
        let host = SearchTestHost()
        let shell = SNNStackShell(root: root)
        let rootVC = shell.makeViewController(host: host)

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = rootVC
        window.makeKeyAndVisible()
        pumpMainRunLoop()

        XCTAssertEqual(root.controller.moveToParentCalls, 1)
        XCTAssertEqual(root.controller.moveToNilParentCalls, 0)

        shell.setChrome(
            SNNChrome(
                title: "Discover",
                subtitle: nil,
                titleDisplay: .inline,
                leading: .back,
                actions: [],
                segments: nil,
                selectedSegmentIndex: 0,
                search: SNNChromeSearch(query: "", prompt: "Search items", active: nil)
            ),
            forEntryUid: 1
        )
        pumpMainRunLoop()

        XCTAssertEqual(root.controller.moveToParentCalls, 1)
        XCTAssertEqual(root.controller.moveToNilParentCalls, 0)
        XCTAssertNotNil(findSearchController(in: rootVC))

        shell.setChrome(
            SNNChrome(
                title: "Discover",
                subtitle: nil,
                titleDisplay: .inline,
                leading: .back,
                actions: [],
                segments: nil,
                selectedSegmentIndex: 0,
                search: nil
            ),
            forEntryUid: 1
        )
        pumpMainRunLoop()

        XCTAssertEqual(root.controller.moveToParentCalls, 1)
        XCTAssertEqual(root.controller.moveToNilParentCalls, 0)

        window.isHidden = true
        window.rootViewController = nil
    }

    func testHostedScreenConfiguresSoftTopScrollEdgeAndReportsHorizontalSafeAreas() {
        let root = SearchTestEntry(uid: 1)
        let proxyScroll = UIScrollView()
        let auxiliaryScroll = UIScrollView()
        root.controller.view.addSubview(auxiliaryScroll)
        root.controller.view.addSubview(proxyScroll)
        root.controller.setContentScrollView(proxyScroll, for: .top)

        let host = SearchTestHost()
        let shell = SNNStackShell(root: root)
        let rootVC = shell.makeViewController(host: host)
        rootVC.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 84)

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 466, height: 678))
        window.rootViewController = rootVC
        window.makeKeyAndVisible()
        pumpMainRunLoop()

        XCTAssertEqual(proxyScroll.topEdgeEffect.style, .soft)
        XCTAssertTrue(proxyScroll.leftEdgeEffect.isHidden)
        XCTAssertTrue(proxyScroll.rightEdgeEffect.isHidden)
        XCTAssertTrue(proxyScroll.bottomEdgeEffect.isHidden)
        XCTAssertTrue(auxiliaryScroll.topEdgeEffect.isHidden)
        XCTAssertEqual(root.lastInsets?.leading, 16)
        XCTAssertEqual(root.lastInsets?.trailing, 84)

        window.isHidden = true
        window.rootViewController = nil
    }

    private func pumpMainRunLoop() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
    }

    private func findSearchController(in controller: UIViewController) -> UISearchController? {
        if let search = controller.navigationItem.searchController {
            return search
        }
        for child in controller.children {
            if let found = findSearchController(in: child) {
                return found
            }
        }
        return nil
    }
}

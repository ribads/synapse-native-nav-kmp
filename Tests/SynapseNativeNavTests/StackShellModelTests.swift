import UIKit
import XCTest
@testable import SynapseNativeNav

@MainActor
private final class StackFakeEntry: NSObject, SNNEntry {
    let uid: Int64
    let isFullScreen = false
    let hidesTabBar = false

    init(uid: Int64) {
        self.uid = uid
    }

    func viewController() -> UIViewController { UIViewController() }
    func setContentInsets(top: Double, leading: Double, bottom: Double, trailing: Double) {}
    func performAction(_ actionId: String) {}
    func performLeadingAction() {}
    func performSegmentSelected(_ index: Int) {}
    func performSearchQueryChanged(_ query: String) {}
    func performSearchSubmitted() {}
    func performSearchActiveChanged(_ active: Bool) {}
}

@MainActor
private final class StackFakeHost: NSObject, SNNStackHost {
    var reported: [[Int64]] = []

    func nativeStackChanged(_ entries: [any SNNEntry]) {
        reported.append(entries.map(\.uid))
    }
}

@available(iOS 26.0, *)
@MainActor
final class StackShellModelTests: XCTestCase {

    private let host = StackFakeHost()
    private let chrome = SNNChrome(
        title: "Title",
        subtitle: nil,
        titleDisplay: .large,
        leading: .back,
        actions: [],
        segments: nil,
        selectedSegmentIndex: 0,
        search: nil
    )

    func testStartsAtRootWithEmptyPath() {
        let model = StackShellModel(host: host, root: StackFakeEntry(uid: 1))

        XCTAssertEqual(model.root.uid, 1)
        XCTAssertEqual(model.path, [])
    }

    func testHostStackUpdateReplacesPathWithoutEchoing() {
        let root = StackFakeEntry(uid: 1)
        let model = StackShellModel(host: host, root: root)

        model.stackChanged(root: root, entries: [StackFakeEntry(uid: 2), StackFakeEntry(uid: 3)])

        XCTAssertEqual(model.path.map(\.id), [2, 3])
        XCTAssertEqual(host.reported, [])
    }

    func testHostRootReplacementSwapsRootAndPrunesOldChrome() {
        let oldRoot = StackFakeEntry(uid: 1)
        let pushed = StackFakeEntry(uid: 2)
        let newRoot = StackFakeEntry(uid: 3)
        let model = StackShellModel(host: host, root: oldRoot)
        model.stackChanged(root: oldRoot, entries: [pushed])
        model.chromeChanged(entryUid: 1, chrome: chrome)
        model.chromeChanged(entryUid: 2, chrome: chrome)

        model.stackChanged(root: newRoot, entries: [])

        XCTAssertEqual(model.root.uid, 3)
        XCTAssertEqual(model.path, [])
        XCTAssertNil(model.chromes[1])
        XCTAssertNil(model.chromes[2])
    }

    func testNativePopReportsRemainingEntriesAndPrunesChrome() {
        let root = StackFakeEntry(uid: 1)
        let first = StackFakeEntry(uid: 2)
        let second = StackFakeEntry(uid: 3)
        let model = StackShellModel(host: host, root: root)
        model.stackChanged(root: root, entries: [first, second])
        model.chromeChanged(entryUid: 1, chrome: chrome)
        model.chromeChanged(entryUid: 2, chrome: chrome)
        model.chromeChanged(entryUid: 3, chrome: chrome)

        model.applyNativePathChange([RouteEntry(entry: first)])

        XCTAssertEqual(model.path.map(\.id), [2])
        XCTAssertEqual(host.reported, [[2]])
        XCTAssertNotNil(model.chromes[1])
        XCTAssertNotNil(model.chromes[2])
        XCTAssertNil(model.chromes[3])
    }
}

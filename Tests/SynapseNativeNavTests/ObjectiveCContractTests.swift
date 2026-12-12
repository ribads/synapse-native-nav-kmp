import ObjectiveC
import UIKit
import XCTest
@testable import SynapseNativeNav

/// The Kotlin side binds these names through a hand-mirrored header, so renaming one breaks it at link or run time.
final class ObjectiveCContractTests: XCTestCase {

    private func assertInstances(of type: AnyClass, respondTo selectors: [String]) {
        for selector in selectors {
            XCTAssertNotNil(class_getInstanceMethod(type, NSSelectorFromString(selector)), "\(type) lost \(selector)")
        }
    }

    private func assertRequired(_ selectors: [String], in proto: Protocol) {
        var count: UInt32 = 0
        let methods = protocol_copyMethodDescriptionList(proto, true, true, &count)
        defer { free(methods) }
        let names = Set(UnsafeBufferPointer(start: methods, count: Int(count)).compactMap(\.name).map(NSStringFromSelector))
        XCTAssertEqual(names, Set(selectors))
    }

    func testClassesKeepTheirObjectiveCNames() {
        XCTAssertEqual(NSStringFromClass(SNNShell.self), "SNNShell")
        XCTAssertEqual(NSStringFromClass(SNNStackShell.self), "SNNStackShell")
        XCTAssertEqual(NSStringFromClass(SNNTabItem.self), "SNNTabItem")
        XCTAssertEqual(NSStringFromClass(SNNTab.self), "SNNTab")
        XCTAssertEqual(NSStringFromClass(SNNTabAction.self), "SNNTabAction")
        XCTAssertEqual(NSStringFromClass(SNNChrome.self), "SNNChrome")
        XCTAssertEqual(NSStringFromClass(SNNChromeAction.self), "SNNChromeAction")
        XCTAssertEqual(NSStringFromClass(SNNChromeMenuItem.self), "SNNChromeMenuItem")
        XCTAssertEqual(NSStringFromClass(SNNChromeSearch.self), "SNNChromeSearch")
    }

    func testTabsAndActionsAreTabItems() {
        XCTAssertTrue(SNNTab.self.isSubclass(of: SNNTabItem.self))
        XCTAssertTrue(SNNTabAction.self.isSubclass(of: SNNTabItem.self))
    }

    func testTheShellKeepsItsSelectors() {
        XCTAssertNotNil(class_getClassMethod(SNNShell.self, NSSelectorFromString("isSupported")))
        assertInstances(of: SNNShell.self, respondTo: [
            "initWithItems:",
            "makeViewControllerWithHost:",
            "setPath:forTab:",
            "selectTab:",
            "setBadge:forTab:",
            "setActionEnabled:isLoading:forAction:",
            "setModalRoot:path:",
            "setChrome:forEntryUid:",
        ])
        XCTAssertNotNil(class_getClassMethod(SNNStackShell.self, NSSelectorFromString("isSupported")))
        assertInstances(of: SNNStackShell.self, respondTo: [
            "initWithRoot:",
            "makeViewControllerWithHost:",
            "setRoot:path:",
            "setChrome:forEntryUid:",
        ])
    }

    func testValueObjectsKeepTheirInitializers() {
        assertInstances(of: SNNTab.self, respondTo: ["initWithIdentifier:title:sfSymbol:image:isSearch:root:"])
        assertInstances(of: SNNTabAction.self, respondTo: [
            "initWithIdentifier:title:sfSymbol:image:",
            "initWithIdentifier:title:sfSymbol:image:placement:role:",
        ])
        assertInstances(of: SNNChromeSearch.self, respondTo: ["initWithQuery:prompt:active:"])
        assertInstances(of: SNNChrome.self, respondTo: [
            "initWithTitle:subtitle:titleDisplay:leading:actions:segments:selectedSegmentIndex:search:",
        ])
        assertInstances(of: SNNChromeAction.self, respondTo: ["initWithIdentifier:title:sfSymbol:image:role:enabled:badged:isLoading:menuItems:"])
        assertInstances(of: SNNChromeMenuItem.self, respondTo: ["initWithIdentifier:title:sfSymbol:image:role:enabled:"])
    }

    func testProtocolsKeepTheirRequirements() {
        assertRequired(
            [
                "uid",
                "isFullScreen",
                "hidesTabBar",
                "viewController",
                "setContentInsetsTop:leading:bottom:trailing:",
                "performAction:",
                "performLeadingAction",
                "performSegmentSelected:",
                "performSearchQueryChanged:",
                "performSearchSubmitted",
                "performSearchActiveChanged:",
            ],
            in: SNNEntry.self
        )
        assertRequired(
            [
                "nativeStackChangedForTab:entries:",
                "tabSelected:",
                "tabActionSelected:",
                "nativeModalStackChanged:",
                "nativeModalDismissed",
            ],
            in: SNNHost.self
        )
        assertRequired(["nativeStackChanged:"], in: SNNStackHost.self)
    }

    func testEnumsKeepTheirRawValues() {
        XCTAssertEqual(SNNChromeTitleDisplay.inline.rawValue, 0)
        XCTAssertEqual(SNNChromeTitleDisplay.large.rawValue, 1)
        XCTAssertEqual(SNNChromeLeading.back.rawValue, 0)
        XCTAssertEqual(SNNChromeLeading.close.rawValue, 1)
        XCTAssertEqual(SNNChromeLeading.hidden.rawValue, 2)
        XCTAssertEqual(SNNChromeLeading.guardedBack.rawValue, 3)
        XCTAssertEqual(SNNChromeRole.standard.rawValue, 0)
        XCTAssertEqual(SNNChromeRole.confirm.rawValue, 1)
        XCTAssertEqual(SNNChromeRole.destructive.rawValue, 2)
        XCTAssertEqual(SNNTabActionPlacement.inline.rawValue, 0)
        XCTAssertEqual(SNNTabActionPlacement.detached.rawValue, 1)
        XCTAssertEqual(SNNTabActionRole.standard.rawValue, 0)
        XCTAssertEqual(SNNTabActionRole.prominent.rawValue, 1)
    }
}

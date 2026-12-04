import UIKit

/// One hosted screen, implemented by the host's navigation layer.
@objc(SNNEntry)
@MainActor
public protocol SNNEntry: NSObjectProtocol {
    var uid: Int64 { get }

    /// True for a screen that fills the display: the shell shows no bars over it and offers no system back.
    var isFullScreen: Bool { get }

    /// True for a screen the tab bar steps aside for, while the navigation bar and system back stay.
    var hidesTabBar: Bool { get }

    /// The same instance on every call, so SwiftUI re-evaluation never rebuilds the screen.
    func viewController() -> UIViewController

    /// How far the native bars overlap the screen, in points.
    @objc(setContentInsetsTop:bottom:)
    func setContentInsets(top: Double, bottom: Double)

    @objc(performAction:)
    func performAction(_ actionId: String)

    func performLeadingAction()

    @objc(performSegmentSelected:)
    func performSegmentSelected(_ index: Int)

    @objc(performSearchQueryChanged:)
    func performSearchQueryChanged(_ query: String)

    func performSearchSubmitted()

    @objc(performSearchActiveChanged:)
    func performSearchActiveChanged(_ active: Bool)
}

/// Told about what the user does natively: pops, by the back chevron and swipe-back, choosing a tab, and choosing a
/// tab bar action.
@objc(SNNHost)
@MainActor
public protocol SNNHost: NSObjectProtocol {
    @objc(nativeStackChangedForTab:entries:)
    func nativeStackChanged(forTab tabId: String, entries: [any SNNEntry])

    @objc(tabSelected:)
    func tabSelected(_ tabId: String)

    @objc(tabActionSelected:)
    func tabActionSelected(_ actionId: String)
}

/// Told about user-initiated pops in a single-stack native shell.
@objc(SNNStackHost)
@MainActor
public protocol SNNStackHost: NSObjectProtocol {
    @objc(nativeStackChanged:)
    func nativeStackChanged(_ entries: [any SNNEntry])
}

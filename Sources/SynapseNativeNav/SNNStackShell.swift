import SwiftUI
import UIKit

@MainActor
protocol StackShellSink: AnyObject {
    func stackChanged(root: any SNNEntry, entries: [any SNNEntry])
    func chromeChanged(entryUid: Int64, chrome: SNNChrome?)
}

/// The iOS 26 Liquid Glass single-stack shell: a native `NavigationStack` with no tab bar, for flows such as
/// onboarding or role-specific single-stack experiences.
@objc(SNNStackShell)
@MainActor
public final class SNNStackShell: NSObject {
    private let initialRoot: any SNNEntry
    private weak var sink: (any StackShellSink)?

    @objc public nonisolated static func isSupported() -> Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    @objc(initWithRoot:)
    public init(root: any SNNEntry) {
        self.initialRoot = root
    }

    @objc(makeViewControllerWithHost:)
    public func makeViewController(host: any SNNStackHost) -> UIViewController {
        guard #available(iOS 26.0, *) else {
            preconditionFailure("SNNStackShell needs iOS 26: check isSupported() first")
        }
        let model = StackShellModel(host: host, root: initialRoot)
        sink = model
        return UIHostingController(rootView: StackShellView(model: model))
    }

    @objc(setRoot:path:)
    public func setRoot(_ root: any SNNEntry, path entries: [any SNNEntry]) {
        sink?.stackChanged(root: root, entries: entries)
    }

    @objc(setChrome:forEntryUid:)
    public func setChrome(_ chrome: SNNChrome?, forEntryUid uid: Int64) {
        sink?.chromeChanged(entryUid: uid, chrome: chrome)
    }
}

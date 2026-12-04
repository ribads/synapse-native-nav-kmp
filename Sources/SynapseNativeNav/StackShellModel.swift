import SwiftUI

/// Observable mirror of a single-stack native shell (no tab bar). Supports replacing the root entry when a
/// clear-stack transition moves to a new base destination.
@available(iOS 26.0, *)
@MainActor
@Observable
final class StackShellModel: StackShellSink {
    var root: any SNNEntry
    var path: [RouteEntry] = []
    var chromes: [Int64: SNNChrome] = [:]

    private let host: any SNNStackHost

    init(host: any SNNStackHost, root: any SNNEntry) {
        self.host = host
        self.root = root
    }

    func applyNativePathChange(_ newPath: [RouteEntry]) {
        path = newPath
        host.nativeStackChanged(newPath.map(\.entry))
        pruneChromes()
    }

    func stackChanged(root newRoot: any SNNEntry, entries: [any SNNEntry]) {
        if root.uid != newRoot.uid {
            root = newRoot
        }
        let newPath = entries.map { RouteEntry(entry: $0) }
        if path != newPath {
            path = newPath
        }
        pruneChromes()
    }

    func chromeChanged(entryUid: Int64, chrome: SNNChrome?) {
        chromes[entryUid] = chrome
    }

    private func pruneChromes() {
        let liveUids = Set(path.map(\.id) + [root.uid])
        chromes = chromes.filter { liveUids.contains($0.key) }
    }
}

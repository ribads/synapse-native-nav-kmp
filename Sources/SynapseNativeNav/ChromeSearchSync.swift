struct ChromeSearchSync {
    private static let maxPending = 32

    private(set) var query: String
    private(set) var isPresented: Bool
    private var pendingQueries: [String] = []
    private var pendingPresentations: [Bool] = []

    init(query: String = "", isPresented: Bool = false) {
        self.query = query
        self.isPresented = isPresented
    }

    mutating func onUserQueryChange(_ newValue: String) -> Bool {
        guard query != newValue else { return false }
        query = newValue
        appendPending(&pendingQueries, newValue)
        return true
    }

    mutating func onExternalQuery(_ external: String) {
        if let match = pendingQueries.firstIndex(of: external) {
            pendingQueries.removeFirst(match + 1)
            return
        }
        if external != query {
            query = external
            pendingQueries.removeAll()
        }
    }

    mutating func onUserPresentedChange(_ newValue: Bool) -> Bool {
        guard isPresented != newValue else { return false }
        isPresented = newValue
        appendPending(&pendingPresentations, newValue)
        return true
    }

    mutating func onExternalPresented(_ external: Bool) {
        if let match = pendingPresentations.firstIndex(of: external) {
            pendingPresentations.removeFirst(match + 1)
            return
        }
        if external != isPresented {
            isPresented = external
            pendingPresentations.removeAll()
        }
    }

    private func appendPending<T>(_ queue: inout [T], _ value: T) {
        queue.append(value)
        if queue.count > Self.maxPending {
            queue.removeFirst(queue.count - Self.maxPending)
        }
    }
}

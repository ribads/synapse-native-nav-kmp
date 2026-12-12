import SwiftUI

/// Hosts one Compose screen inside a `NavigationStack`, applying its native Liquid Glass chrome,
/// optional search bar, and safe-area overlap reporting.
@available(iOS 26.0, *)
struct HostedScreenView: View {
    let entry: any SNNEntry
    let chrome: SNNChrome?
    let fallbackTitle: String
    let isRoot: Bool
    let isTabbed: Bool
    var isModal: Bool = false

    var body: some View {
        let hasSegments = (chrome?.segments?.count ?? 0) >= 2
        let title: String = chrome?.title ?? (isRoot ? fallbackTitle : "")
        let subtitle: String = hasSegments ? "" : (chrome?.subtitle ?? "")
        let barVisibility: Visibility = entry.isFullScreen || (isRoot && chrome == nil) ? .hidden : .automatic
        let effectiveChrome = resolvedChrome

        // Keep `searchable` on a sibling anchor so chrome arriving after first frame never rebuilds ComposeScreenView.
        ZStack {
            insetReportingScreen
            if let search = effectiveChrome?.search {
                ChromeSearchAnchor(search: search, entry: entry)
                    .id(entry.uid)
            }
        }
        .navigationTitle(title)
        .navigationSubtitle(subtitle)
        .toolbarTitleDisplayMode(titleDisplayMode)
        .toolbar(barVisibility, for: .navigationBar)
        .modifier(TabBarVisibilityModifier(isTabbed: isTabbed, hidden: entry.isFullScreen || entry.hidesTabBar))
        .navigationBarBackButtonHidden(entry.isFullScreen || hidesSystemBack(for: effectiveChrome))
        .toolbar {
            ChromeToolbar(chrome: effectiveChrome, entry: entry)
        }
    }

    // A modal root has no ancestor on its NavigationStack, so a screen-handled Back affordance renders as Close.
    private var resolvedChrome: SNNChrome? {
        guard let chrome, isModal, isRoot, chrome.leading == .back else { return chrome }
        return SNNChrome(
            title: chrome.title,
            subtitle: chrome.subtitle,
            titleDisplay: chrome.titleDisplay,
            leading: .close,
            actions: chrome.actions,
            segments: chrome.segments,
            selectedSegmentIndex: chrome.selectedSegmentIndex,
            search: chrome.search
        )
    }

    // A screen that declares chrome gets the display it declared: `.automatic` would make a root's title large.
    private var titleDisplayMode: ToolbarTitleDisplayMode {
        guard let chrome else { return isRoot ? .automatic : .inline }
        if (chrome.segments?.count ?? 0) >= 2 { return .inline }
        return chrome.titleDisplay == .large ? .large : .inline
    }

    private func hidesSystemBack(for chrome: SNNChrome?) -> Bool {
        guard let chrome else { return false }
        return chrome.leading != .back
    }

    // The proxy reports how far the native bars overlap the screen, and leaves the keyboard to Compose.
    private var insetReportingScreen: some View {
        GeometryReader { proxy in
            ComposeScreenView(viewController: entry.viewController())
                .ignoresSafeArea()
                .onAppear { report(proxy.safeAreaInsets) }
                .onChange(of: proxy.safeAreaInsets) { _, insets in
                    report(insets)
                }
        }
        .ignoresSafeArea(.keyboard)
        // SwiftUI reuses a destination at the same depth, which would keep showing the screen this one replaced.
        .id(entry.uid)
    }

    private func report(_ insets: EdgeInsets) {
        entry.setContentInsets(
            top: insets.top,
            leading: insets.leading,
            bottom: insets.bottom,
            trailing: insets.trailing
        )
    }
}

@available(iOS 26.0, *)
private struct TabBarVisibilityModifier: ViewModifier {
    let isTabbed: Bool
    let hidden: Bool

    func body(content: Content) -> some View {
        if isTabbed {
            content.toolbar(hidden ? .hidden : .automatic, for: .tabBar)
        } else {
            content
        }
    }
}

@available(iOS 26.0, *)
private struct ChromeSearchAnchor: View {
    let search: SNNChromeSearch
    let entry: any SNNEntry

    @State private var sync: ChromeSearchSync

    init(search: SNNChromeSearch, entry: any SNNEntry) {
        self.search = search
        self.entry = entry
        _sync = State(initialValue: ChromeSearchSync(
            query: search.query,
            isPresented: search.active?.boolValue ?? false
        ))
    }

    var body: some View {
        Group {
            if let active = search.active {
                anchor
                    .searchable(text: queryBinding, isPresented: presentedBinding, prompt: Text(search.prompt))
                    .onSubmit(of: .search) { entry.performSearchSubmitted() }
                    .onChange(of: active.boolValue) { _, newValue in
                        sync.onExternalPresented(newValue)
                    }
            } else {
                anchor
                    .searchable(text: queryBinding, prompt: Text(search.prompt))
                    .onSubmit(of: .search) { entry.performSearchSubmitted() }
            }
        }
        .onChange(of: search.query) { _, newValue in
            sync.onExternalQuery(newValue)
        }
    }

    private var anchor: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var queryBinding: Binding<String> {
        Binding(
            get: { sync.query },
            set: { newValue in
                if sync.onUserQueryChange(newValue) {
                    entry.performSearchQueryChanged(newValue)
                }
            }
        )
    }

    private var presentedBinding: Binding<Bool> {
        Binding(
            get: { sync.isPresented },
            set: { newValue in
                if sync.onUserPresentedChange(newValue) {
                    entry.performSearchActiveChanged(newValue)
                }
            }
        )
    }
}

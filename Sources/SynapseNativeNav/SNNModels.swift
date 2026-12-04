import UIKit

@objc(SNNChromeTitleDisplay)
public enum SNNChromeTitleDisplay: Int, Sendable {
    case inline
    case large
}

/// What the shell renders at the bar's leading edge.
@objc(SNNChromeLeading)
public enum SNNChromeLeading: Int, Sendable {
    /// The system back affordance, shown and handled by the navigation stack.
    case back
    /// A close button in place of the back affordance.
    case close
    /// Nothing: the back affordance is hidden as well.
    case hidden
    /// A back button that suppresses system pop and swipe-back so the host can intercept it.
    case guardedBack
}

@objc(SNNChromeRole)
public enum SNNChromeRole: Int, Sendable {
    case standard
    case confirm
    case destructive
}

/// One item of the tab bar: a tab with a stack of its own, or an action.
@objc(SNNTabItem)
public class SNNTabItem: NSObject {
    let identifier: String
    let title: String
    let sfSymbol: String?
    let image: UIImage?

    init(identifier: String, title: String, sfSymbol: String?, image: UIImage?) {
        self.identifier = identifier
        self.title = title
        self.sfSymbol = sfSymbol
        self.image = image
    }
}

/// One top-level tab, with the screen at its base.
@objc(SNNTab)
public final class SNNTab: SNNTabItem {
    let isSearch: Bool
    let root: any SNNEntry

    @objc(initWithIdentifier:title:sfSymbol:image:isSearch:root:)
    public init(
        identifier: String,
        title: String,
        sfSymbol: String?,
        image: UIImage?,
        isSearch: Bool,
        root: any SNNEntry
    ) {
        self.isSearch = isSearch
        self.root = root
        super.init(identifier: identifier, title: title, sfSymbol: sfSymbol, image: image)
    }
}

/// A tab bar item with no tab of its own: choosing it is reported to the host, and the selected tab stays selected.
@objc(SNNTabAction)
public final class SNNTabAction: SNNTabItem {

    @objc(initWithIdentifier:title:sfSymbol:image:)
    override public init(identifier: String, title: String, sfSymbol: String?, image: UIImage?) {
        super.init(identifier: identifier, title: title, sfSymbol: sfSymbol, image: image)
    }
}

/// Native search bar configuration attached to a screen's navigation container.
@objc(SNNChromeSearch)
public final class SNNChromeSearch: NSObject {
    let query: String
    let prompt: String
    let active: NSNumber?

    @objc(initWithQuery:prompt:active:)
    public init(query: String, prompt: String, active: NSNumber?) {
        self.query = query
        self.prompt = prompt
        self.active = active
    }
}

/// A screen's navigation bar at one instant.
@objc(SNNChrome)
public final class SNNChrome: NSObject {
    let title: String?
    let subtitle: String?
    let titleDisplay: SNNChromeTitleDisplay
    let leading: SNNChromeLeading
    let actions: [SNNChromeAction]
    let segments: [String]?
    let selectedSegmentIndex: Int
    let search: SNNChromeSearch?

    @objc(initWithTitle:subtitle:titleDisplay:leading:actions:segments:selectedSegmentIndex:search:)
    public init(
        title: String?,
        subtitle: String?,
        titleDisplay: SNNChromeTitleDisplay,
        leading: SNNChromeLeading,
        actions: [SNNChromeAction],
        segments: [String]?,
        selectedSegmentIndex: Int,
        search: SNNChromeSearch?
    ) {
        self.title = title
        self.subtitle = subtitle
        self.titleDisplay = titleDisplay
        self.leading = leading
        self.actions = actions
        self.segments = segments
        self.selectedSegmentIndex = selectedSegmentIndex
        self.search = search
    }
}

/// One toolbar action: a spinner when loading, a `Menu` when it has menu items, otherwise a `Button`.
@objc(SNNChromeAction)
public final class SNNChromeAction: NSObject {
    let identifier: String
    let title: String
    let sfSymbol: String?
    let image: UIImage?
    let role: SNNChromeRole
    let enabled: Bool
    let badged: Bool
    let isLoading: Bool
    let menuItems: [SNNChromeMenuItem]?

    @objc(initWithIdentifier:title:sfSymbol:image:role:enabled:badged:isLoading:menuItems:)
    public init(
        identifier: String,
        title: String,
        sfSymbol: String?,
        image: UIImage?,
        role: SNNChromeRole,
        enabled: Bool,
        badged: Bool,
        isLoading: Bool,
        menuItems: [SNNChromeMenuItem]?
    ) {
        self.identifier = identifier
        self.title = title
        self.sfSymbol = sfSymbol
        self.image = image
        self.role = role
        self.enabled = enabled
        self.badged = badged
        self.isLoading = isLoading
        self.menuItems = menuItems
    }
}

@objc(SNNChromeMenuItem)
public final class SNNChromeMenuItem: NSObject {
    let identifier: String
    let title: String
    let sfSymbol: String?
    let image: UIImage?
    let role: SNNChromeRole
    let enabled: Bool

    @objc(initWithIdentifier:title:sfSymbol:image:role:enabled:)
    public init(
        identifier: String,
        title: String,
        sfSymbol: String?,
        image: UIImage?,
        role: SNNChromeRole,
        enabled: Bool
    ) {
        self.identifier = identifier
        self.title = title
        self.sfSymbol = sfSymbol
        self.image = image
        self.role = role
        self.enabled = enabled
    }
}

import SwiftUI
import UIKit

@available(iOS 26.0, *)
struct NativeShellView: View {
    let model: NavigationModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: Binding(get: { model.selection }, set: { model.choose($0) })) {
                ForEach(model.platterTabItems, id: \.identifier) { item in
                    Tab(value: item.identifier) {
                        tabContent(item)
                    } label: {
                        tabLabel(item)
                    }
                    .badge(tabBadge(for: item))
                }
                if let auxiliary = model.auxiliaryTabItem {
                    Tab(value: auxiliary.identifier, role: .search) {
                        tabContent(auxiliary)
                    } label: {
                        tabLabel(auxiliary)
                    }
                    .badge(tabBadge(for: auxiliary))
                }
            }
            .tabBarMinimizeBehavior(.automatic)
            // An action in the search slot is only laid out as a detached orb while search activates on selection.
            .tabViewSearchActivation(model.auxiliaryTabItem is SNNTabAction ? .searchTabSelection : .automatic)
            .background(
                TabBarControllerBridge(
                    model: model,
                    selection: model.selection,
                    actionStates: model.actionStates
                )
            )

            if !model.floatingDetachedActions.isEmpty && !model.isSelectedTabHidingTabBar {
                FloatingDetachedActionsCluster(model: model)
                    .padding(.trailing, 20)
                    .padding(.bottom, 76)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.22), value: model.isSelectedTabHidingTabBar)
        .fullScreenCover(
            isPresented: Binding(
                get: { model.modal != nil },
                set: { isPresented in
                    if !isPresented { model.applyNativeModalDismissal() }
                }
            )
        ) {
            ModalStackView(model: model)
        }
    }

    private func tabBadge(for item: SNNTabItem) -> Text? {
        guard item is SNNTab else { return nil }
        return model.tabBadges[item.identifier].map(Text.init)
    }

    @ViewBuilder
    private func tabContent(_ item: SNNTabItem) -> some View {
        if let tab = item as? SNNTab {
            TabStackView(model: model, tab: tab)
        }
    }

    @ViewBuilder
    private func tabLabel(_ item: SNNTabItem) -> some View {
        Label {
            Text(item.title)
        } icon: {
            tabIcon(item)
        }
    }

    @ViewBuilder
    private func tabIcon(_ item: SNNTabItem) -> some View {
        if let action = item as? SNNTabAction {
            let state = model.actionState(for: action.identifier)
            if action.role == .prominent {
                let badgeContext: ProminentTabActionBadge.SlotStyle =
                    if item.identifier == model.auxiliaryDetachedActionId {
                        switch model.auxiliaryOrbStyle {
                        case .horizontalBottomOrb: .detachedBottomOrb
                        case .verticalSideRail: .verticalSideRail
                        case .compactInlineOrFloatingTopBar: .inlineSlot
                        }
                    } else {
                        .inlineSlot
                    }
                Image(
                    uiImage: ProminentTabActionBadge.image(
                        for: action,
                        slotStyle: badgeContext,
                        isLoading: state.isLoading,
                        isEnabled: state.isEnabled,
                        colorScheme: colorScheme,
                        displayScale: displayScale
                    )
                )
                .renderingMode(.original)
            } else if state.isLoading {
                Image(systemName: "ellipsis")
            } else {
                baseIcon(item)
            }
        } else {
            baseIcon(item)
        }
    }

    @ViewBuilder
    private func baseIcon(_ item: SNNTabItem) -> some View {
        if let sfSymbol = item.sfSymbol {
            Image(systemName: sfSymbol)
        } else if let image = item.image {
            Image(uiImage: image).renderingMode(.template)
        }
    }
}

@available(iOS 26.0, *)
private struct FloatingDetachedActionsCluster: View {
    let model: NavigationModel

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                ForEach(model.floatingDetachedActions, id: \.identifier) { action in
                    FloatingDetachedActionOrb(model: model, action: action)
                }
            }
        }
    }
}

@available(iOS 26.0, *)
private struct FloatingDetachedActionOrb: View {
    let model: NavigationModel
    let action: SNNTabAction
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let state = model.actionState(for: action.identifier)
        Group {
            if action.role == .prominent {
                orbButton(state: state)
                    .buttonStyle(.glassProminent)
                    .tint(colorScheme == .dark ? .white : .black)
                    .foregroundStyle(colorScheme == .dark ? .black : .white)
            } else {
                orbButton(state: state)
                    .buttonStyle(.glass)
            }
        }
        .buttonBorderShape(.circle)
        .disabled(!state.isInteractive)
        .accessibilityLabel(Text(action.title))
    }

    private func orbButton(state: TabActionState) -> some View {
        Button {
            if model.triggerAction(action.identifier) {
                let style: UIImpactFeedbackGenerator.FeedbackStyle = action.role == .prominent ? .medium : .light
                UIImpactFeedbackGenerator(style: style).impactOccurred()
            }
        } label: {
            Group {
                if state.isLoading {
                    ProgressView()
                } else if let sfSymbol = action.sfSymbol {
                    Image(systemName: sfSymbol)
                        .font(.system(size: 19, weight: .semibold))
                } else if let image = action.image {
                    Image(uiImage: image)
                        .renderingMode(.template)
                }
            }
            .frame(width: 32, height: 32)
        }
    }
}

/// Renders a dynamic light/dark circular emblem for prominent tab bar actions.
/// Detached auxiliary orbs fill the 54pt inner lens of UIKit's 62pt circular Liquid Glass platter (leaving its 4pt
/// specular glass rim intact, matching `_UILiquidLensView`), whereas inline capsule actions use a 24pt emblem that sits
/// cleanly above the tab title label.
@available(iOS 26.0, *)
enum ProminentTabActionBadge {
    enum SlotStyle: Equatable, Sendable {
        case detachedBottomOrb
        case verticalSideRail
        case inlineSlot

        var diameter: CGFloat {
            switch self {
            case .detachedBottomOrb: 54
            case .verticalSideRail: 42
            case .inlineSlot: 24
            }
        }

        var symbolPointSize: CGFloat {
            switch self {
            case .detachedBottomOrb: 20
            case .verticalSideRail: 17
            case .inlineSlot: 12
            }
        }

        var glyphMaxDimension: CGFloat {
            switch self {
            case .detachedBottomOrb: 22
            case .verticalSideRail: 19
            case .inlineSlot: 14
            }
        }
    }

    static func image(
        for action: SNNTabAction,
        slotStyle: SlotStyle,
        isLoading: Bool,
        isEnabled: Bool,
        colorScheme: ColorScheme,
        displayScale: CGFloat = 3.0
    ) -> UIImage {
        let scale = max(displayScale, 3.0)
        let diameter = slotStyle.diameter
        let symbolPointSize = slotStyle.symbolPointSize
        let glyphMaxDimension = slotStyle.glyphMaxDimension

        let alpha: CGFloat = (!isEnabled || isLoading) ? 0.65 : 1.0
        let fill: UIColor
        let foreground: UIColor
        if colorScheme == .dark {
            fill = UIColor(white: 0.96, alpha: alpha)
            foreground = UIColor(white: 0.08, alpha: 1.0)
        } else {
            fill = UIColor(white: 0.08, alpha: alpha)
            foreground = .white
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let size = CGSize(width: diameter, height: diameter)
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let rect = CGRect(origin: .zero, size: size)
            fill.setFill()
            UIBezierPath(ovalIn: rect).fill()

            let rawGlyph: UIImage?
            if isLoading {
                let config = UIImage.SymbolConfiguration(pointSize: symbolPointSize * 0.85, weight: .bold)
                rawGlyph = UIImage(systemName: "ellipsis", withConfiguration: config)
            } else if let sfSymbol = action.sfSymbol {
                let config = UIImage.SymbolConfiguration(pointSize: symbolPointSize, weight: .semibold)
                rawGlyph = UIImage(systemName: sfSymbol, withConfiguration: config)
            } else {
                rawGlyph = action.image
            }
            guard let glyph = rawGlyph?.withTintColor(foreground, renderingMode: .alwaysOriginal) else { return }
            let targetSize: CGSize
            if action.sfSymbol != nil || isLoading {
                targetSize = glyph.size
            } else {
                targetSize = aspectFit(glyph.size, within: CGSize(width: glyphMaxDimension, height: glyphMaxDimension))
            }
            let glyphRect = CGRect(
                x: (diameter - targetSize.width) / 2,
                y: (diameter - targetSize.height) / 2,
                width: targetSize.width,
                height: targetSize.height
            )
            glyph.draw(in: glyphRect)
        }
        .withRenderingMode(.alwaysOriginal)
    }

    private static func aspectFit(_ source: CGSize, within maxSize: CGSize) -> CGSize {
        guard source.width > 0, source.height > 0 else { return maxSize }
        let scale = min(maxSize.width / source.width, maxSize.height / source.height)
        return CGSize(width: source.width * scale, height: source.height * scale)
    }
}

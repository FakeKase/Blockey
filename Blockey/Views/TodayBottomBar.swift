import SwiftUI

/// Today's bottom bar: To do, Add, Plan. Plain icons either side of one strong circle, floating
/// over the timeline with no fill of its own, only a fade so the icons stay legible over blocks.
///
/// What it shows and allows is decided in `TodayBottomBarRules`; this file only draws.
///
/// Large text (E4): the icons and hit areas stay 56 and 64 pt at every size. The three labels
/// follow the chrome type scale up to accessibility1 (the bar is capped there) and are HIDDEN
/// above it (`TodayBottomBarRules.showsLabels`), while every icon keeps its VoiceOver label.
/// Three fixed targets and 40 pt of side padding are 56 + 64 + 56 + 80 = 256 pt, so the bar
/// fits 393 pt at accessibility5 with nothing to truncate.
///
/// No animation and no haptic of its own (Reduce Motion needs nothing): Add and Plan do what
/// the old buttons did.
struct TodayBottomBar: View {
    var openTaskCount: Int
    var enabled: TodayBottomBarRules.Enabled
    var planHint: String
    var addHint: String
    var onTodo: () -> Void
    var onAdd: () -> Void
    var onPlan: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private static let sideTarget: CGFloat = 56
    private static let addDiameter: CGFloat = 64
    private static let badgeDiameter: CGFloat = 22
    private static let sidePadding: CGFloat = 40

    var body: some View {
        let showsLabels = TodayBottomBarRules.showsLabels(typeSize)
        HStack(alignment: .top, spacing: 0) {
            item(label: "To do", showsLabel: showsLabels) { todoButton }
            Spacer(minLength: Spacing.xs)
            item(label: "Add", showsLabel: showsLabels) { addButton }
            Spacer(minLength: Spacing.xs)
            item(label: "Plan", showsLabel: showsLabels) { planButton }
        }
        .padding(.horizontal, Self.sidePadding)
        // The fade lets touches through, so without this a tap on the gap between two icons, or
        // under them, would reach a slot or a chip that the opaque part of the fade hides. The old
        // bar was a material and swallowed those taps. Below the clear top strip only.
        .background { Color.clear.contentShape(Rectangle()).onTapGesture {}.ignoresSafeArea(edges: .bottom) }
        // Room above the icons for the fade to be clear at the top and solid under them.
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) { fade }
        // Chrome follows the canvas cap; see the type note above.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Clear at the top, the canvas colour from 45 percent down. Never intercepts a touch, so
    /// the timeline under the clear part still takes taps and drags. It runs under the home
    /// indicator too.
    private var fade: some View {
        LinearGradient(stops: [.init(color: ColorRole.canvas.color.opacity(0), location: 0),
                               .init(color: ColorRole.canvas.color, location: 0.45),
                               .init(color: ColorRole.canvas.color, location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
    }

    private func item<Control: View>(label: String, showsLabel: Bool,
                                     @ViewBuilder control: () -> Control) -> some View {
        VStack(spacing: Spacing.xxs) {
            // Both side targets sit in the Add circle's height so the three labels share a line.
            control().frame(height: Self.addDiameter)
            if showsLabel {
                Text(label)
                    .typeRole(.micro)
                    .foregroundStyle(ColorRole.inkSecondary.color)
                    .lineLimit(1)
                    .accessibilityHidden(true)
            }
        }
    }

    private var todoButton: some View {
        Button(action: onTodo) {
            Image(systemName: InboxBadge.symbol(count: openTaskCount))
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(ColorRole.inkPrimary.color)
                .frame(width: Self.sideTarget, height: Self.sideTarget)
                .overlay(alignment: .topTrailing) { badge }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled.todo)
        .accessibilityLabel(InboxBadge.accessibilityLabel(count: openTaskCount))
        .accessibilityHint(InboxBadge.hint)
    }

    @ViewBuilder
    private var badge: some View {
        if let text = TodayBottomBarRules.badgeText(openTaskCount: openTaskCount) {
            Text(text)
                .typeRole(.micro)
                .foregroundStyle(ColorRole.onAccent.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 2)
                .frame(minWidth: Self.badgeDiameter, minHeight: Self.badgeDiameter)
                .background(ColorRole.inkPrimary.color, in: Capsule())
                // The button's label already says the count.
                .accessibilityHidden(true)
        }
    }

    private var addButton: some View {
        Button(action: onAdd) {
            Image(systemName: "plus")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(ColorRole.onAccent.color)
                .frame(width: Self.addDiameter, height: Self.addDiameter)
                .background(ColorRole.inkPrimary.color, in: Circle())
                // About y 6, blur 16, 22 percent ink. Ink, not black, so dark mode lifts instead
                // of sinking. SwiftUI's radius is half the design's blur value.
                .shadow(color: ColorRole.inkPrimary.color.opacity(0.22), radius: 8, x: 0, y: 6)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled.add)
        .opacity(enabled.add ? 1 : 0.35)
        .accessibilityLabel(TodayBottomBarRules.addLabel)
        .accessibilityHint(addHint)
    }

    private var planButton: some View {
        Button(action: onPlan) {
            Image(systemName: "square.3.layers.3d")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(ColorRole.inkPrimary.color)
                .frame(width: Self.sideTarget, height: Self.sideTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled.plan)
        .opacity(enabled.plan ? 1 : 0.35)
        .accessibilityLabel(TodayBottomBarRules.planLabel)
        .accessibilityHint(planHint)
    }
}

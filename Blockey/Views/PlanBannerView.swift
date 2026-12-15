import SwiftUI

/// One message on the Today screen, and the one thing it may offer to reverse.
///
/// The `UndoRecord` lives only here. Replacing the banner drops it, which is the intended
/// lifetime: Undo is for "what I just did", not for last hour.
struct PlanBanner: Identifiable, Equatable {
    enum Action: Equatable {
        /// Tapping the banner opens the inbox, where the rows that did not fit went.
        case openInbox
    }

    let id = UUID()
    let text: String
    var isWarning = false
    /// Only set when the record has something to undo.
    var undo: UndoRecord?
    var action: Action?
    /// Shown as the result of an Undo, which lingers a little longer than a plain success.
    var afterUndo = false
    /// A hint or a confirmation the screen already makes obvious (a tap that opened nothing, a
    /// block that just appeared). It never takes the place of a banner that still offers Undo.
    var isAdvisory = false

    init(text: String, isWarning: Bool = false, undo: UndoRecord? = nil,
         action: Action? = nil, afterUndo: Bool = false, isAdvisory: Bool = false) {
        self.text = text
        self.isWarning = isWarning
        self.undo = undo?.hasEffect == true ? undo : nil
        self.action = action
        self.afterUndo = afterUndo
        self.isAdvisory = isAdvisory
    }

    /// What Today should be showing when `incoming` arrives while `current` is up.
    ///
    /// Any banner normally replaces the last, and replacing drops its `UndoRecord`. That is right
    /// for the result of another real action, and wrong for a mis-tap warning or an "Added"
    /// line arriving seconds after Fill day or a template: it would silently cost the user their
    /// only way back. So an advisory banner yields to a pending Undo instead of keeping it alive
    /// beside it (the banner holds one record, and two rows would crowd the bar). The caller
    /// speaks the dropped text to VoiceOver, since nothing else will.
    static func keepingUndo(_ incoming: PlanBanner, over current: PlanBanner?) -> PlanBanner {
        if incoming.isAdvisory, let current, current.undo != nil { return current }
        return incoming
    }

    /// How long it stays when nothing is holding it open.
    ///
    /// Warnings linger because an error that disappears in 2.6 seconds may as well not have
    /// been shown. A banner with an Undo button gets longer than a plain success, because
    /// reaching for it takes a moment.
    var lifetime: TimeInterval {
        if isWarning { return 7 }
        if undo != nil { return 6 }
        if afterUndo { return 4 }
        return 2.6
    }

    /// The same banner without its tap action, for the inbox tray, where "open your inbox"
    /// has nowhere to go. Keeps the id (so the timer and announcement are not restarted) and
    /// the record (so Undo still works there).
    var withoutAction: PlanBanner {
        var copy = self
        copy.action = nil
        return copy
    }

    /// What Undo will do, for VoiceOver.
    var undoHint: String {
        guard let undo else { return "" }
        if undo.cleared != nil { return "Brings back the blocks you started over" }
        if !undo.placements.isEmpty { return "Puts the tasks back in your inbox" }
        return "Reverses what was just added"
    }
}

/// The banner itself. Shared by Today and the inbox tray (the tray covers Today, so without a
/// copy there Fill day's Undo would be hidden under the sheet).
///
/// Material-backed with a symbol and primary text rather than coloured text: orange text
/// failed contrast (design review M5/S4), and colour is never the only signal here.
struct PlanBannerView: View {
    let banner: PlanBanner
    var onUndo: () -> Void
    var onDismiss: () -> Void
    var onAction: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverRunning
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))

        layout {
            message
            if banner.undo != nil {
                Button(action: onUndo) {
                    // A text-only button has no shape to say "tappable" now that ink is the
                    // accent (tokens 4.4), so it carries a symbol. The label stays "Undo".
                    HStack(spacing: Spacing.xxs) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.footnote)
                            .accessibilityHidden(true)
                        Text("Undo")
                    }
                    .typeRole(.chipTitle)
                    .foregroundStyle(ColorRole.inkPrimary.color)
                    // Padding before the frame: the label is wider than 44pt, so the frame alone
                    // left the text about 4pt from the card edge. This gives ~12pt and a wider hit.
                    .padding(.horizontal, Spacing.xs)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityHint(banner.undoHint)
            }
            // The timer is off under VoiceOver, so the message needs a way out.
            if voiceOverRunning {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .foregroundStyle(ColorRole.inkPrimary.color)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Dismiss")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.card))
        .cardEdge(radius: Radius.card)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onDismiss)
        // Announced once per banner by TodayView, not here: this view reappears when the inbox
        // tray opens, and that must not read the same message again.
    }

    /// What a tap on the message does. A banner with an action opens it; otherwise one that
    /// carries Undo does nothing, because it is the only way back and Q7 now opens the tray
    /// with this banner in it, under the thumb. A plain banner dismisses.
    private enum BodyTap { case action, nothing, dismiss }

    private var bodyTap: BodyTap {
        if banner.action != nil { return .action }
        return banner.undo != nil ? .nothing : .dismiss
    }

    @ViewBuilder
    private var message: some View {
        switch bodyTap {
        case .action, .dismiss:
            Button(action: bodyTap == .action ? onAction : onDismiss) { messageRow }
                .buttonStyle(.plain)
                .accessibilityLabel(messageLabel)
                .accessibilityHint(bodyTap == .action ? "Opens your inbox" : "Dismisses this message")
        case .nothing:
            // Not a Button: a dead control that VoiceOver announces as tappable would be a bug.
            // The screen reader still gets the whole sentence, and Undo is its own element.
            messageRow
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(messageLabel)
        }
    }

    private var messageLabel: String { (banner.isWarning ? "Warning. " : "") + banner.text }

    private var messageRow: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: banner.isWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.footnote)
                // Success has no colour (tokens D4), and green is also a category hue.
                .foregroundStyle((banner.isWarning ? ColorRole.warning : .inkPrimary).color)
                .accessibilityHidden(true)
            Text(banner.text)
                .typeRole(.label)
                .foregroundStyle(ColorRole.inkPrimary.color)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if banner.action != nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ColorRole.inkTertiary.color)
                    .padding(.trailing, Spacing.xs)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

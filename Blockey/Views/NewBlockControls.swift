import SwiftUI
import UIKit

/// Sizes the New block page uses that are neither spacing nor a token (`docs/ui-spec-new-block.md`
/// 2.1). Sizes, not spaces: they are never snapped to the spacing scale.
enum NewBlockMetrics {
    static let addHeight: CGFloat = 56
    static let rulerHeight: CGFloat = 84
    static let indicatorWidth: CGFloat = 3
    static let indicatorHeight: CGFloat = 46
    static let wheelPanelHeight: CGFloat = 160
    static let edgeFade: CGFloat = Spacing.xl
    static let minorTick: CGFloat = 12
    static let mediumTick: CGFloat = 20
    static let majorTick: CGFloat = 28
    static let swatchRingGap: CGFloat = Stroke.selection
}

// MARK: - Length ruler

/// Where a scroll should come to rest: a whole 5 minute tick, never past the limit. The rule is
/// `LengthRuler.snappedOffset`, which is tested; this only hands the proposed target to it.
struct LengthRulerSnap: ScrollTargetBehavior {
    var limit: Int

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.x = LengthRuler.snappedOffset(target.rect.origin.x, limit: limit)
    }
}

/// The tick haptic. Its own modifier, as `DragHaptics` is: chained optional-trigger
/// `.sensoryFeedback` calls inside a big body blew the type checker once.
private struct RulerTickFeedback: ViewModifier {
    let minutes: Int
    let isUserDriven: Bool

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: minutes) { old, new in
            Self.feedback(old: old, new: new, isUserDriven: isUserDriven)
        }
    }

    /// Only a change the finger (or its momentum) made. A clamp, a suggestion or a VoiceOver
    /// step sets the value from code and must not tick.
    static func feedback(old: Int, new: Int, isUserDriven: Bool) -> SensoryFeedback? {
        isUserDriven && old != new ? .selection : nil
    }
}

/// The length ruler: a horizontal dial that snaps to 5 minutes (spec 2.8 and 7.1).
///
/// Offset based. The scroll content has a spacer of half the viewport at each end, so the
/// content offset *is* `LengthRuler.offset(forMinutes:)` and no inset arithmetic is needed.
/// The tick marks are one `Canvas`, so 96 ticks are a single draw, not 96 views.
struct LengthRulerPanel: View {
    @Binding var minutes: Int
    /// `ManualEdit.maxMinutes` from the chosen start. Ticks past it are dim and the dial stops.
    let limit: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var position = ScrollPosition(x: 0)
    @State private var viewportWidth: CGFloat = 0
    @State private var offsetX: CGFloat = 0
    /// True while a finger or its momentum is moving the dial. Only then does the scroll write
    /// the value; a programmatic scroll never does, so the two cannot fight.
    @State private var isUserDriven = false
    /// The last value the dial itself wrote. A `minutes` that differs came from elsewhere (a
    /// suggestion, a clamp), and that change wins over a scroll still in flight.
    @State private var lastWritten: Int?

    private var contentWidth: CGFloat {
        CGFloat(LengthRuler.tickMinutes.count) * LengthRuler.pointsPerStep
    }

    var body: some View {
        let pad = max(0, viewportWidth / 2 - LengthRuler.pointsPerStep / 2)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                Color.clear.frame(width: pad, height: NewBlockMetrics.rulerHeight)
                RulerTicks(limit: limit, current: minutes, showsSubHour: !typeSize.isAccessibilitySize)
                    .frame(width: contentWidth, height: NewBlockMetrics.rulerHeight)
                Color.clear.frame(width: pad, height: NewBlockMetrics.rulerHeight)
            }
        }
        .scrollPosition($position)
        .scrollTargetBehavior(LengthRulerSnap(limit: limit))
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.x }) { _, x in
            offsetX = x
            guard isUserDriven else { return }
            let read = LengthRuler.minutes(forOffset: x, limit: limit)
            if read != minutes {
                lastWritten = read
                minutes = read
            }
        }
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.containerSize.width }) { _, width in
            viewportWidth = width
        }
        .onScrollPhaseChange { _, phase in
            isUserDriven = phase == .interacting || phase == .decelerating
        }
        .frame(height: NewBlockMetrics.rulerHeight)
        .background(ColorRole.controlFill.color, in: RoundedRectangle(cornerRadius: Radius.sheet))
        .overlay { indicator }
        .overlay { edgeFades }
        .clipShape(RoundedRectangle(cornerRadius: Radius.sheet))
        // Finger-driven only: an external change during momentum is not a tick under the finger.
        .modifier(RulerTickFeedback(minutes: minutes, isUserDriven: isUserDriven && minutes == lastWritten))
        .onAppear { position = ScrollPosition(x: LengthRuler.offset(forMinutes: minutes)) }
        // Set from elsewhere (a clamp after the start moved, a suggestion, a VoiceOver step).
        .onChange(of: minutes) { _, new in
            guard new != lastWritten else { return }
            // Stop reading the scroll back into `minutes` until the programmatic scroll lands.
            isUserDriven = false
            lastWritten = new
            scroll(to: new)
        }
        // The width is known only after layout: re-seat the dial on the value, not on a stale offset.
        .onChange(of: viewportWidth) { _, _ in scroll(to: minutes, animated: false) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Length")
        .accessibilityValue(SpokenDuration.text(minutes: minutes))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(by: LengthRuler.step)
            case .decrement: step(by: -LengthRuler.step)
            @unknown default: break
            }
        }
        .accessibilityAction(named: "Make 15 minutes longer") { step(by: 15) }
        .accessibilityAction(named: "Make 15 minutes shorter") { step(by: -15) }
    }

    private func scroll(to value: Int, animated: Bool = true) {
        let target = LengthRuler.offset(forMinutes: value)
        guard abs(offsetX - target) > 0.5 else { return }
        if animated && !reduceMotion {
            withAnimation(.snappy) { position.scrollTo(x: target) }
        } else {
            position.scrollTo(x: target)
        }
    }

    /// The VoiceOver path: the same limits as a scroll, with the refusal spoken.
    private func step(by delta: Int) {
        let top = max(LengthRuler.minimum, min(limit, LengthRuler.maximum))
        let wanted = minutes + delta
        let next = min(max(wanted, LengthRuler.minimum), top)
        if next == minutes {
            let text: String
            if delta > 0 {
                text = top < LengthRuler.maximum
                    ? "Can\u{2019}t make it longer. It would end after midnight."
                    : "Can\u{2019}t make it longer. \(SpokenDuration.text(minutes: LengthRuler.maximum)) is the longest."
            } else {
                text = "Can\u{2019}t make it shorter. \(SpokenDuration.text(minutes: LengthRuler.minimum)) is the shortest."
            }
            AccessibilityNotification.Announcement(text).post()
            return
        }
        minutes = next
        AccessibilityNotification.Announcement(SpokenDuration.text(minutes: next)).post()
    }

    private var indicator: some View {
        Capsule()
            .fill(ColorRole.inkPrimary.color)
            .frame(width: NewBlockMetrics.indicatorWidth, height: NewBlockMetrics.indicatorHeight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var edgeFades: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [ColorRole.controlFill.color, ColorRole.controlFill.color.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: NewBlockMetrics.edgeFade)
            Spacer(minLength: 0)
            LinearGradient(colors: [ColorRole.controlFill.color.opacity(0), ColorRole.controlFill.color],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: NewBlockMetrics.edgeFade)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// All 96 ticks in one `Canvas`. Ticks hang from the bottom with 12 pt below; labels sit above
/// the taller ones. Ticks past the limit draw at 0.3 opacity, the app's disabled recipe.
private struct RulerTicks: View {
    let limit: Int
    /// The tick under the indicator draws no label: the indicator would cover it, and the row
    /// above the ruler already says the value.
    let current: Int
    let showsSubHour: Bool

    var body: some View {
        Canvas { context, size in
            let baseline = size.height - Spacing.sm
            for minutes in LengthRuler.tickMinutes {
                let x = LengthRuler.offset(forMinutes: minutes) + LengthRuler.pointsPerStep / 2
                let height: CGFloat
                let role: ColorRole
                switch LengthRuler.tick(forMinutes: minutes) {
                case .minor: height = NewBlockMetrics.minorTick; role = .inkTertiary
                case .medium: height = NewBlockMetrics.mediumTick; role = .inkSecondary
                case .major: height = NewBlockMetrics.majorTick; role = .inkPrimary
                }
                let opacity = minutes > limit ? 0.3 : 1
                let rect = CGRect(x: x - Stroke.hairline / 2, y: baseline - height,
                                  width: Stroke.hairline, height: height)
                context.fill(Path(rect), with: .color(role.color.opacity(opacity)))
                if minutes != current, let label = LengthRuler.label(forMinutes: minutes, showsSubHour: showsSubHour) {
                    let text = Text(label).font(TypeRole.micro.font)
                        .foregroundStyle(ColorRole.inkSecondary.color.opacity(opacity))
                    context.draw(context.resolve(text), at: CGPoint(x: x, y: rect.minY - Spacing.xxs), anchor: .bottom)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Start wheels

/// The Starts picker: the system time wheels, so 12 and 24 hour, AM or PM, the Thai locale and
/// VoiceOver are the system's (spec 7.2). 5 minute steps; `minimum` and `maximum` are the first
/// and last legal start (`NewBlockRange`). The page owns the value: a change goes out through
/// `onChange` (which clamps) and the clamped value comes back in.
struct StartTimeWheel: UIViewRepresentable {
    let start: Date
    let minimum: Date
    let maximum: Date
    let calendar: Calendar
    var onChange: (Date) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    func makeUIView(context: Context) -> UIDatePicker {
        let picker = UIDatePicker()
        picker.datePickerMode = .time
        picker.preferredDatePickerStyle = .wheels
        picker.minuteInterval = NewBlockRange.step
        picker.calendar = calendar
        picker.timeZone = calendar.timeZone
        picker.minimumDate = minimum
        picker.maximumDate = maximum
        picker.date = start
        picker.accessibilityLabel = "Start time"
        picker.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        // The wheel is 160 pt tall in the page, shorter than its natural height: let it compress.
        picker.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return picker
    }

    /// Only what differs: setting `date` on every SwiftUI render would snap a spinning wheel back.
    func updateUIView(_ picker: UIDatePicker, context: Context) {
        context.coordinator.onChange = onChange
        if picker.minimumDate != minimum { picker.minimumDate = minimum }
        if picker.maximumDate != maximum { picker.maximumDate = maximum }
        if picker.date != start { picker.setDate(start, animated: false) }
    }

    final class Coordinator: NSObject {
        var onChange: (Date) -> Void
        init(onChange: @escaping (Date) -> Void) { self.onChange = onChange }
        @objc func changed(_ picker: UIDatePicker) { onChange(picker.date) }
    }
}

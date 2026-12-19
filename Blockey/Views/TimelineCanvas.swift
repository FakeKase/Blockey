import SwiftUI

/// The day, drawn top to bottom.
///
/// One point of geometry underpins everything: `y(for:)` and `date(atY:)` are
/// exact inverses, so a block dragged N points moves by exactly the time N
/// points represents. Every interaction is expressed through those two.
///
/// The hour grid is laid out for real — a `VStack` of fixed-height rows — while
/// blocks are drawn as an overlay positioned by offset. That split matters:
/// `.offset` shifts only *rendering*, so a view moved with it keeps a layout
/// frame at the top of the scroll content and `scrollTo` would jump to the top
/// of the day instead of to now. The hour rows carry the scroll anchors.
struct TimelineCanvas: View {

    /// Scrolls with the day, above the first hour. Nil for none. Used for the state notices at
    /// accessibility sizes, where pinning them in the header would cost a third of the screen.
    var header: AnyView?
    let visible: TimeRange
    let window: TimeRange
    let blocks: [Block]
    /// What is drawn as a meeting.
    let fixed: [Block]
    /// What takes time (`DayContents.blockingFixed`): the overlap marker and the drop haptic read
    /// this, not `fixed`, so A1 can show an event without it marking a block.
    let blockingFixed: [Block]
    /// The selected day. Not derived from `visible.start` (an overnight event puts that before
    /// midnight) or from `window`: the day bounds and "is this block inside the day" need the day.
    let day: Date
    /// Gaps large enough to hold the armed task. Empty when nothing is armed.
    let candidateGaps: [TimeRange]
    /// Free gaps a tap can turn into a block, for VoiceOver. Empty while a task is armed (the
    /// candidate slots speak for themselves) and on a day that has passed.
    let openGaps: [TimeRange]
    let armedDuration: TimeInterval?
    /// The armed task's title, for the free slots' spoken hint. Nil when nothing is armed.
    var armedTitle: String?
    let now: Date
    let snapMinutes: Int
    let calendar: Calendar

    var onSelectBlock: (Block) -> Void
    var onPlace: (Date) -> Void
    /// A tap on empty timeline, as the time under the finger. The caller decides whether that
    /// opens anything: this view knows geometry, not rules.
    var onTapFreeTime: (Date) -> Void
    /// The block the New block page just added: scroll it into view, give it a brief highlight,
    /// then call `onFocusHandled`. Nil is the usual state. This is the one canvas input that
    /// scrolls to a block; it must be the last scroll write after a reload (docs/ui-spec-new-block.md 1.7).
    var focusBlockID: Block.ID?
    var onFocusHandled: () -> Void = {}
    /// Writes a drag or a resize. Returns whether the write happened, so the drop haptic fires
    /// only for an edit that saved; a refused or failed write gives the error feedback alone.
    var onMove: (Block, TimeRange) -> Bool

    /// The raw drag, written by the gestures. Never read directly: `drag` below is this value only
    /// while a touch is really down.
    @State private var dragState: DragState?
    /// True while the move or the resize touch is down. A `@GestureState` resets itself when the
    /// gesture ends *or is cancelled* (a system alert, a notification pull, a competing recogniser),
    /// which `onEnded` does not report. That reset is what keeps the lift, offset and z-order from
    /// outliving the touch. One per gesture, so one resetting cannot clear the other.
    @GestureState private var moveActive = false
    @GestureState private var resizeActive = false
    /// What the chips draw and the haptics read: the raw drag, only while its touch is alive.
    private var drag: DragState? {
        guard let dragState else { return nil }
        switch dragState.mode {
        case .move: return moveActive ? dragState : nil
        case .resize: return resizeActive ? dragState : nil
        }
    }
    /// Bumped when a drag or resize is committed, to fire the drop haptic once. The overlap
    /// decides which one, so a drop onto a meeting reads differently from a clean one.
    @State private var drop = DropFeedback()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// Already capped at accessibility1 by `TodayView` (on the call, before the empty-day card), so
    /// the metrics below read the capped size and the grid and the text stop growing together.
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    /// Which block VoiceOver focus belongs on after a rotor action moves or resizes it.
    @AccessibilityFocusState private var focusedKey: String?

    /// The scroll position, kept in a reference so reading it each frame never redraws the canvas.
    private final class ScrollProbe {
        var offset: CGFloat = 0
        var height: CGFloat = 0
        /// What covers the scroll view's edges (the bottom bar, a banner): not visible time.
        var insetTop: CGFloat = 0
        var insetBottom: CGFloat = 0
    }
    @State private var probe = ScrollProbe()
    /// Only the focus scroll writes it: a scroll to a block needs an exact offset, which an hour
    /// anchor cannot give when the block is before the first hour mark.
    @State private var scrollPosition = ScrollPosition()
    /// The block drawn with the highlight, and how strongly (0 to 1).
    @State private var highlightID: Block.ID?
    @State private var highlightAmount: Double = 0

    private var category: UIContentSizeCategory { TimelineMetrics.category(for: typeSize) }
    private var metrics: TimelineMetrics { TimelineMetrics.make(category: category) }
    private var hourHeight: CGFloat { metrics.hourHeight }
    private var minimumBlockHeight: CGFloat { metrics.minimumBlockHeight }
    private var nowPillHeight: CGFloat { metrics.pillHeight }
    /// Measured from the 24 labels and the pill, never a scaled constant (spec 2.4).
    private var gutter: GutterMeasure.Choice {
        GutterMeasure.choose(locale: locale, calendar: calendar, category: category)
    }
    private var gutterWidth: CGFloat { gutter.width }

    private struct DragState: Equatable {
        enum Mode { case move, resize }
        let id: String
        let mode: Mode
        /// Raw finger travel, so a moved chip follows the finger smoothly.
        var offset: CGFloat
        /// Where the edit would land if the finger lifted now, snapped and held inside the day.
        /// The snap haptic, the live time on the chip and the live overlap marker all read this.
        var proposed: TimeRange
    }

    struct DropFeedback: Equatable {
        var id = 0
        var overlapsMeeting = false
    }

    /// Chip geometry for the trailing strip (`docs/ui-spec-timeline-touch.md` 5.2). An editable
    /// block of 30 minutes or more, or one that overlaps a meeting, reserves the strip inside the
    /// chip, so the title and time lay out in what is left and can never meet the grabber or the
    /// marker. Built from the spacing scale: 4 gap, 20 grabber, 4 edge.
    enum Strip {
        static let grabberWidth: CGFloat = 20
        static let grabberHeight: CGFloat = 3
        static let width: CGFloat = Spacing.xxs + grabberWidth + Spacing.xxs
        /// The marker disc. A fixed size on purpose, like the 7 pt now-dot: the chip is capped and a
        /// scaled "!" would outgrow a 16 pt disc.
        static let markerDiameter: CGFloat = 16
        /// Centred in the strip, so the trailing gap is whatever is left: 6 pt.
        static let markerTrailing: CGFloat = (width - markerDiameter) / 2
        /// The resize target: flush to the chip's trailing edge and inside the chip only.
        static let hitWidth: CGFloat = 44
        static let hitMaxHeight: CGFloat = 44
        /// Finger travel before a touch in the zone becomes a resize. Under it, a tap falls through.
        static let resizeThreshold: CGFloat = 8
    }

    /// The bounds a move or resize is held in: the calendar day intersected with what is visible.
    private var editBounds: TimeRange? {
        ManualEdit.dayBounds(day: day, visible: visible, calendar: calendar)
    }

    /// Drag and resize are offered only on a block Blockey can edit whose stored range lies wholly
    /// inside the selected day. A block that already crosses midnight (Calendar.app can make one)
    /// behaves like an uneditable one for both; tap still opens its sheet (addendum R0.2).
    private func canMoveOrResize(_ block: Block) -> Bool {
        block.isEditable && ManualEdit.isInsideDay(block.range, day: day, calendar: calendar)
    }

    private func overlappingMeetings(_ range: TimeRange) -> [Block] {
        ManualEdit.conflicts(range, with: blockingFixed, range: \.range)
    }

    // MARK: Geometry

    private func y(for date: Date) -> CGFloat {
        CGFloat(date.timeIntervalSince(visible.start) / 3600) * hourHeight
    }

    private func date(atY y: CGFloat) -> Date {
        visible.start.addingTimeInterval(TimeInterval(y / hourHeight * 3600))
    }

    private func height(for range: TimeRange) -> CGFloat {
        CGFloat(range.duration / 3600) * hourHeight
    }

    private var hourMarks: [Date] {
        var marks: [Date] = []
        var cursor = calendar.flooredToHour(visible.start)
        while cursor < visible.end {
            marks.append(cursor)
            cursor = cursor.addingTimeInterval(3600)
        }
        return marks
    }

    /// The hour row the day should open on.
    private var anchorHour: Date? {
        let clamped = min(max(now, visible.start), visible.end.addingTimeInterval(-1))
        return hourMarks.last { $0 <= clamped } ?? hourMarks.first
    }

    // MARK: Body

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if let header {
                        header
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(ColorRole.canvas.color)
                    }
                    // Room above the first hour for half the now pill and the first label, which
                    // hangs above its rule. Outside the grid, so `y(for:)` does not move.
                    Color.clear.frame(height: metrics.topInset)
                    // The zones and overlays hang off the grid, not the stack, so the header
                    // does not shift their geometry. The grid is hidden from VoiceOver BEFORE the
                    // overlay is attached: after it, the modifier would hide the overlay's items.
                    hourGrid
                        .accessibilityHidden(true)
                        .background(alignment: .topLeading) { zones }
                        .overlay(alignment: .topLeading) { overlays }
                }
                .padding(.bottom, 150)
            }
            // Under the scroll content, so the runway below the day is a token surface too
            // rather than the system background (which is pure black in dark mode, D7).
            .background(ColorRole.timelineOut.color)
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }) { _, y in probe.offset = y }
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.containerSize.height }) { _, h in probe.height = h }
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentInsets.top }) { _, v in probe.insetTop = v }
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentInsets.bottom }) { _, v in probe.insetBottom = v }
            .scrollPosition($scrollPosition)
            .onAppear { scrollToNow(proxy, animated: false) }
            // A new block outside the old range grows `visible`; the focus scroll must win.
            .onChange(of: visible) { _, _ in
                if focusBlockID == nil { scrollToNow(proxy, animated: true) }
            }
            .task(id: focusBlockID) { await focus(on: focusBlockID, proxy: proxy) }
            // A cancelled gesture never calls onEnded, so a lift could outlive backgrounding.
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { dragState = nil }
            }
            // A cancelled touch resets its gesture state; drop the stale raw value with it.
            .onChange(of: moveActive) { _, active in
                if !active, dragState?.mode == .move { dragState = nil }
            }
            .onChange(of: resizeActive) { _, active in
                if !active, dragState?.mode == .resize { dragState = nil }
            }
            .modifier(DragHaptics(pickedUp: drag?.id, proposed: drag?.proposed, drop: drop))
        }
    }

    /// Scroll to the new block (only if it is not already fully on screen, with the hour before it
    /// above it), then flash it: 0.2 s in, 0.8 s hold, 0.2 s out; no fade under Reduce Motion.
    ///
    /// A newer focus cancels this task. `sleep` throws on cancel, so every wait returns instead of
    /// carrying on: the cleanup below must not clear the newer block's highlight or its host id.
    private func focus(on id: Block.ID?, proxy: ScrollViewProxy) async {
        guard let id else { return }
        guard let block = blocks.first(where: { $0.id == id }) else { onFocusHandled(); return }
        // The header scrolls with the day at accessibility sizes, which moves the grid by an
        // amount this view does not know: scroll anyway there.
        let top = metrics.topInset + y(for: block.range.start)
        let bottom = top + height(for: block.range)
        // Only the band the bars leave uncovered counts: a block under the bottom bar is off screen.
        let bandTop = probe.offset + probe.insetTop
        let bandBottom = probe.offset + probe.height - probe.insetBottom
        let onScreen = header == nil && probe.height > 0 && top >= bandTop && bottom <= bandBottom
        if !onScreen {
            let animation: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.25)
            if header == nil {
                // The hour before the block at the top, never above the start of the day.
                let wanted = max(0, top - hourHeight) - probe.insetTop
                withAnimation(animation) { scrollPosition.scrollTo(y: wanted) }
            } else {
                let hourBefore = calendar.flooredToHour(block.range.start).addingTimeInterval(-3600)
                if let mark = hourMarks.last(where: { $0 <= hourBefore }) ?? hourMarks.first {
                    withAnimation(animation) { proxy.scrollTo(mark, anchor: .top) }
                }
            }
            do { try await _Concurrency.Task.sleep(for: .milliseconds(reduceMotion ? 50 : 300)) } catch { return }
        }
        highlightID = id
        withAnimation(reduceMotion ? nil : .easeIn(duration: 0.2)) { highlightAmount = 1 }
        do { try await _Concurrency.Task.sleep(for: .milliseconds(1000)) } catch { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { highlightAmount = 0 }
        do { try await _Concurrency.Task.sleep(for: .milliseconds(reduceMotion ? 0 : 200)) } catch { return }
        highlightID = nil
        onFocusHandled()
    }

    private func scrollToNow(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let anchorHour else { return }
        if animated {
            withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(anchorHour, anchor: .center) }
        } else {
            proxy.scrollTo(anchorHour, anchor: .center)
        }
    }

    // MARK: Grid

    private var hourGrid: some View {
        VStack(spacing: 0) {
            ForEach(hourMarks, id: \.self) { mark in
                HStack(alignment: .top, spacing: 8) {
                    hourLabel(mark)
                        .typeRole(.micro)
                        .foregroundStyle(ColorRole.inkSecondary.color)
                        .frame(width: gutterWidth - 8, alignment: .trailing)
                        .offset(y: -metrics.labelHang)
                        // The now pill sits in the gutter and would sit on top of this label.
                        .opacity(isUnderNowPill(mark) ? 0 : 1)
                    Rectangle()
                        .fill(ColorRole.hairline.color)
                        .frame(height: Stroke.hairline)
                }
                .frame(height: hourHeight, alignment: .top)
                .id(mark)
            }
        }
    }

    /// One hour label in the form `GutterMeasure` chose, so it never truncates: one line, two lines
    /// for a 12 hour clock that is too wide, or one line scaled down. Never an ellipsis.
    @ViewBuilder
    private func hourLabel(_ mark: Date) -> some View {
        let labels = gutter.labels
        let hour = calendar.component(.hour, from: mark)
        let text = labels.indices.contains(hour) ? labels[hour] : ""
        switch gutter.form {
        case .single:
            Text(text).lineLimit(1)
        case .stacked:
            Text(text).lineLimit(2).multilineTextAlignment(.trailing)
        case .scaled(let factor):
            Text(text).lineLimit(1).minimumScaleFactor(factor)
        }
    }

    /// Whether the now pill would cover this hour's label. The pill is the more useful of the two
    /// for the quarter hour either side of an hour, and the rule next to the label stays.
    private func isUnderNowPill(_ mark: Date) -> Bool {
        visible.contains(now) && Self.pillCoversLabel(hourY: y(for: mark), nowY: y(for: now),
                                                      pillHeight: nowPillHeight,
                                                      clearance: metrics.pillClearance)
    }

    /// The pure rule behind `isUnderNowPill`: within 16pt of the hour (15 minutes at 64pt an hour,
    /// not the ten the comment above once said). The label hangs 5pt above its rule and is about
    /// 13pt tall, the pill is 20pt centred on the now-line, so they overlap from 18pt before the
    /// hour to 15pt after it; 16 is the symmetric value that hides the label whenever they touch.
    ///
    /// The pill height and the clearance scale with the text, so the rule takes them as inputs:
    /// the quarter hour either side of an hour is 16 pt at default and scales with `hourHeight`.
    static func pillCoversLabel(hourY: CGFloat, nowY: CGFloat,
                                pillHeight: CGFloat = basePillHeight, clearance: CGFloat = 6) -> Bool {
        abs(hourY - nowY) < pillHeight / 2 + clearance
    }

    /// The two planning zones, painted under the hour rules so the rules stay visible in both.
    ///
    /// In light the window is lifted to white and the outside is the canvas; in dark the window is
    /// the canvas and the outside is dimmer (design-tokens 4.1). They span the gutter too, so the
    /// hour labels sit on a token surface. This used to be a 4 percent `Color.primary` shade drawn
    /// *over* the grid, which is not a surface and is what put meetings in front of blocks.
    private var zones: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(ColorRole.timelineIn.color)
            ForEach(outsideWindow, id: \.start) { range in
                Rectangle()
                    .fill(ColorRole.timelineOut.color)
                    .frame(height: height(for: range))
                    .offset(y: y(for: range.start))
            }
        }
        .allowsHitTesting(false)
    }

    /// Everything positioned by time rather than by stack order.
    private var overlays: some View {
        GeometryReader { geo in
            let contentWidth = geo.size.width - gutterWidth

            ZStack(alignment: .topLeading) {
                // First, so it is under everything: the armed slots and the block chips keep
                // their own gestures, and this layer only sees taps nothing else wanted.
                tapLayer(size: geo.size)
                gapLayer(width: contentWidth)
                freeSlotElements(width: contentWidth)
                scheduleLayer(width: contentWidth)
                nowIndicator(width: geo.size.width)
            }
            // One container for the day's items, so `accessibilitySortPriority` orders them among
            // themselves and not against the header's controls. Unverified without VoiceOver; the
            // fallback if the order is wrong on the phone is `accessibilityChildren` (spec 4.1).
            .accessibilityElement(children: .contain)
        }
    }

    private var outsideWindow: [TimeRange] {
        var ranges: [TimeRange] = []
        if visible.start < window.start {
            ranges.append(TimeRange(start: visible.start, end: window.start))
        }
        if window.end < visible.end {
            ranges.append(TimeRange(start: window.end, end: visible.end))
        }
        return ranges
    }

    /// The whole day, as one tap target. The gutter is left out: an hour label is not free time.
    ///
    /// Hidden from VoiceOver; `freeSlotElements` is how a VoiceOver user reaches the same action.
    private func tapLayer(size: CGSize) -> some View {
        Color.clear
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .onTapGesture(count: 1, coordinateSpace: .local) { location in
                guard location.x >= gutterWidth else { return }
                onTapFreeTime(date(atY: location.y))
            }
            .accessibilityHidden(true)
    }

    /// One VoiceOver element per free gap while nothing is armed. Nothing is drawn: the gap is
    /// just time between chips, and a sighted user taps it directly.
    ///
    /// Sort priority follows the start time, on these and on the chips, so the day reads top to
    /// bottom instead of every free slot first (gaps sit before the chips in this stack).
    private func freeSlotElements(width: CGFloat) -> some View {
        ForEach(openGaps, id: \.start) { gap in
            Color.clear
                .frame(width: width - 8, height: max(minimumBlockHeight, height(for: gap)))
                .offset(x: gutterWidth + 4, y: y(for: gap.start))
                .accessibilityElement()
                .accessibilityLabel(TimelineSpeech.freeSlotLabel(minutes: Int(gap.duration / 60)))
                .accessibilityValue(TimelineSpeech.freeSlotValue(range: gap, calendar: calendar, locale: speechLocale))
                .accessibilityHint(TimelineSpeech.freeSlotHint(armedTitle: nil))
                .accessibilityAddTraits(.isButton)
                .accessibilitySortPriority(readingPriority(gap.start, kind: .freeSlot))
                .accessibilityAction { onTapFreeTime(gap.start) }
        }
    }

    /// Larger reads first, so earlier is larger; ties break meeting, block, slot, then column.
    private func readingPriority(_ start: Date, kind: TimelineSpeech.ReadingKind, column: Int = 0) -> Double {
        TimelineSpeech.readingPriority(start: start, visibleStart: visible.start, kind: kind, column: column)
    }

    /// Spoken times follow the phone's 12 or 24 hour setting.
    private var speechLocale: Locale { .autoupdatingCurrent }

    private func gapLayer(width: CGFloat) -> some View {
        ForEach(candidateGaps, id: \.start) { gap in
            let duration = armedDuration ?? 0
            // The accent is ink, so the wash is a faint ink tint and the edge is solid ink: the old
            // accent-at-alpha edge and label were 3.4:1 on the wash. Ink on the wash is 15.0:1 in
            // light and 10.9:1 in dark (design-tokens section 5, pinned by DesignTokenContrastTests).
            RoundedRectangle(cornerRadius: Radius.chip)
                .fill(AccentWash.color)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.chip)
                        .strokeBorder(ColorRole.accent.color,
                                      style: StrokeStyle(lineWidth: Stroke.emphasis, dash: [5, 4]))
                )
                .overlay(alignment: .top) {
                    Text("Tap to place")
                        .typeRole(.chipTitleCompact)
                        .foregroundStyle(ColorRole.inkPrimary.color)
                        // The slot is a wash, so an hour rule shows through it and would strike
                        // the words when a slot starts near an hour. The same two layers the slot
                        // sits on (surface, then wash) make a patch that matches it and hides the rule.
                        .padding(.horizontal, Spacing.xs)
                        .background {
                            ZStack {
                                ColorRole.timelineIn.color
                                AccentWash.color
                            }
                            .clipShape(RoundedRectangle(cornerRadius: Radius.chip))
                        }
                        .padding(.top, Spacing.xxs)
                        .opacity(height(for: gap) > 34 ? 1 : 0)
                }
                .frame(width: width - 8, height: max(minimumBlockHeight, height(for: gap)))
                .offset(x: gutterWidth + 4, y: y(for: gap.start))
                .contentShape(Rectangle())
                .accessibilityElement()
                .accessibilityLabel(TimelineSpeech.freeSlotLabel(minutes: Int(gap.duration / 60)))
                .accessibilityValue(TimelineSpeech.freeSlotValue(range: gap, calendar: calendar, locale: speechLocale))
                .accessibilityHint(TimelineSpeech.freeSlotHint(armedTitle: armedTitle))
                .accessibilityAddTraits(.isButton)
                .accessibilitySortPriority(readingPriority(gap.start, kind: .freeSlot))
                .accessibilityAction {
                    onPlace(DaySchedule.snap(gap.start, toMinutes: snapMinutes, calendar: calendar))
                }
                .gesture(
                    SpatialTapGesture().onEnded { value in
                        // Snap first, then clamp — never the other way round.
                        // Clamping last is what guarantees the block stays
                        // inside the gap: a gap starting at 10:50 would
                        // otherwise snap back to 10:45 and overlap the meeting
                        // that just ended.
                        let tapped = date(atY: y(for: gap.start) + value.location.y)
                        let snapped = DaySchedule.snap(tapped, toMinutes: snapMinutes, calendar: calendar)
                        let latestStart = gap.end.addingTimeInterval(-duration)
                        onPlace(min(max(snapped, gap.start), max(gap.start, latestStart)))
                    }
                )
        }
    }

    /// Meetings and blocks share one column system.
    ///
    /// Laying them out separately would let a block dragged over a meeting draw
    /// on top of it — the two must compete for the same horizontal space to
    /// stay readable, exactly as they would in Calendar.
    /// A block with the key its view identity and VoiceOver focus ride on (`Block.stableKeys`).
    private struct Keyed {
        let block: Block
        let key: String
    }

    private func scheduleLayer(width: CGFloat) -> some View {
        let all = fixed + blocks
        let keyed = zip(all, Block.stableKeys(for: all)).map { Keyed(block: $0, key: $1) }
        // A 15 minute minimum footprint: a 5 minute meeting is drawn a quarter hour tall, and the
        // full-width block that follows it must not cover its title.
        let columns = TimelineLayout.columns(for: keyed, range: \.block.range, minimumDuration: 15 * 60)
        return ForEach(columns, id: \.item.key) { placed in
            let item = placed.item.block
            let slot = columnFrame(placed: placed, width: width)

            Group {
                if item.isFixed {
                    let chipHeight = max(minimumBlockHeight, height(for: item.range))
                    FixedEventChip(block: item, availableHeight: chipHeight, metrics: metrics,
                                   calendar: calendar, locale: speechLocale)
                        .frame(width: slot.width, height: drawnHeight(chipHeight), alignment: .top)
                        .clipped()
                        .offset(x: gutterWidth + slot.x, y: y(for: item.range.start))
                } else {
                    blockView(item, key: placed.item.key, slot: slot)
                }
            }
            .accessibilitySortPriority(readingPriority(item.range.start,
                                                        kind: item.isFixed ? .meeting : .block,
                                                        column: placed.column))
        }
    }

    private func blockView(_ block: Block, key: String, slot: (x: CGFloat, width: CGFloat)) -> some View {
        let isDragging = drag?.id == block.id
        let isMoving = isDragging && drag?.mode == .move
        let isResizing = isDragging && drag?.mode == .resize
        let moveOffset = isMoving ? (drag?.offset ?? 0) : 0
        // While resizing, the chip is as tall as the snapped proposal, so it shows what will save.
        let liveRange = isDragging ? (drag?.proposed ?? block.range) : block.range
        let chipHeight = max(minimumBlockHeight, height(for: isResizing ? liveRange : block.range))

        // Decided from the stored duration, so a chip does not gain or lose its strip mid-resize.
        let showsGrabber = canMoveOrResize(block) && ManualEdit.canResize(duration: block.range.duration)
        // The marker is derived on every render from the live range and the blocking meetings.
        // Nothing is stored, so deleting the meeting removes it.
        let overlaps = overlappingMeetings(liveRange)
        let marked = !overlaps.isEmpty
        let meetings = overlaps.map { OverlapCopy.Meeting(title: $0.title, range: $0.range) }
        let drawn = drawnHeight(chipHeight)

        return BlockChip(block: block, availableHeight: chipHeight,
                         displayRange: liveRange,
                         overlaps: meetings,
                         reservesStrip: showsGrabber || marked,
                         metrics: metrics, calendar: calendar, locale: speechLocale)
            .frame(width: slot.width, height: drawn, alignment: .top)
            // The invariant: a block never draws outside the time it occupies.
            // Content that cannot fit is cut off rather than allowed to spill
            // over its neighbours.
            .clipped()
            .overlay {
                // The brief flash after Add. Decorative, so no accessibility element.
                if highlightID == block.id {
                    RoundedRectangle(cornerRadius: Radius.chip)
                        .fill(AccentWash.color)
                        .opacity(highlightAmount)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: drawn < 24 ? .trailing : .topTrailing) {
                if marked {
                    OverlapMarker()
                        .padding(.top, drawn < 24 ? 0 : Spacing.xxs)
                        .padding(.trailing, Strip.markerTrailing)
                        .transition(.opacity)
                }
            }
            // 0.15 s fade in and out while dragging; none under Reduce Motion.
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: marked)
            .overlay(alignment: .bottomTrailing) {
                if showsGrabber {
                    resizeZone(for: block, drawnHeight: drawn)
                        // Fades while the block moves, and stays while it is being resized.
                        .opacity(isMoving ? 0 : 1)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: isMoving)
                }
            }
            .shadow(color: .black.opacity(isDragging ? 0.18 : 0),
                    radius: isDragging ? 8 : 0, y: isDragging ? 4 : 0)
            .scaleEffect(isDragging ? 1.02 : 1)
            // The lift still applies under Reduce Motion, instantly.
            .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: isDragging)
            .offset(x: gutterWidth + slot.x, y: y(for: block.range.start) + moveOffset)
            .zIndex(isDragging ? 10 : 1)
            .onTapGesture { onSelectBlock(block) }
            // A repeating or all-day event shares one identifier across every
            // occurrence, so dragging this one would rewrite a different one. A block that
            // already crosses midnight is not draggable either.
            .gesture(moveGesture(for: block), isEnabled: canMoveOrResize(block))
            .modifier(RotorNudges(enabled: canMoveOrResize(block) && armedDuration == nil,
                                  focusKey: key, focus: $focusedKey) { action in
                self.nudge(action, block: block, key: key)
            })
    }

    /// What a chip draws, one hairline short of the time it earns.
    ///
    /// Two chips that meet at a boundary would each draw a 1pt border there and read as a 2pt rule.
    /// Stopping each chip one hairline early leaves a 1pt seam of grid between them instead, which
    /// also separates two chips of the same colour. `ChipDensity` is still chosen from the full
    /// height, so no threshold moves, and the chip's own frame (and so its hit area) is the
    /// drawn height, which is 1pt under the time it covers.
    private func drawnHeight(_ earned: CGFloat) -> CGFloat { earned - Stroke.hairline }

    private func columnFrame<T>(placed: TimelineLayout.Placed<T>, width: CGFloat) -> (x: CGFloat, width: CGFloat) {
        let inset: CGFloat = 4
        let usable = width - inset * 2
        let columnWidth = usable / CGFloat(placed.columnCount)
        return (inset + columnWidth * CGFloat(placed.column), columnWidth - 2)
    }

    /// The pill at the default size; the canvas uses `TimelineMetrics.pillHeight`.
    static let basePillHeight: CGFloat = 20

    /// The now-line in `destructive`, with the time in a pill in the gutter. Red is for "this is
    /// happening" and for errors only; no category and no accent is red, so it cannot be mistaken
    /// for a block. The pill carries the time without AM or PM: the day is on screen and the hour
    /// labels beside it say which half it is.
    private func nowIndicator(width: CGFloat) -> some View {
        Group {
            if visible.contains(now) {
                HStack(spacing: 0) {
                    Text(NowPillText.string(for: now, calendar: calendar))
                        .typeRole(.micro)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(ColorRole.onAccent.color)
                        .padding(.horizontal, Spacing.xxs)
                        .frame(height: nowPillHeight)
                        .background(ColorRole.destructive.color, in: Capsule())
                        .frame(width: gutterWidth - 4, alignment: .trailing)
                    Circle()
                        .fill(ColorRole.destructive.color)
                        .frame(width: 7, height: 7)
                    Rectangle()
                        .fill(ColorRole.destructive.color)
                        .frame(height: Stroke.emphasis)
                }
                .frame(width: width, height: nowPillHeight, alignment: .leading)
                .offset(x: 0, y: y(for: now) - nowPillHeight / 2)
                .allowsHitTesting(false)
                // One element, in time order among the items: "Now, 2:41 PM".
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(TimelineSpeech.nowLabel)
                .accessibilityValue(TimelineSpeech.nowValue(now, calendar: calendar, locale: speechLocale))
                .accessibilitySortPriority(readingPriority(now, kind: .now))
            }
        }
    }

    // MARK: Gestures

    /// Points of finger travel to seconds of time, at this canvas's scale.
    private func seconds(_ points: CGFloat) -> TimeInterval {
        TimeInterval(points / hourHeight * 3600)
    }

    /// The one commit path for a drag and a resize. The range was already held inside the day
    /// by `ManualEdit`; this asks the gate once more, because the gate is the rule and the
    /// clamps are only how the gesture stays inside it.
    ///
    /// Returns whether the write happened. A drag ignores it; the rotor announces on it.
    @discardableResult
    private func commit(_ block: Block, to proposed: TimeRange) -> Bool {
        guard proposed != block.range,
              !ManualEdit.crossesMidnightByEdit(original: block.range, proposed: proposed, calendar: calendar)
        else { return false }
        // Feedback follows the write: a failed one has already given the error feedback and must
        // not also give the drop.
        guard onMove(block, proposed) else { return false }
        drop = DropFeedback(id: drop.id + 1, overlapsMeeting: !overlappingMeetings(proposed).isEmpty)
        return true
    }

    /// One VoiceOver rotor action: the same `ManualEdit` rules as the sheet and the same `commit`
    /// as a drag, so the haptic, the midnight gate and the error banner are shared. A refusal never
    /// reaches `onMove`; a failed write has already shown its own banner, so it says nothing more.
    private func nudge(_ action: AccessibilityNudge, block: Block, key: String) {
        switch ManualEdit.nudge(action, original: block.range, calendar: calendar) {
        case .refused(let reason):
            Self.announce(TimelineSpeech.refusal(reason, for: action))
        case .changed(let proposed):
            guard commit(block, to: proposed) else { return }
            let meetings = overlappingMeetings(proposed).map { OverlapCopy.Meeting(title: $0.title, range: $0.range) }
            switch action {
            case .earlier, .later:
                Self.announce(TimelineSpeech.moved(to: proposed, overlaps: meetings,
                                                   calendar: calendar, locale: speechLocale))
            case .longer, .shorter:
                Self.announce(TimelineSpeech.lengthChanged(to: proposed, overlaps: meetings,
                                                           calendar: calendar, locale: speechLocale))
            }
            // The write reloaded the day synchronously; put focus back on the same block next turn.
            DispatchQueue.main.async { focusedKey = key }
        }
    }

    /// High priority, so the value change that follows a successful move does not cut it off.
    private static func announce(_ text: String) {
        var spoken = AttributedString(text)
        spoken.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(spoken).post()
    }

    /// Long-press to pick a block up, then drag.
    ///
    /// A plain drag gesture here would fight the enclosing ScrollView: blocks
    /// can cover most of the day, so any scroll that happens to start on one
    /// would move the block instead of scrolling. Requiring a press first is
    /// what Calendar does, and it makes the two gestures unambiguous.
    private func moveGesture(for block: Block) -> some Gesture {
        LongPressGesture(minimumDuration: 0.28)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .updating($moveActive) { value, active, _ in
                if case .second(true, _?) = value { active = true }
            }
            .onChanged { value in
                guard case .second(true, let move?) = value, let bounds = editBounds else { return }
                // A resize owns the touch until it lifts.
                if let drag, drag.id == block.id, drag.mode == .resize { return }
                let proposed = ManualEdit.snappedMove(original: block.range,
                                                      translation: seconds(move.translation.height),
                                                      snapMinutes: snapMinutes, bounds: bounds, calendar: calendar)
                dragState = DragState(id: block.id, mode: .move, offset: move.translation.height, proposed: proposed)
            }
            .onEnded { value in
                defer { dragState = nil }
                guard case .second(true, let move?) = value, let bounds = editBounds else { return }
                // Bounded by the day as well as by what is visible: an overnight event stretches
                // `visible` before midnight, and a hard drag up would save into yesterday, where
                // the block vanishes.
                let proposed = ManualEdit.snappedMove(original: block.range,
                                                      translation: seconds(move.translation.height),
                                                      snapMinutes: snapMinutes, bounds: bounds, calendar: calendar)
                commit(block, to: proposed)
            }
    }

    /// The resize target: a transparent 44 pt wide rectangle flush to the chip's trailing edge,
    /// as tall as the chip allows (up to 44) and never below it, with the 20 x 3 grabber drawn
    /// inside the reserved strip. The zone is higher priority than the move gesture beneath it, or
    /// dragging the bottom edge would slide the whole block instead of stretching it. A touch that
    /// moves less than 8 pt is a tap and falls through to the chip, which opens the sheet.
    private func resizeZone(for block: Block, drawnHeight chipHeight: CGFloat) -> some View {
        Color.clear
            .frame(width: Strip.hitWidth, height: min(Strip.hitMaxHeight, chipHeight / 2))
            .contentShape(Rectangle())
            .overlay(alignment: .bottomTrailing) {
                // `onFillSecondary` is the one ink that clears 3:1 on every category fill.
                Capsule()
                    .fill(ColorRole.onFillSecondary.color)
                    .frame(width: Strip.grabberWidth, height: Strip.grabberHeight)
                    .padding(.trailing, Spacing.xxs)
                    .padding(.bottom, Spacing.xxs)
                    .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
            // Global, not local: the zone sits at the bottom of a chip that grows with the finger,
            // so a local translation would shrink as the zone moved under it.
            .highPriorityGesture(
                DragGesture(minimumDistance: Strip.resizeThreshold, coordinateSpace: .global)
                    .updating($resizeActive) { _, active, _ in active = true }
                    .onChanged { value in
                        // A move owns the touch until it lifts.
                        if let drag, drag.id == block.id, drag.mode == .move { return }
                        // The 8 pt minimum counts both axes, so a sideways swipe starts this
                        // gesture. It becomes a resize only once it has gone up or down more than
                        // across, and then it stays one (a thumb that drifts is not refused).
                        let underway = dragState?.id == block.id && dragState?.mode == .resize
                        guard underway || ManualEdit.hasVerticalIntent(dx: value.translation.width,
                                                                       dy: value.translation.height)
                        else { return }
                        guard let bounds = editBounds else { return }
                        let proposed = ManualEdit.snappedResize(original: block.range,
                                                                translation: seconds(value.translation.height),
                                                                snapMinutes: snapMinutes, bounds: bounds, calendar: calendar)
                        dragState = DragState(id: block.id, mode: .resize, offset: value.translation.height, proposed: proposed)
                    }
                    .onEnded { value in
                        defer { dragState = nil }
                        // Only a resize that was shown commits; a sideways swipe never was.
                        guard dragState?.id == block.id, dragState?.mode == .resize,
                              let bounds = editBounds else { return }
                        let proposed = ManualEdit.snappedResize(original: block.range,
                                                                translation: seconds(value.translation.height),
                                                                snapMinutes: snapMinutes, bounds: bounds, calendar: calendar)
                        commit(block, to: proposed)
                    }
            )
    }
}

/// The four VoiceOver rotor actions on a block, and the focus key that keeps VoiceOver on it
/// after it moves. Its own modifier so `TimelineCanvas.body` stays cheap to type-check, as
/// `DragHaptics` does. Only an editable block gets the actions (spec 5.1).
private struct RotorNudges: ViewModifier {
    let enabled: Bool
    let focusKey: String
    var focus: AccessibilityFocusState<String?>.Binding
    let perform: (AccessibilityNudge) -> Void

    func body(content: Content) -> some View {
        content
            .accessibilityFocused(focus, equals: focusKey)
            .accessibilityActions {
                if enabled {
                    ForEach(AccessibilityNudge.allCases, id: \.self) { action in
                        Button { perform(action) } label: { Text(verbatim: TimelineSpeech.actionName(action)) }
                    }
                }
            }
    }
}

/// Three distinct events, each once. Pickup: the id goes from nil to a value. Snap: the proposed
/// range changes between two non-nil values (a bare `.selection` on the optional would also fire on
/// pickup and on release). Drop: a committed edit bumps `drop`, and a landing on a meeting is a
/// warning rather than a tap. Split into its own modifier so `body` stays cheap to type-check.
private struct DragHaptics: ViewModifier {
    let pickedUp: String?
    let proposed: TimeRange?
    let drop: TimelineCanvas.DropFeedback

    /// Pure and explicitly typed, so the closures below are trivial for the type checker.
    static func pickup(_ old: String?, _ new: String?) -> SensoryFeedback? {
        if old == nil, new != nil { return .impact(weight: .light) }
        return nil
    }

    static func snap(_ old: TimeRange?, _ new: TimeRange?) -> SensoryFeedback? {
        guard let old, let new, old != new else { return nil }
        return .selection
    }

    static func dropped(_ new: TimelineCanvas.DropFeedback) -> SensoryFeedback {
        new.overlapsMeeting ? .warning : .impact(weight: .light)
    }

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(trigger: pickedUp) { old, new in Self.pickup(old, new) }
            .sensoryFeedback(trigger: proposed) { old, new in Self.snap(old, new) }
            .sensoryFeedback(trigger: drop) { _, new in Self.dropped(new) }
    }
}

/// The overlap marker: a 16 pt `canvas` disc with a `warning` ring and a bold "!". The disc is why
/// the pair is `warning` on `canvas` whichever category fill sits underneath, and a shape plus a
/// glyph means it never relies on colour. It is not `destructive` (reserved for the now-line and
/// errors) and not in the glyph slot (reserved for the done state). The spoken form is the chip's
/// value, so this is hidden from VoiceOver.
private struct OverlapMarker: View {
    var body: some View {
        ZStack {
            Circle().fill(ColorRole.canvas.color)
            Circle().strokeBorder(ColorRole.warning.color, lineWidth: Stroke.hairline)
            Image(systemName: "exclamationmark")
                // Fixed, on purpose: see `Strip.markerDiameter`.
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(ColorRole.warning.color)
        }
        .frame(width: TimelineCanvas.Strip.markerDiameter, height: TimelineCanvas.Strip.markerDiameter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The time in the now pill: "9:50", with no AM or PM and no leading zero.
///
/// `.dateTime.hour(.defaultDigits(amPM: .omitted))` renders 21:50 as "09:50" here, which reads as
/// the morning, so the hour is built by hand. A 24-hour locale keeps its 24-hour hour.
enum NowPillText {
    static func string(for date: Date, calendar: Calendar, uses24Hour: Bool? = nil) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0
        let minute = parts.minute ?? 0
        let is24 = uses24Hour ?? Self.localeUses24Hour
        let shown = is24 ? hour : (hour + 11) % 12 + 1
        return "\(shown):\(minute < 10 ? "0" : "")\(minute)"
    }

    private static var localeUses24Hour: Bool {
        let template = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .autoupdatingCurrent) ?? ""
        return !template.contains("a")
    }
}

// MARK: - Chips

/// How much a chip can say is a function of how long its block is.
///
/// A 30-minute block is 32pt tall at this zoom, and a stacked title-over-time
/// layout needs about 41 — so the chip has to change shape rather than
/// overflow. It used to overflow: a flexible frame sizes itself to its content
/// when the content will not shrink, and the rigid frame outside it then
/// centred the oversized chip, spilling it several points into the blocks above
/// and below. Choosing a layout that fits is the fix; clipping is the guard.
enum ChipDensity {
    /// Title, with the time range beneath it.
    case full
    /// Title and time range share one line.
    case single
    /// Only the title fits.
    case titleOnly

    /// The density a chip of `height` can hold, given the measured line heights at its Dynamic
    /// Type size (`ChipLines`). The thresholds are computed, not constants:
    /// `ceil(required + hairline - 0.001)`, because a chip is drawn one hairline short of the
    /// height it is chosen from (`drawnHeight`) and must never be asked to hold more than it was
    /// given. At the default size's 20.9 and 16.1 that is 46 and 30.
    init(height: CGFloat, lines: ChipLines) {
        switch height {
        case lines.fullThreshold...:   self = .full
        case lines.singleThreshold...: self = .single
        default:                       self = .titleOnly
        }
    }

    /// At the conservative `ChipLines.standard`, for callers that have not measured. The canvas
    /// passes the measured lines at the capped size instead.
    init(height: CGFloat) {
        self.init(height: height, lines: .standard)
    }

    /// Vertical inset. 1pt rather than the spec's 2 for `titleOnly`: the measured line is 16.1pt
    /// and the shortest chip draws 19 (20 less the hairline), so 2pt either side would clip it.
    var verticalInset: CGFloat { self == .titleOnly ? 1 : Spacing.xxs }
}

/// "9:00 – 9:30 PM" — the interval style elides whatever the two ends share,
/// which is what keeps an end time affordable on a single line.
func timeRangeText(_ range: TimeRange) -> String {
    (range.start..<range.end).formatted(.interval.hour().minute())
}

private struct BlockChip: View {
    let block: Block
    /// The height the block's duration earns it. The chip must fit inside it.
    var availableHeight: CGFloat
    /// Reserved for A3a (#25): the chip can already draw a done block, but nothing passes `true`
    /// yet and no done data exists. Only the mark and the title treatment change, never the
    /// fill, border or spine (spec 7.1), so a done block cannot drift toward a meeting.
    var isDone: Bool = false
    /// What the time line and the spoken value show: the live proposed range while dragging.
    var displayRange: TimeRange
    /// The blocking meetings this block overlaps, for the spoken value.
    var overlaps: [OverlapCopy.Meeting] = []
    /// Reserve the 28 pt trailing strip for the grabber and the marker (see `TimelineCanvas.Strip`).
    var reservesStrip = false
    /// The canvas's scaled metrics, so the chip chooses its density from measured lines.
    var metrics: TimelineMetrics
    var calendar: Calendar
    var locale: Locale

    @Environment(\.categoryCatalog) private var catalog

    private var density: ChipDensity { ChipDensity(height: availableHeight, lines: metrics.lines) }

    var body: some View {
        let style = catalog.style(block.categorySlug)
        HStack(alignment: density == .full ? .top : .center, spacing: Spacing.xxs) {
            RoundedRectangle(cornerRadius: Radius.spine)
                .fill(style.spine)
                .frame(width: Stroke.spineWidth)
            ChipMarkView(mark: .forBlock(style: style, isDone: isDone), density: density, metrics: metrics)
            content
        }
        .padding(.vertical, density.verticalInset)
        .padding(.leading, Spacing.xs)
        .padding(.trailing, reservesStrip ? TimelineCanvas.Strip.width : Spacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Opaque, from the category record. The old spine-at-alpha let the hour rules show through
        // a block and meant the colour depended on what was behind it.
        .background(style.fill, in: RoundedRectangle(cornerRadius: Radius.chip))
        .overlay(RoundedRectangle(cornerRadius: Radius.chip)
            .strokeBorder(style.border, lineWidth: Stroke.hairline))
        .clipShape(RoundedRectangle(cornerRadius: Radius.chip))
        // No cap here: the canvas stops at accessibility1 once, on the call in `TodayView`.
        .accessibilityElement(children: .combine)
        .accessibilityLabel(TimelineSpeech.blockLabel(title: block.title, categoryTitle: style.title, isDone: isDone))
        // The time, what it overlaps, then the lock. The live range, so a drag speaks what it shows.
        .accessibilityValue(TimelineSpeech.blockValue(range: displayRange, overlaps: overlaps,
                                                      isEditable: block.isEditable,
                                                      calendar: calendar, locale: locale))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the block to edit it")
    }

    @ViewBuilder
    private var content: some View {
        switch density {
        case .full:
            VStack(alignment: .leading, spacing: 0) {
                // A second title line only when the time still fits beneath it.
                title(role: .chipTitle, lineLimit: metrics.lines.titleLineLimit(height: availableHeight))
                time
            }
            Spacer(minLength: 0)
        case .single:
            title(role: .chipTitle, lineLimit: 1)
            Spacer(minLength: Spacing.xxs)
            time.layoutPriority(1)
        case .titleOnly:
            title(role: .chipTitleCompact, lineLimit: 1)
            Spacer(minLength: 0)
        }
    }

    private func title(role: TypeRole, lineLimit: Int) -> some View {
        Text(block.title)
            .font(role.font)
            .lineLimit(lineLimit)
            // Done is three channels (the check, this, and the lower ink), none of them colour
            // alone. The line takes the title's colour so it does not read as a second ink.
            .foregroundStyle(isDone ? ColorRole.onFillSecondary.color : ColorRole.inkPrimary.color)
            .strikethrough(isDone, color: ColorRole.onFillSecondary.color)
    }

    private var time: some View {
        Text(timeRangeText(displayRange))
            .typeRole(.micro)
            .foregroundStyle(ColorRole.onFillSecondary.color)
    }
}

/// A commitment from another calendar. Quieter than any block by construction: no hue, no spine,
/// a dashed edge, a lock, and secondary ink. Each of those survives greyscale and colour-blind
/// viewing, which fill colour alone does not (spec 1.6).
private struct FixedEventChip: View {
    let block: Block
    var availableHeight: CGFloat
    var metrics: TimelineMetrics
    var calendar: Calendar
    var locale: Locale

    private var density: ChipDensity { ChipDensity(height: availableHeight, lines: metrics.lines) }

    var body: some View {
        HStack(alignment: density == .full ? .top : .center, spacing: Spacing.xxs) {
            ChipMarkView(mark: .lock, density: density, metrics: metrics)
            content
        }
        .padding(.vertical, density.verticalInset)
        .padding(.horizontal, Spacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Opaque neutral tokens that stay quieter than a block in both schemes. The old
        // `Color.primary` overlay made a meeting the brightest thing on screen in dark mode,
        // inverting the hierarchy: the day you planned should out-read the day that was booked
        // for you.
        .background(ColorRole.meetingFill.color, in: RoundedRectangle(cornerRadius: Radius.chip))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.chip)
                .strokeBorder(ColorRole.meetingEdge.color,
                              style: StrokeStyle(lineWidth: Stroke.hairline, dash: [3, 3]))
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.chip))
        .accessibilityElement(children: .combine)
        // "Standup, meeting" then "9:30 to 10 AM, not movable": the lock is last, as the plan reads.
        .accessibilityLabel(TimelineSpeech.meetingLabel(title: block.title))
        .accessibilityValue(TimelineSpeech.meetingValue(range: block.range, calendar: calendar, locale: locale))
    }

    @ViewBuilder
    private var content: some View {
        switch density {
        case .full:
            VStack(alignment: .leading, spacing: 0) {
                title(role: .chipTitle, lineLimit: metrics.lines.titleLineLimit(height: availableHeight))
                time
            }
            Spacer(minLength: 0)
        case .single:
            title(role: .chipTitle, lineLimit: 1)
            Spacer(minLength: Spacing.xxs)
            time.layoutPriority(1)
        case .titleOnly:
            title(role: .chipTitleCompact, lineLimit: 1)
            Spacer(minLength: 0)
        }
    }

    private func title(role: TypeRole, lineLimit: Int) -> some View {
        Text(block.title)
            .font(role.font)
            .lineLimit(lineLimit)
            .foregroundStyle(ColorRole.inkSecondary.color)
    }

    // inkSecondary, not .tertiary: inkTertiary never carries a word (3.6:1 on canvas, under the 4.5 text floor).
    private var time: some View {
        Text(timeRangeText(block.range))
            .typeRole(.micro)
            .foregroundStyle(ColorRole.inkSecondary.color)
    }
}

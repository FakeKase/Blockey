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
    let fixed: [Block]
    /// Gaps large enough to hold the armed task. Empty when nothing is armed.
    let candidateGaps: [TimeRange]
    /// Free gaps a tap can turn into a block, for VoiceOver. Empty while a task is armed (the
    /// candidate slots speak for themselves) and on a day that has passed.
    let openGaps: [TimeRange]
    let armedDuration: TimeInterval?
    let now: Date
    let snapMinutes: Int
    let calendar: Calendar

    var onSelectBlock: (Block) -> Void
    var onPlace: (Date) -> Void
    /// A tap on empty timeline, as the time under the finger. The caller decides whether that
    /// opens anything: this view knows geometry, not rules.
    var onTapFreeTime: (Date) -> Void
    var onMove: (Block, TimeRange) -> Void

    @State private var drag: DragState?

    private let hourHeight: CGFloat = 64
    private let gutterWidth: CGFloat = 52
    private let minimumBlockHeight: CGFloat = 20

    private struct DragState: Equatable {
        enum Mode { case move, resize }
        let id: String
        let mode: Mode
        var offset: CGFloat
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
                    // The zones and overlays hang off the grid, not the stack, so the header
                    // does not shift their geometry.
                    hourGrid
                        .background(alignment: .topLeading) { zones }
                        .overlay(alignment: .topLeading) { overlays }
                }
                .padding(.bottom, 150)
            }
            // Under the scroll content, so the runway below the day is a token surface too
            // rather than the system background (which is pure black in dark mode, D7).
            .background(ColorRole.timelineOut.color)
            .onAppear { scrollToNow(proxy, animated: false) }
            .onChange(of: visible) { _, _ in scrollToNow(proxy, animated: true) }
            .sensoryFeedback(.impact(weight: .light), trigger: drag?.id)
        }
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
                    Text(mark, format: .dateTime.hour())
                        .typeRole(.micro)
                        .foregroundStyle(ColorRole.inkSecondary.color)
                        .frame(width: gutterWidth - 8, alignment: .trailing)
                        .offset(y: -5)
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

    /// Whether the now pill would cover this hour's label. The pill is the more useful of the two
    /// for the quarter hour either side of an hour, and the rule next to the label stays.
    private func isUnderNowPill(_ mark: Date) -> Bool {
        visible.contains(now) && Self.pillCoversLabel(hourY: y(for: mark), nowY: y(for: now))
    }

    /// The pure rule behind `isUnderNowPill`: within 16pt of the hour (15 minutes at 64pt an hour,
    /// not the ten the comment above once said). The label hangs 5pt above its rule and is about
    /// 13pt tall, the pill is 20pt centred on the now-line, so they overlap from 18pt before the
    /// hour to 15pt after it; 16 is the symmetric value that hides the label whenever they touch.
    static func pillCoversLabel(hourY: CGFloat, nowY: CGFloat) -> Bool {
        abs(hourY - nowY) < nowPillHeight / 2 + 6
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
                .accessibilityLabel("Free slot")
                .accessibilityValue("\(PlanCopy.timeText(gap.start)) to \(PlanCopy.timeText(gap.end))")
                .accessibilityHint("Opens the new block form")
                .accessibilityAddTraits(.isButton)
                .accessibilitySortPriority(readingPriority(gap.start))
                .accessibilityAction { onTapFreeTime(gap.start) }
        }
    }

    /// Larger reads first, so earlier is larger.
    private func readingPriority(_ start: Date) -> Double {
        -start.timeIntervalSince(visible.start)
    }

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
                .accessibilityLabel("Free slot")
                .accessibilityValue(Text(gap.start, format: .dateTime.hour().minute()))
                .accessibilityAddTraits(.isButton)
                .accessibilitySortPriority(readingPriority(gap.start))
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
    private func scheduleLayer(width: CGFloat) -> some View {
        ForEach(TimelineLayout.columns(for: fixed + blocks, range: \.range), id: \.item.id) { placed in
            let item = placed.item
            let slot = columnFrame(placed: placed, width: width)

            Group {
                if item.isFixed {
                    let chipHeight = max(minimumBlockHeight, height(for: item.range))
                    FixedEventChip(block: item, availableHeight: chipHeight)
                        .frame(width: slot.width, height: drawnHeight(chipHeight), alignment: .top)
                        .clipped()
                        .offset(x: gutterWidth + slot.x, y: y(for: item.range.start))
                } else {
                    blockView(item, slot: slot)
                }
            }
            .accessibilitySortPriority(readingPriority(item.range.start))
        }
    }

    private func blockView(_ block: Block, slot: (x: CGFloat, width: CGFloat)) -> some View {
        let isDragging = drag?.id == block.id
        let moveOffset = (isDragging && drag?.mode == .move) ? (drag?.offset ?? 0) : 0
        let growth = (isDragging && drag?.mode == .resize) ? (drag?.offset ?? 0) : 0
        let chipHeight = max(minimumBlockHeight, height(for: block.range) + growth)

        return BlockChip(block: block, availableHeight: chipHeight)
            .frame(width: slot.width, height: drawnHeight(chipHeight), alignment: .top)
            // The invariant: a block never draws outside the time it occupies.
            // Content that cannot fit is cut off rather than allowed to spill
            // over its neighbours.
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                if block.isEditable { resizeGrabber(for: block) }
            }
            .shadow(color: .black.opacity(isDragging ? 0.18 : 0),
                    radius: isDragging ? 8 : 0, y: isDragging ? 4 : 0)
            .scaleEffect(isDragging ? 1.02 : 1)
            .animation(.snappy(duration: 0.18), value: isDragging)
            .offset(x: gutterWidth + slot.x, y: y(for: block.range.start) + moveOffset)
            .zIndex(isDragging ? 10 : 1)
            .onTapGesture { onSelectBlock(block) }
            // A repeating or all-day event shares one identifier across every
            // occurrence, so dragging this one would rewrite a different one.
            .gesture(moveGesture(for: block), isEnabled: block.isEditable)
    }

    /// What a chip draws, one hairline short of the time it earns.
    ///
    /// Two chips that meet at a boundary would each draw a 1pt border there and read as a 2pt rule.
    /// Stopping each chip one hairline early leaves a 1pt seam of grid between them instead, which
    /// also separates two chips of the same colour. `ChipDensity` is still chosen from the full
    /// height, so no threshold moves, and the chip's own frame (and so its hit area) is the
    /// drawn height, which is 1pt under the time it covers.
    private func drawnHeight(_ earned: CGFloat) -> CGFloat { earned - Stroke.hairline }

    private func columnFrame(placed: TimelineLayout.Placed<Block>, width: CGFloat) -> (x: CGFloat, width: CGFloat) {
        let inset: CGFloat = 4
        let usable = width - inset * 2
        let columnWidth = usable / CGFloat(placed.columnCount)
        return (inset + columnWidth * CGFloat(placed.column), columnWidth - 2)
    }

    static let nowPillHeight: CGFloat = 20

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
                        // Past accessibility1 the pill would outgrow the 52pt gutter.
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(ColorRole.onAccent.color)
                        .padding(.horizontal, Spacing.xxs)
                        .frame(height: Self.nowPillHeight)
                        .background(ColorRole.destructive.color, in: Capsule())
                        .frame(width: gutterWidth - 4, alignment: .trailing)
                    Circle()
                        .fill(ColorRole.destructive.color)
                        .frame(width: 7, height: 7)
                    Rectangle()
                        .fill(ColorRole.destructive.color)
                        .frame(height: Stroke.emphasis)
                }
                .frame(width: width, height: Self.nowPillHeight, alignment: .leading)
                .offset(x: 0, y: y(for: now) - Self.nowPillHeight / 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }

    // MARK: Gestures

    /// Long-press to pick a block up, then drag.
    ///
    /// A plain drag gesture here would fight the enclosing ScrollView: blocks
    /// can cover most of the day, so any scroll that happens to start on one
    /// would move the block instead of scrolling. Requiring a press first is
    /// what Calendar does, and it makes the two gestures unambiguous.
    private func moveGesture(for block: Block) -> some Gesture {
        LongPressGesture(minimumDuration: 0.28)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                if case .second(true, let move?) = value {
                    drag = DragState(id: block.id, mode: .move, offset: move.translation.height)
                }
            }
            .onEnded { value in
                defer { drag = nil }
                guard case .second(true, let move?) = value else { return }
                let shift = TimeInterval(move.translation.height / hourHeight * 3600)
                let moved = DaySchedule.snap(block.range.start.addingTimeInterval(shift),
                                             toMinutes: snapMinutes,
                                             calendar: calendar)
                // Unclamped, a hard drag upward pushes the block into
                // yesterday: it saves successfully and then vanishes, because
                // the timeline only ever fetches the selected day.
                let latest = visible.end.addingTimeInterval(-block.range.duration)
                let bounded = min(max(moved, visible.start), max(visible.start, latest))
                guard bounded != block.range.start else { return }
                onMove(block, TimeRange(start: bounded, duration: block.range.duration))
            }
    }

    /// The grab bar for changing a block's length. Higher priority than the
    /// move gesture underneath it, or dragging the bottom edge would slide the
    /// whole block instead of stretching it.
    private func resizeGrabber(for block: Block) -> some View {
        // Bottom-right, where Calendar puts it, which also frees the middle of the bottom edge for
        // the move gesture. Only colour and position changed here: the size, the hit area and
        // when it shows are E4's and E5's to decide. `onFillSecondary` is the one ink that clears
        // 3:1 on every category fill (the old spine-at-55-percent did not on its own fill).
        Capsule()
            .fill(ColorRole.onFillSecondary.color)
            .frame(width: 26, height: 3)
            // Deliberate exception to the spacing scale: 3 pt lifts the 3 pt bar off the block's
            // bottom edge, and neither 4 (xxs) nor 0 reads as a grabber there.
            .padding(.bottom, 3)
            .contentShape(Rectangle().inset(by: -10))
            .highPriorityGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        drag = DragState(id: block.id, mode: .resize, offset: value.translation.height)
                    }
                    .onEnded { value in
                        defer { drag = nil }
                        let change = TimeInterval(value.translation.height / hourHeight * 3600)
                        let rawEnd = block.range.end.addingTimeInterval(change)
                        let snapped = DaySchedule.snap(rawEnd, toMinutes: snapMinutes, calendar: calendar)
                        // Never let a block collapse to nothing.
                        let floor = block.range.start.addingTimeInterval(TimeInterval(snapMinutes * 60))
                        let end = min(max(snapped, floor), max(floor, visible.end))
                        guard end != block.range.end else { return }
                        onMove(block, TimeRange(start: block.range.start, end: end))
                    }
            )
            // After the gesture and the content shape, so the inset moves the grabber without
            // widening what it catches.
            .padding(.trailing, Spacing.xs)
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

    /// Thresholds are for default Dynamic Type; E4 owns scaling them.
    ///
    /// They are 47 and 30, not the spec's 44 and 28: the spec assumed line heights of 20 and 13,
    /// but UIFont measures `.subheadline` at 20.9 and `.caption2` at 16.1 (ChipLineHeightTests), so
    /// a full chip needs 45 and a single one 29, and each is drawn one hairline short of the height
    /// it is chosen from (`drawnHeight`). A chip must never be asked to hold more than it was given.
    init(height: CGFloat) {
        switch height {
        case 47...: self = .full
        case 30...: self = .single
        default:    self = .titleOnly
        }
    }

    /// The largest Dynamic Type size a chip of this density renders at.
    ///
    /// `titleOnly` is held at `large`: its line is 16.1pt at default and 29.6pt at accessibility1,
    /// and the chip is a 20pt minimum (a 15 minute block). A taller chip would sit on the block
    /// that follows it, so this density keeps its default size and the title stays whole.
    /// The others still follow the accessibility1 cap.
    var maxTypeSize: DynamicTypeSize {
        self == .titleOnly ? .large : .accessibility1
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

    @Environment(\.categoryCatalog) private var catalog

    private var density: ChipDensity { ChipDensity(height: availableHeight) }

    var body: some View {
        let style = catalog.style(block.categorySlug)
        HStack(alignment: density == .full ? .top : .center, spacing: Spacing.xxs) {
            RoundedRectangle(cornerRadius: Radius.spine)
                .fill(style.spine)
                .frame(width: Stroke.spineWidth)
            ChipMarkView(mark: .forBlock(style: style, isDone: isDone), density: density)
            content
        }
        .padding(.vertical, density.verticalInset)
        .padding(.horizontal, Spacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Opaque, from the category record. The old spine-at-alpha let the hour rules show through
        // a block and meant the colour depended on what was behind it.
        .background(style.fill, in: RoundedRectangle(cornerRadius: Radius.chip))
        .overlay(RoundedRectangle(cornerRadius: Radius.chip)
            .strokeBorder(style.border, lineWidth: Stroke.hairline))
        .clipShape(RoundedRectangle(cornerRadius: Radius.chip))
        // Past accessibility1 a subheadline outgrows even an hour-long block, and
        // a timeline of clipped titles is worse than one of slightly small
        // ones. Capped here only; every other screen scales all the way.
        .dynamicTypeSize(...density.maxTypeSize)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(block.title), \(style.title)\(isDone ? ", done" : "")")
        .accessibilityValue(timeRangeText(block.range))
    }

    @ViewBuilder
    private var content: some View {
        switch density {
        case .full:
            VStack(alignment: .leading, spacing: 0) {
                title(role: .chipTitle, lineLimit: 2)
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
        Text(timeRangeText(block.range))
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

    private var density: ChipDensity { ChipDensity(height: availableHeight) }

    var body: some View {
        HStack(alignment: density == .full ? .top : .center, spacing: Spacing.xxs) {
            ChipMarkView(mark: .lock, density: density)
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
        .dynamicTypeSize(...density.maxTypeSize)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(block.title), meeting, not movable")
        .accessibilityValue(timeRangeText(block.range))
    }

    @ViewBuilder
    private var content: some View {
        switch density {
        case .full:
            VStack(alignment: .leading, spacing: 0) {
                title(role: .chipTitle, lineLimit: 2)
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

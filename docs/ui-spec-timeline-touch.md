# UI spec: Timeline touch and flow (E5, issue #15)

Status: designer deliverable for sprint 2 story E5. Input to `frontend-engineer`, then `qa-engineer`. No app code is changed by this document.

Written 2026-12-15 against branch `sprint-2` (HEAD `871d342`). Sources: `CLAUDE.md`, `docs/sprint-2-plan.md` (section 2 decisions, E3, E4, E5, open questions 9), `docs/ui-spec-chip-anatomy.md`, `docs/ui-spec-today-chrome.md`, `docs/ui-spec-today-first.md`, `docs/ui-spec-issue-3.md`, `docs/design-tokens.md`, `docs/design-review.md` (S11), and the code in `Views/TimelineCanvas.swift`, `Views/TodayView.swift`, `Views/BlockDetailSheet.swift`, `Views/BlockComposerFields.swift`, `Views/CustomLengthPicker.swift`, `Views/TimelineLayout.swift`, `Scheduling/DaySchedule.swift`, `Scheduling/CustomLength.swift`, `Calendar/CalendarService.swift` (`update`).

**Line numbers have drifted.** The plan cites `TimelineCanvas.swift:92`, `:337-388` and `TodayView.swift:502-504`, `:277-279`. Today `TodayView.swift:502-504` is `dayChevron`, the sheet write is inside `.sheet(item: $selectedBlock)`, and `onMove` is in the `timeline` property. This spec cites symbols, as the E6 spec did.

**What I did not do.** This session had no shell, so I could not run `scripts/demo.sh` or take new screenshots. I read three screenshots from earlier sessions in the scratchpad (`e6-default-light.png`, `e3-light-ax1.png`, `e7-block-light.png`). They show the current grabber, the grabber striking the trailing time at `accessibility1`, and the stepper sheet. Everything else below is from reading the code. The simulator also cannot deliver touches, so no gesture claim in this document has been observed; section 11 lists what the owner must try on the phone.

## 0. Decisions in one screen

1. **No day swipe exists today.** Day change is the two chevrons only (`shiftDay`, `goToToday`). E5 adds it.
2. **Day swipe lives on the layers under the chips, not on the whole canvas.** A horizontal-only pan recogniser (`UIGestureRecognizerRepresentable`, iOS 18, no dependency) attached to the free-time layer, the armed slots, the meeting chips and the day header. Chips of editable blocks sit above that layer in hit-testing, so "a swipe that starts on a block does not change day" falls out of structure, with no coordinate maths. The recogniser refuses to begin on vertical velocity, so it never competes with the scroll view. Fallback if the phone disagrees: a `DragGesture` with the same decision function (section 2.4).
3. **No finger-tracking paging, no TabView.** The day changes on release, with a slide and fade (cross-fade only under Reduce Motion). TabView would need three canvases and three fetches, and `reload()` fetches only `selectedDate`.
4. **Scroll rule.** The canvas scrolls only on appear and when the day changes (plus once when a day's first load lands). Never on hour rollover, never after a write. Today opens with the now-line 24 pt below the top, set with `ScrollPosition`, not `scrollTo(id, anchor: .center)`. Other days open at the planning window start, not at the bottom of the day.
5. **Resize grabber is always drawn on an editable block of 30 minutes or more**, and sits in a reserved 28 pt trailing strip so it can never touch chip text. Hit zone is 44 pt wide and as tall as the chip allows (up to 44), inside the chip only.
6. **Block detail gets the composer's length chips** in an extracted `LengthChipRow`, above the stepper. 30 to 90 minutes is one chip tap plus Save.
7. **One overlap policy** (section 7) for drag, resize, the sheet and VoiceOver: a manual edit may overlap a fixed event (never refused for it) and the block shows a marker. No manual edit may cross midnight. Overlap with another Blockey block is not a conflict.
8. **Haptics** (section 8) all through `.sensoryFeedback`. Drag snap gets its own trigger.
9. **This story adds `Scheduling/` functions** (`DaySwipe`, `ManualEdit`, `TimelineScroll`), so the plan's rule applies: architect review before build, tests first.

## 1. What exists (verified in the code)

| Fact | Where |
|---|---|
| Day change is chevrons, the "Today" button, "Tomorrow" in the armed bar and "Try tomorrow". Each calls `shiftDay` or `goToToday`, which use `withAnimation { ... }` with no Reduce Motion check. `shiftDay` keeps the time of day of `selectedDate`. | `TodayView`: `shiftDay`, `goToToday`, `dayChevron` |
| The canvas scrolls with `scrollTo(anchorHour, anchor: .center)` on appear (no animation) and on **every** change of `visible` (0.25 s ease). | `TimelineCanvas`: `.onAppear`, `.onChange(of: visible)`, `scrollToNow` |
| `visible` changes at hour rollover, and also after any write that extends the busy range (drag, resize, sheet save, a stamp). So today the canvas also jumps after you move a block. | `TodayView.visibleRange` |
| `anchorHour` clamps now into `visible`. On a past day that lands on the last hour, so a past day opens at the bottom of the day. On a future day it lands on the first hour. | `TimelineCanvas.anchorHour` |
| `visible.start` can move earlier (an overnight or early event arrives). Rows are inserted above and the content shifts down. | `visibleRange` |
| Layers, bottom to top: `tapLayer` (whole day, tap only, gutter excluded in the closure), `gapLayer` (armed slots, `SpatialTapGesture`), `freeSlotElements` (VoiceOver only), `scheduleLayer` (meeting chips with no gesture, block chips with `onTapGesture` and a long-press-then-drag), `nowIndicator` (no hit testing). | `TimelineCanvas.overlays` |
| Block move: `LongPressGesture(minimumDuration: 0.28)` sequenced before `DragGesture(minimumDistance: 0)`, `isEnabled: block.isEditable`. Snaps with `DaySchedule.snap`, clamps to `visible`. | `moveGesture(for:)` |
| Resize: a 26 x 3 capsule, bottom-right, `highPriorityGesture(DragGesture(minimumDistance: 4))`, hit shape the capsule inset by minus 10 (about 46 x 23). Floor is one snap step (5, 10, 15 or 30 minutes, default 15). Clamps to `visible.end`. | `resizeGrabber(for:)` |
| Every editable block draws a grabber at any height. The grabber sits 3 pt above the bottom edge and trails by 8 pt. It overlaps the trailing time of a `single` chip, and strikes it at `accessibility1` (`e3-light-ax1.png`, "9:00 to 9:30 PM"). | `blockView`, `BlockChip` |
| Overlapping items already split into side-by-side columns, meetings and blocks together. | `TimelineLayout.columns` |
| Drag and resize write with no busy check and no midnight check: both go through `onMove` to `calendars.update(block, range:)`. The sheet writes through the same `update`, no check, and its stepper runs to 480 minutes, which crosses midnight from 10 PM. | `TodayView.timeline`, `BlockDetailSheet`, `CalendarService.update` |
| The drag haptic is `.sensoryFeedback(.impact(weight: .light), trigger: drag?.id)`. The id goes from nil to a value (pickup) and back to nil (drop), so it fires twice. There is no per-snap feedback. | `TimelineCanvas.body` |
| `tapFeedback` fires a light impact when a free-time tap opens the New block sheet. Place, Add my Workday and Place all have no haptic. | `TodayView` |
| The block sheet is `.presentationDetents([.medium])`, a `Form` with a title field, a Starts picker and a `Stepper("\(minutes) minutes", ... in: 5...480, step: 5)`. | `BlockDetailSheet`, `TodayView` |
| `CustomLength.maximum(availableMinutes:)` rounds **down to the free time** "so fixed events always win" and the composer disables preset chips above it. That is the right rule for the composer and the wrong one for a manual edit. | `CustomLength`, `BlockComposerFields.durationChips` |
| `BlockComposerFields` needs a `ComposerDraft`, a suggestion row and a focus binding. Its length chips are a private builder. | `BlockComposerFields` |
| The deployment target is iOS 18.0, so `ScrollPosition`, `onScrollGeometryChange`, `onGeometryChange` and `UIGestureRecognizerRepresentable` are available. | `project.pbxproj` |

## 2. Gesture map

### 2.1 Regions

| Region | What it is | Drawn by |
|---|---|---|
| G | Hour gutter, the left 52 pt | `tapLayer` |
| F | Free time: the day outside every chip and armed slot | `tapLayer` |
| A | Armed slot ("Tap to place") | `gapLayer` |
| M | Meeting chip (fixed event) | `scheduleLayer` |
| B | Block chip body, editable | `scheduleLayer` |
| R | Resize zone, inside an editable block of 30 minutes or more (section 5) | `scheduleLayer` |
| H | Day header, the title and summary block only (not the chevrons or Today button) | `dayHeader` |
| U | A block Blockey cannot edit (`isEditable` false) | `scheduleLayer` |

U behaves like M for every gesture: tap opens the sheet (as today), no pickup, no resize, day swipe allowed. It carries no marker affordance change.

### 2.2 The map

| Gesture | Start region | Does | Notes |
|---|---|---|---|
| Tap | F | `onTapFreeTime`: `FreeTimeTap.route` decides: opens New block sheet with the light impact, shows a hint banner, or ignores. Unchanged. | The gutter part of `tapLayer` ignores taps, as today. |
| Tap | A | `onPlace` with the snapped, clamped start. Unchanged. | |
| Tap | B, U | `onSelectBlock`, which does nothing while a task is armed. Unchanged. | |
| Tap | R | Same as B. The resize recogniser needs 8 pt of movement, so a tap falls through to the chip. | |
| Tap | M, G | Nothing, no banner, no haptic. Unchanged. | |
| Long press 0.28 s then drag vertically | B | Pick up and move. Live snapped time, `ManualEdit.snappedMove`. Unchanged apart from the bounds in 2.5. | Not available in U, M, R. |
| Drag vertically | R | Resize. Minimum distance 8 pt (was 4: the zone is bigger now, so a stray thumb must not resize). | Wins over the chip's long press, tap and the scroll view. |
| Swipe horizontally | G, F, A, M, U, H | Change day (section 3). | Not B, not R. |
| Scroll vertically | G, F, A, M, B, U | Scrolls the canvas. | Not R (see 2.3). |
| Swipe horizontally | B | Nothing. No feedback. | Section 2.3. |
| Swipe horizontally | R | Nothing. The resize reads vertical translation only. | A sideways start in R neither resizes nor changes day. |
| Hold on B without moving, then lift | B | Nothing. No sheet opens. | Existing: the move guard returns when the start is unchanged. |

### 2.3 Which wins on conflict

1. **Hit-testing decides the region.** The topmost view under the finger owns the touch. Chips are above `tapLayer`, so a touch that starts on an editable chip never reaches the day-swipe recogniser, and a touch that starts on free time never reaches a chip.
2. **Inside a chip: resize zone over move over tap.** The resize gesture is `highPriorityGesture`, as today. It must be: the zone sits on the chip, and without priority the long-press would take it.
3. **Vertical scroll over day swipe.** The day-swipe recogniser refuses to begin unless the initial velocity is at least 1.5 times more horizontal than vertical (`gestureRecognizerShouldBegin`). A diagonal start that is mostly vertical scrolls and never swipes. Once it has begun, it also needs the release test in 2.4, so a late vertical drift cancels the change.
4. **A swipe that starts on a block does not change day.** It also does not scroll if it is horizontal (the scroll view only pans vertically). If the user presses and holds for 0.28 s and then moves, the block is picked up. This is the plan's failure case and it holds by structure. Cost, stated honestly: a day full of editable blocks leaves only the gutter, the 4 pt column insets and the header to start a swipe from. The chevrons and the header swipe cover that; the owner should try it (section 11, check 3).
5. **A block being moved or resized owns the touch until it lifts.** Moving the finger to the screen edge does nothing: there is no edge paging and no dragging a block to another day. (Moving to another day is out of scope; the sheet only edits the time of day.)
6. **Armed state.** While a task is armed, all gestures work as above. Tap on B does nothing (existing). Day swipe still works and the armed task stays armed, which is what the "Tomorrow" button already does. The inbox sheet sits at the 112 pt armed detent, or at `.medium`, with `presentationBackgroundInteraction(.enabled(upThrough: .medium))`, so the canvas takes touches behind it. Day swipe is allowed there and no extra rule is needed. A sheet with no background interaction (block detail, New block, plan, templates, settings) blocks the canvas entirely.

### 2.4 Mechanism, and why

Options considered:

| Option | Verdict |
|---|---|
| `TabView(.page)` with three canvases | Rejected. `reload()` fetches only `selectedDate`, so adjacent days need their own fetch and state, three `TimelineCanvas` instances each own a scroll position, and a UIKit paging pan can claim a horizontal move while a block is mid-drag. Large, and the least predictable on a device. |
| One `DragGesture` on the whole canvas via `simultaneousGesture` | Rejected. It needs start-region maths (is this point inside a chip?), and a `DragGesture` cannot fail once it passes its minimum distance, so it cannot give way cleanly to the scroll view. |
| `highPriorityGesture` anywhere on the canvas | Rejected. It would steal vertical scroll and block taps. |
| Edge zones (a swipe only counts from the screen edge) | Rejected. Today is the root screen, so there is no system back swipe to avoid, and edge zones make the feature hard to find and hard to hit one-handed. |
| **Horizontal pan recogniser on the layers under the chips** | **Chosen.** `UIGestureRecognizerRepresentable` wrapping a `UIPanGestureRecognizer` whose delegate refuses to begin on a vertical start. Attached with `.gesture(...)` to: `tapLayer`, each armed slot in `gapLayer`, each meeting or uneditable chip, and the title and summary block of the day header. |

The decision after the pan ends is one pure function so both the recogniser and the fallback use it:

`DaySwipe.resolve(dx: Double, dy: Double, velocityX: Double, isRightToLeft: Bool) -> Int?` (`+1` next day, `-1` previous day, nil for no change):

- Needs `abs(dx) >= 2 * abs(dy)`.
- And either `abs(dx) >= 64` pt, or `abs(dx) >= 32` pt with `abs(velocityX) >= 600` pt/s.
- Finger moving left (`dx < 0`) is `+1` in a left-to-right layout. Flipped for right-to-left.
- Begin test (`shouldBegin`): `abs(velocity.x) >= 1.5 * abs(velocity.y)`.

**Fallback** if the phone shows the recogniser fighting the scroll view or not receiving touches on `Color.clear`: replace it with `DragGesture(minimumDistance: 24)` on the same layers, with `.onEnded` calling `DaySwipe.resolve` using `value.translation` and `value.velocity` equivalents (`predictedEndTranslation.width - translation.width` scaled, or drop the flick clause and require 64 pt). The layers and the decision do not change. Neither option can be verified in the simulator (section 11).

### 2.5 Bounds shared by move and resize

Replace the clamps in `moveGesture` and `resizeGrabber` with `ManualEdit` (section 7.3). The bound is the **calendar day** intersected with `visible`, not `visible` alone. Today a drag cannot reach yesterday only by luck, because `visible.start` is usually the window start; an overnight event moves `visible.start` before midnight and a hard drag up would then save a block into yesterday, where it vanishes.

While moving or resizing, the chip draws the **live proposed time** in its time line (`timeRangeText` of the proposed range), so the user sees where it will land. This needs the proposed range in `DragState` (it is also the haptic trigger in section 8). If the build runs over, this is cut first.

## 3. Day swipe

### 3.1 Flow

1. User swipes horizontally on G, F, A, M, U or H. Release passes `DaySwipe.resolve`.
2. `TodayView.changeDay(by:)` (new; `shiftDay` and `goToToday` become thin callers) sets `selectedDate` to `DaySwipe.targetDate(from:by:calendar:)`, calls `reload()` in the same step, and records `dayDirection` (`+1`, `-1`).
3. The canvas is keyed `.id(calendar.startOfDay(for: selectedDate))`. A new day makes a new canvas, so its scroll position, drag state and `.onAppear` start clean. This is how "scroll on date change" is implemented (section 4).
4. The new canvas enters, the old one leaves, with the transition in 3.3.
5. The header, summary, action area and past-day bar update with state as they do now. They are not part of the transition.

`reload()` runs in `changeDay`, not only in `.onChange(of: selectedDate)`, so the new canvas is created with the new day's contents and does not flash the old day's blocks for a frame. Keep the `onChange` for other writers of `selectedDate` (demo day offset) and make `reload()` cheap to call twice, or guard it. If a one-frame flash still shows on the phone, drop the slide and use opacity only for everyone.

### 3.2 Target date, DST, other calendars

`DaySwipe.targetDate(from selected: Date, by delta: Int, calendar: Calendar) -> Date` returns `calendar.startOfDay(for: calendar.date(byAdding: .day, value: delta, to: selected)!)`, written without a force unwrap (return `selected` if the calendar returns nil). It always lands on a start of day, so two requests for the same day compare equal and `.id` is stable.

- Spring forward (a 23 hour day) and fall back (a 25 hour day): `date(byAdding: .day)` counts calendar days, so Sunday plus one is Monday. Adding 24 hours would be wrong on both, so never do that.
- The owner's Mac and possibly friends' phones use a Buddhist calendar (`CLAUDE.md` gotchas): the function takes the calendar and never assumes Gregorian.
- The day itself: the window uses `DaySchedule.timeOfDay`, which is already DST-safe. `hourMarks` steps 3600 s from the floored start, so a 23 hour day draws 23 rows (no 2 AM row on 2027-03-14 in New York) and a 25 hour day draws 25 (two 1 AM rows on 2027-11-07). Both 1 AM rows read "1 AM". That is accepted and unchanged; QA looks at it once. `ForEach` ids are `Date`, so the duplicate label does not collide.

### 3.3 Transition and Reduce Motion

| Setting | Animation |
|---|---|
| Default | `withAnimation(.easeInOut(duration: 0.25))`. New canvas `.move(edge: .trailing)` combined with `.opacity` for next day (`.leading` for previous). Old canvas leaves with `.move(edge: <opposite>)` combined with `.opacity`. |
| Reduce Motion | `withAnimation(.easeInOut(duration: 0.15))` with `.opacity` only, both directions. A cross-fade, no travel. |

The chevrons, the Today button, "Tomorrow" and "Try tomorrow" all go through `changeDay`, so they get the same transition and the same Reduce Motion rule. Today they animate with the default `withAnimation` and never check Reduce Motion; that is a fix, not an addition. `TodayView` already reads `accessibilityReduceMotion`.

### 3.4 Past days, the past-day bar

Swiping onto a past day changes nothing else in the rule set: `isPastDay` is derived from `selectedDate`, so `pastDayBar` ("This day has passed." with "Back to today") replaces the plannable bar in the action area. Taps on free time on a past day still route to `.hint` or `.ignore` through `FreeTimeTap`. The action area changes height; the canvas scroll target (section 4) is measured from the top of the scroll view and does not depend on it.

Swiping to a past day is never refused and has no bound. There is no limit on how far forward or back a user can go.

### 3.5 VoiceOver and other non-touch ways to change day

A single-finger swipe is not available with VoiceOver on, so the touch swipe is invisible to those users. They get:

1. **The chevrons**, unchanged: "Previous day" and "Next day", plus "Today" when the day is not today. They are in the header, ahead of the timeline in reading order.
2. **One adjustable element in the header.** Combine the day title and summary into a single accessibility element (at accessibility sizes, where the chevrons share the title's row, make the title text that element and let the summary read as its own text). Label "Day". Value: the full date and summary, for example "Tuesday 16 December, 3 blocks, 4h free". Hint "Swipe up for the next day, down for the previous day". `accessibilityAdjustableAction`: increment is `+1`, decrement is `-1`. Add `accessibilityAction(named: "Today")` when the day is not today. This is the primary route; an adjustable action belongs on one element, so it is on the header element and not on the timeline container.
3. **Three-finger swipe left and right** (VoiceOver's scroll gesture): attach `.accessibilityScrollAction` to a wrapper around the `ScrollView` and handle only `.leading` and `.trailing` (next and previous in a left-to-right layout), returning without effect for `.top` and `.bottom`. The inner scroll view should still answer vertical three-finger scrolls first. This is unverified (section 11); the adjustable header and the chevrons are the guaranteed routes, so if the three-finger action misbehaves, drop it.
4. **No per-chip Previous day and Next day actions.** E4 owns the block action rotor (move and length) and a second pair on every chip would crowd it.

After any day change while VoiceOver is running, post `AccessibilityNotification.Announcement` with the full date and summary ("Tuesday 16 December. 3 blocks, 4h free."; use `summaryLine` with " · " read as a comma). The adjustable element speaks its new value by itself, so post the announcement only for the chevrons, Today, Tomorrow and Try tomorrow paths.

## 4. Scroll rule

### 4.1 When the canvas scrolls

| Event | Scrolls? |
|---|---|
| The canvas appears (first launch, return from background does not recreate it) | Yes, no animation. |
| The day changes (a new `.id`, so the new canvas appears) | Yes, no animation: the position is set before the first frame of the new canvas. The slide in 3.3 is the only motion. |
| A day's first load lands after the canvas appeared (the cold launch case: contents arrive in `.task` after `onAppear`) | Yes, once, no animation. Implemented as `scrollKey = (dayStart, hasLoaded)`, where `hasLoaded` flips false to true once per launch. |
| The hour rolls over, so `visible.end` grows | **No.** |
| A write (drag, resize, sheet save, stamp, Place all) | **No.** |
| The calendar changes underneath (`calendars.revision`) | **No.** |
| The user taps Today while on today | No. Nothing moves; the chevron and Today button do not exist for today. |

Remove `.onChange(of: visible)`. Nothing in this table animates a scroll, so Reduce Motion has nothing to replace in the scroll itself.

### 4.2 Where it scrolls to

`TimelineScroll.anchorTime(isToday:now:window:visible:firstItemStart:) -> Date`, pure, in `Scheduling/`:

| Case | Anchor time |
|---|---|
| Today, and a state notice is showing in the canvas header (`header != nil`, accessibility sizes only) | The top of the content (offset 0), so the notice is not scrolled away. These are the "no calendar" and "unusable window" states, where there is nothing to scroll to anyway. |
| Today, `now >= window.start` | `now` |
| Today, `now < window.start` | `window.start` |
| Any other day (future or past) | The earlier of `window.start` and the first item's start, never before `visible.start`. |

So a past day no longer opens at its last hour, and a future day opens at the top of its window. The planning window start is the earlier of the two for a day with an early meeting, so nothing planned is hidden above the fold.

### 4.3 How it scrolls

Use `ScrollPosition` and `.scrollPosition($position)` on the `ScrollView`, and `position.scrollTo(y:)`. `scrollTo(hourRowID, anchor: .center)` cannot hit an arbitrary y, and its result depends on how tall the viewport is, which is why Today opened somewhere other than at now.

For today with an anchor time `t`:

`targetY = headerHeight + y(for: t) + topInset - 24`, clamped to `0 ... maxOffset`

- `24` is the distance from the top of the scroll view to the now-line. The pill is 20 pt tall and centred on the line, so its top is 14 pt below the top edge: the half-pill (10) plus 4 pt of margin. This is the carry from the E6 review, where the pill was clipped under the header at accessibility sizes.
- `topInset` is a new `Spacing.sm` (12) of padding above the hour grid, added **outside** the grid's zone and overlay modifiers so the geometry (`y(for:)`, `date(atY:)`) does not move. It gives the first hour's label (offset up 5) and a pill for a `now` within 10 pt of the top room to draw. Without it, a pill at 9:00 is clipped by the top of the content.
- `headerHeight` is the height of the canvas `header` (the accessibility-size state notices live inside the scroll content). Measure it with `onGeometryChange`. It is 0 when there is no header. When it is non-zero the rule in 4.2 already sends today to the top, so in practice the term matters only for other days opening below a notice. It stays in the formula so the maths is right if that changes.
- When `now` is within 24 pt of the top of the content (the first hour of the day), the clamp to 0 applies and the now-line sits closer than 24 pt from the top. That is correct, and the `topInset` keeps the pill whole.
- For other days: `targetY = headerHeight + y(for: anchor) + topInset - Spacing.xs`.

The viewport's top edge is under the day header (`safeAreaInset(.top)`), so QA measures "24 pt" from the header's bottom hairline, not from the screen top. I could not confirm whether `ScrollPosition`'s `y` is measured from the inset-adjusted top or the raw content origin. The engineer verifies with a screenshot at default size and at `accessibility1` with `BLOCKEY_NOW=10:20`, `15:30` and `21:00` (the demo pins `now`, so the resting position is observable in the simulator), and adjusts by one constant if it is off. Acceptance: the now-line is 24 pt, give or take 2, below the header's bottom edge, and the pill is fully visible in all three.

### 4.4 When the user has scrolled away

- The hour rolls over: nothing moves. The now-line travels and `visible.end` may append a row at the bottom. A row appended at the bottom cannot shift content the user is looking at.
- `visible.start` moves earlier (an early event arrives, or a write extends the range upward): rows appear above and the content would shift down. Hold the time at the top of the screen instead. Track the offset with `onScrollGeometryChange` and, on `onChange(of: visible.start)`, call `position.scrollTo(y: currentOffset + hoursAdded * hourHeight)`, where `hoursAdded = oldStart.timeIntervalSince(newStart) / 3600`. Pure helper `TimelineScroll.compensation(oldStart:newStart:hourHeight:)`. When `visible.start` moves later, subtract. A new canvas (day change) is never compensated, it is positioned fresh.
- There is no "Now" button in sprint 2 (open question 6).

### 4.5 "Today always opens near 11 AM"

This is from the brief and I could not find a source for it in the repo or the plan, and I could not reproduce it without a shell. What the code does: it scrolls to the floored hour row of `now` with `anchor: .center`. With a viewport about 8 to 9 hours tall that puts now in the middle, and when the day's window starts at 9 AM and the content cannot scroll above its top, a morning `now` shows 9 AM at the top whatever the exact time is. It also fires before the first load, so a later content change can move it. Those are the likely causes, not a confirmed one. The deterministic offset in 4.3, the `hasLoaded` second pass in 4.1, and the three pinned-now screenshots in 4.3 are the test. If Today still opens near 11 AM at 15:30, the cause is something else and the engineer should report it.

## 5. Resize grabber

### 5.1 When it shows

- Drawn on every **editable block whose duration is 30 minutes or longer**, always, not only when selected. There is no canvas selection (E3 note), and adding one costs a tap on a surface where a tap already opens the sheet.
- Not drawn on a block under 30 minutes (the `titleOnly` density), and those blocks have no resize gesture. This is E4's rule ("blocks shorter than 30 minutes have no resize gesture") and keeps the grabber from covering a 20 pt chip. They are lengthened from the sheet or by the VoiceOver action.
- Not drawn on meetings or uneditable blocks.
- Decided from the **stored** duration, not the live one, so the chip does not gain or lose its trailing strip mid-gesture. A block resized below 30 minutes loses its grabber when the write lands.
- Resize floor: `max(snapMinutes, 15)` minutes. A 30-minute block can shrink to 15.
- While the block is being moved, the grabber fades out (opacity 0, no animation under Reduce Motion). While it is being resized it stays.

### 5.2 Position: a reserved trailing strip

The text collision happens because the grabber is drawn over the chip. The fix is layout, not a nudge: an editable block of 30 minutes or more reserves a **28 pt trailing strip** inside the chip (4 pt gap, 20 pt grabber, 4 pt edge). Title and time lay out in the width left of it, so they cannot meet the grabber at any Dynamic Type size, in any density, in any column width.

| Property | Value |
|---|---|
| Strip | Trailing 28 pt of the chip. The chip's own trailing padding of 8 pt is replaced by this strip for these blocks. Other chips keep 8. |
| Grabber | Capsule 20 x 3 pt, `onFillSecondary` (kept from E3, the one ink that clears 3:1 on every fill), centred in the strip horizontally, 4 pt (`Spacing.xxs`) above the chip's bottom edge. The old 3 pt exception goes. |
| Ordering | Overlap marker (section 7.2) sits at the top of the same strip, so the strip holds both. A chip that overlaps a meeting but is under 30 minutes reserves the strip for the marker alone. |
| Fits | `single` chip drawn 31 pt tall: marker disc at 4 to 20, grabber at 24 to 27, no collision with each other or with text. `full`: plenty. |

Cost, stated: titles and times in these chips lose 20 pt of width. In a two-column cluster (about 165 pt per column) the title still gets about 100 pt at default size. That is the price of never striking through a time. QA checks the narrowest case: three columns, `single`, `accessibility1`.

### 5.3 Hit zone

The grabber is drawn at 20 x 3, but the target is a transparent rectangle, not the capsule.

- **Width 44 pt**, flush to the chip's trailing edge, so it covers the strip plus 16 pt to its left.
- **Height `min(44, drawnHeight / 2)`**, flush to the bottom edge, **inside the chip only**.
- It never extends below the chip. A zone that did would sit over the next chip, which has its own long press, and over the 1 pt seam between abutting chips.

| Block length | Drawn chip height | Zone (w x h) |
|---|---|---|
| 30 min | 31 | 44 x 15.5 |
| 45 min | 47 | 44 x 23.5 |
| 60 min | 63 | 44 x 31.5 |
| 90 min or more | 95+ | 44 x 44 |

This misses E4's 44 x 44 for blocks under about 88 minutes. It cannot be met there without covering the chip's upper half (the move and tap area) or the neighbour below. It is the honest minimum, and for those blocks there are two other ways to change length that meet 44: the sheet chips (section 6) and the VoiceOver actions. The owner tests the 30 and 45 minute zones with a thumb (section 11, check 6).

### 5.4 Interaction with drag and scroll

- Resize is `highPriorityGesture(DragGesture(minimumDistance: 8))` on the zone, vertical translation only. It starts on the first vertical movement of 8 pt; the scroll view does not scroll in that touch, which is a small, deliberate dead area at the bottom-right of long blocks.
- A touch that starts in the zone and does not move 8 pt is a tap: it opens the sheet.
- Resize and move cannot both be active. Both set the single `drag` state; resize starts only when no move is in progress.
- During resize the chip grows or shrinks live (as today) with the lift shadow, and the time line shows the proposed end (section 2.5). Snap ticks fire per section 8.
- The release uses `ManualEdit.snappedResize` (section 7.3).

## 6. Block detail: length

### 6.1 Flow

1. Tap a block, the sheet opens at `.medium`.
2. Tap a length chip (for example "1.5h"). The stepper label and the chip selection update together. One tap.
3. Tap Save. Two taps from 30 to 90 minutes, **counting Save**. The sheet is not auto-saved, as today.
4. For an odd length: Custom, then the wheel, then Done, then Save. The wheel is the existing `CustomLengthPicker`, unchanged.

### 6.2 Component: `LengthChipRow`

Extract the duration chips from `BlockComposerFields` into `Views/LengthChipRow.swift`. The composer is unchanged in look and behaviour and now calls it; the sheet calls it too. It takes no draft, suggestions or focus.

```
LengthChipRow(minutes: Binding<Int>,        // current length
              maxMinutes: Int?,             // chips above this are disabled; nil for no limit
              disabledHint: String,         // spoken on a disabled chip
              minHeight: CGFloat)           // 44 in the sheet
```

- Chips: `ComposerDraft.presetDurations` (15, 30, 45, 60, 90, 120), then Custom. Labels from `SuggestionChipText.duration` (so 90 reads "1.5h"). A length that is not a preset shows on the Custom chip via `CustomLength.label`, as in the composer.
- Selected chip: ring plus check mark, `controlFill`, `inkPrimary` text (design-tokens 4.4). Unselected: `controlFill`. Disabled: 30 percent opacity, `.disabled(true)`.
- Custom opens `CustomLengthPicker(current:availableMinutes:onDone:)`, where `availableMinutes` is the sheet's `maxMinutes` (see 6.3).
- Horizontal scroll, `padding(.horizontal, 1)`, same as the composer.

The composer passes `maxMinutes: availableMinutes` and `disabledHint: "Not enough free time"` (what it says today). The sheet passes the number below and `"Runs past midnight"`.

### 6.3 The limit is the end of the day, not the free time

The composer's `availableMinutes` is the free time at the start, so fixed events win. **Do not pass free time to the sheet.** A manual edit may overlap a meeting (plan section 2, 2026-12-14), and disabling chips because a meeting is in the way would make the sheet stricter than drag, which the acceptance forbids.

The sheet's limit is `ManualEdit.maxMinutes(start:calendar:)`: whole minutes from `start` to the next midnight, as `calendar.startOfDay(for: start)` plus one calendar day, so a 23 or 25 hour day is right. It is also capped at 480, the existing stepper ceiling and `CustomLength.inboxMaximum`, so chips, stepper and wheel agree. Rounded down to 5. Pass `min(480, roomToMidnight)` as `availableMinutes` to `CustomLengthPicker`. Reuse of `CustomLength.maximum` and `.options` is then correct: they receive a room, not free time.

### 6.4 Layout, default size

The first section of the sheet's `Form`, top to bottom:

1. Title field (unchanged).
2. Starts (unchanged).
3. **Length chips** (new): one row, no heading (the stepper row below carries the word "minutes"), `listRowInsets` 16 leading, 4 top and bottom, 0 trailing so chips scroll to the edge. VoiceOver reads the row as a group labelled "Length".
4. Stepper (kept): "90 minutes", step 5, range `5 ... maxMinutes`. It is the fine control and the exact readout.
5. **Notice row** (conditional): overlap or past-midnight, section 6.6.

Detents: `[.medium, .large]`, opens at `.medium`. The `Form` scrolls, so Save in the toolbar is always reachable. At the default size Category and the two action rows fall below the medium fold; that is acceptable because they were already near it.

### 6.5 Layout, accessibility sizes

- Detents `[.large]` only at `accessibilitySize` (the same rule as `CustomLengthPicker`).
- Chips keep their horizontal scroll with a 44 pt minimum height; nothing is capped. The stepper label wraps. The notice row wraps with no line limit.
- The sheet scales fully; the `accessibility1` cap is for the canvas only (`design-tokens.md` section 1).

### 6.6 Notice row and errors

| Situation | Row | Save | Chips and stepper |
|---|---|---|---|
| No overlap, ends before midnight | none | enabled | all enabled up to `maxMinutes` |
| Overlaps one meeting | `exclamationmark.triangle.fill` in `warning`, text in `supporting` role: **"Overlaps Design review, 11:00 AM to 12:00 PM."** | enabled | unchanged, never disabled for overlap |
| Overlaps two | **"Overlaps Design review and 1:1 with Sam."** | enabled | unchanged |
| Overlaps three or more | **"Overlaps Design review and 2 more meetings."** | enabled | unchanged |
| A meeting with no title | name it **"a meeting"** | enabled | unchanged |
| Start moved so that the current length now crosses midnight | `exclamationmark.circle.fill` in `destructive`, text: **"Ends after midnight. Choose a shorter length or an earlier start."** | **disabled** | chips over `maxMinutes` disabled with hint "Runs past midnight"; stepper clamps at `maxMinutes` |
| Length is picked at the limit | no row | enabled | chips above `maxMinutes` disabled |

The overlap row reads live from `minutes` and `start`, so changing either updates it. It never blocks Save. The text states a fact and carries no blame. No row for "ends after your planned day": that is allowed everywhere (drag allows it today) and the out-of-window shade already shows it.

Nothing is ever clamped silently: the sheet does not rewrite the user's length when the start moves. It says so and disables Save until it is fixed. A start that cannot be changed to fit shows the error row and the user fixes one of the two.

### 6.7 Data the sheet needs

`BlockDetailSheet` gains `fixed: [Block]` (the day's meetings, from `contents.fixed`, the same list the timeline draws, so the sheet and the marker always agree), and `calendar: Calendar`. `TodayView` passes both in `.sheet(item: $selectedBlock)`. `onSave` and the write path are unchanged.

## 7. One overlap policy, and the marker

### 7.1 The policy

One rule for drag move, drag resize, the sheet (start and length) and the E4 VoiceOver actions. All four call the same `ManualEdit` functions.

1. **A manual edit may overlap a fixed event.** It is never refused for that. (Plan section 2, 2026-12-14, open question 9.)
2. **A manual edit may not leave the calendar day.** The range is clamped to the day for drag and resize (start of day to the next start of day, intersected with `visible`) and the sheet refuses (section 6.6). A block that crosses midnight saves, and then vanishes, because the timeline only fetches the selected day.
3. **Overlap means a real intersection.** `a.start < b.end && b.start < a.end`. A block that ends exactly when a meeting starts does not overlap it.
4. **Only fixed events count.** The input is `contents.fixed`: the timed events from calendars that are not hidden, as drawn. All-day events are not on the timeline and do not count. Overlapping another Blockey block is not a conflict: blocks already sit side by side in columns and the user did that on purpose.
5. **The marker is derived, never stored.** It is computed from the block's range and the current `fixed` list on every draw. Delete the meeting and the marker goes; no flag is written to the calendar or to the token.
6. **Automatic placement is unchanged.** Stamp, Fill day, Place all and the free-time tap still never overlap a fixed event. This policy is about edits only.
7. **No message in the timeline.** The marker is the message. No banner and no Undo for a drag or resize (none exists for them today). The sheet shows its row (6.6), VoiceOver speaks it (7.4), and the drop gives a warning haptic (section 8).

### 7.2 What a block overlapping a meeting looks like

The timeline already splits an overlapping block and meeting into columns (`TimelineLayout.columns`). That is the first signal. The marker is the second, and does not rely on colour.

| Property | Value |
|---|---|
| Shape | A 16 pt disc with a bold "!" |
| Disc | Fill `canvas`, 1 pt ring in `warning` |
| Mark | `Image(systemName: "exclamationmark")`, fixed 10 pt bold, `warning`. A fixed size is a deliberate exception, like the 7 pt now-dot: the chip is capped and a scaled "!" would outgrow a 16 pt disc. |
| Position | Top of the trailing strip (section 5.2), 4 pt below the chip top, centred on the strip. In a chip drawn under 24 pt tall it is vertically centred. |
| Not in | The leading glyph slot: that mark slot is reserved for the A3a "done" state (`ui-spec-chip-anatomy.md` 7.3). |
| Not | `destructive`. It is reserved for the now-line and errors, and an overlap you chose is neither. |
| Contrast | The "!" and ring sit on the `canvas` disc, so the pair is `warning` on `canvas`: about 5.1:1 light (`#A85200` on `#FAF8F5`) and about 9:1 dark (`#FFB340` on `#1C1C1E`). Hand-computed, tolerance about 0.05, to be confirmed by the contrast test (same method as the token doc). The disc is why the marker does not depend on which category fill it lands on. |
| Meeting chip | Unchanged. The marker is on the block only, because the block is the thing the user changed. |
| States | Appears and disappears live while dragging or resizing. `transition(.opacity)` over 0.15 s; none under Reduce Motion. |

### 7.3 The pure functions (`Scheduling/ManualEdit.swift`)

All take a `Calendar` and no view types.

- `dayBounds(visible: TimeRange, day: Date, calendar:) -> TimeRange`: start of `day` to the next start of day, intersected with `visible`.
- `snappedMove(original: TimeRange, translation: TimeInterval, snapMinutes: Int, bounds: TimeRange, calendar:) -> TimeRange`: shift, `DaySchedule.snap`, clamp into `bounds`, keep duration. Same order as today (snap, then clamp).
- `snappedResize(original: TimeRange, translation: TimeInterval, snapMinutes: Int, bounds: TimeRange, calendar:) -> TimeRange`: moves the end, snaps, clamps to `original.start + max(snapMinutes, 15) minutes ... bounds.end`.
- `canResize(duration: TimeInterval) -> Bool`: `duration >= 30 * 60`.
- `maxMinutes(start: Date, calendar:) -> Int`: whole minutes to the next midnight, capped at 480, rounded down to 5.
- `conflicts<T>(_ range: TimeRange, with items: [T], range: (T) -> TimeRange) -> [T]`: the fixed items intersecting `range`, in start order. Generic over the item, like `TimelineLayout.columns`, so the view passes `Block` and gets titles back without `Scheduling/` knowing about `Block`.

### 7.4 Accessibility of the marker

A block's spoken value is `timeRangeText(range)` today. When it overlaps, append: **", overlaps Design review"** (or ", overlaps Design review and 1 more"). E4's VoiceOver actions (move 15 minutes earlier or later, longer or shorter) speak the new time and then the same suffix, so a move that overlaps says so and is not refused. If a move would cross midnight it is refused and the reason is spoken: **"Can't move past midnight."** / **"Can't make it longer. It would end after midnight."**

## 8. Haptics and Reduce Motion

All via `.sensoryFeedback`. No `UIImpactFeedbackGenerator`. Reduce Motion does not govern haptics.

| Event | Feedback | Trigger |
|---|---|---|
| Free-time tap opens the New block sheet | `.impact(weight: .light)` (existing) | `tapFeedback` counter, unchanged |
| Block picked up (long press succeeds) | `.impact(weight: .light)` (existing) | `drag?.id` goes from nil to a value |
| **Drag snap** (move or resize crosses to a new snapped time) | `.selection` | the snapped proposed start (move) or end (resize) in `DragState`. Needs new state. Use the closure form so it fires only when both old and new are non-nil and differ: `{ old, new in (old != nil && new != nil && old != new) ? .selection : nil }`. A bare `.selection` on the optional would also fire on pickup and drop. |
| Drop (finger lifts, edit committed) | `.impact(weight: .light)` (existing, fires when `drag?.id` goes to nil), or **`.warning`** when the dropped range overlaps a fixed event | same trigger, closure form chooses by `ManualEdit.conflicts` on the committed range |
| Place a task (armed slot tapped, write succeeded) | `.success` | `PlanFeedback` counter |
| Add my Workday written (both the direct stamp and the plan sheet's `onWritten`) | `.success`, or `.warning` if the banner is a warning (some rows went to the inbox) | `PlanFeedback` |
| Place all (`fillDay`) | `.success`, or `.warning` if the message is a warning | `PlanFeedback` |
| Any of the above fails (the banner shows an error) | `.error` | `PlanFeedback` |
| Sheet Save that overlaps a meeting | `.warning` | `PlanFeedback`, after dismissal |

`PlanFeedback` is `struct PlanFeedback: Equatable { var id: Int; var kind: Kind }` held in `TodayView` state. Bump `id` on each outcome so the same outcome twice in a row fires twice. One modifier: `.sensoryFeedback(trigger: planFeedback) { _, new in new.kind.feedback }`. The kind comes from the `PlanMessage` already returned (`isWarning`), so no new classification. A background `reload()` after a calendar change never sets it.

**Reduce Motion rules, every animation this story adds or touches:**

| Animation | Default | Reduce Motion |
|---|---|---|
| Day change | 0.25 s slide and fade (3.3) | 0.15 s cross-fade |
| Scroll to now, scroll compensation | none, ever | none |
| Drag lift (scale 1.02, shadow), existing `.animation(.snappy(duration: 0.18), value: isDragging)` | as today | no animation; the lift still applies, instantly |
| Overlap marker appearing | 0.15 s opacity | none |
| Sheet notice row appearing | 0.15 s opacity | none |
| Grabber fading while its block moves | 0.1 s opacity | none |

## 9. Impact table

| File | Change | Size |
|---|---|---|
| `Views/TimelineCanvas.swift` | Remove `.onChange(of: visible)` scroll. `ScrollPosition`, scroll offset tracking, header height, `topInset`. Day swipe on `tapLayer`, armed slots, meeting chips. New `DragState` (proposed range, snap). Trailing strip, grabber relocation, 44 pt zone, marker, live time. Use `ManualEdit`. Haptic closures. Takes `scrollKey`, `fixed` already present. | L |
| `Views/TodayView.swift` | `changeDay`, `dayDirection`, `.id(dayStart)` and transition, Reduce Motion, `shiftDay` and `goToToday` as callers, header swipe, adjustable header element, VoiceOver announcement, `PlanFeedback` and its triggers, pass `fixed` and `calendar` to the sheet, the sheet's detents | M |
| `Views/BlockDetailSheet.swift` | `LengthChipRow`, stepper range, notice row, Save disabled rule, detents | M |
| `Views/LengthChipRow.swift` (new) | Extracted from the composer | S |
| `Views/BlockComposerFields.swift` | Replace the private `durationChips` and `customChip` with `LengthChipRow`; no visible change | S |
| `Views/DaySwipeGesture.swift` (new) | `UIGestureRecognizerRepresentable` horizontal pan, plus the `DragGesture` fallback behind a flag | S |
| `Scheduling/DaySwipe.swift` (new) | `resolve`, `targetDate` | S |
| `Scheduling/ManualEdit.swift` (new) | Section 7.3 | M |
| `Scheduling/TimelineScroll.swift` (new) | `anchorTime`, `compensation` | S |
| `Views/OverlapCopy.swift` or `PlanCopy` (extend) | The row strings in 6.6 and the spoken suffix in 7.4 | S |
| `BlockeyTests/` | Section 10 | M |
| `docs/design-tokens.md` | One line each for the 28 pt strip and the marker disc, so the exceptions are written down | S |

Honest size: the plan says M at 2.5 owner hours. The work above is closer to L. If it must stay M, cut in this order: live proposed time on the chip (2.5), the header swipe, the three-finger VoiceOver action, the fade of the grabber while moving. Do not cut the scroll rule (it is one of the cheapest fixes in the app), the haptics, the overlap marker and midnight bound, the grabber strip, or the sheet's chips.

**Architect review before build:** yes. This story adds `Scheduling/` functions (`DaySwipe`, `ManualEdit`, `TimelineScroll`), which is the plan's trigger. Ask in particular whether the midnight bound belongs in `CalendarService.update` as a second line of defence, and whether `ManualEdit.conflicts` should live beside `DaySchedule.gaps`.

## 10. Test plan

Tests first for everything in `Scheduling/`. Swift Testing. Build dates with `Calendar.current` or an explicit calendar and time zone, never by hand (project convention).

**`DaySwipe`**
- `resolve`: 80 pt left with `dy` 10 is `+1`; 80 pt right is `-1`; 50 pt with `velocityX` 700 is a change; 50 pt with `velocityX` 300 is nil; 70 pt with `dy` 50 is nil (not horizontal enough); 20 pt is nil; right-to-left flips the sign.
- `targetDate`, calendar `America/New_York`: Saturday 2027-03-13 plus 1 is the start of Sunday 2027-03-14 (a 23 hour day); Sunday 2027-03-14 plus 1 is the start of Monday 2027-03-15; Saturday 2027-11-06 plus 1 is Sunday 2027-11-07 (25 hours) and the next is Monday 2027-11-08. Each result equals `startOfDay`. Also `Europe/London` 2027-03-28 and 2027-10-31, and a Buddhist-calendar instance for an ordinary day.
- A selected date with a late time of day (23:30) plus 1 lands on the start of the next day, not on 23:30.

**`ManualEdit`**
- `snappedMove`: snaps to the grid for 5, 10, 15 and 30; clamps at the day start and end; a block cannot enter the previous day even when `visible.start` is before midnight; duration is preserved.
- `snappedResize`: floor is `max(snap, 15)` (snap 30 gives 30); clamps at `bounds.end`; never crosses midnight; snaps the end.
- `canResize`: 29 minutes false, 30 true.
- `maxMinutes`: from 10:00 on 2027-03-14 New York is 780 (a 23 hour day, 13 hours left), from 10:00 on 2027-11-07 is 900 capped to 480; from 22:00 on an ordinary day is 120; from 23:58 is 0 (nothing fits).
- `conflicts`: touching ranges do not overlap; nested, partial and spanning ranges do; two meetings are returned in start order; no meetings is empty.

**`TimelineScroll`**
- `anchorTime`: today after the window start is `now`; today before the window start is `window.start`; a past day and a future day are the window start; a day with a meeting before the window start is that meeting's start; today with a notice showing is the top; never before `visible.start`.
- `compensation`: `visible.start` moving two hours earlier at 64 pt per hour is 128; moving later is negative; unchanged is 0; across a DST day uses elapsed seconds, so a 23 hour day is consistent with its 23 rows.

**Copy**
- The row strings for one, two, three and four meetings, an untitled meeting, and the spoken suffix.

**Not testable here, for `qa-engineer` to walk in the simulator:**
- Section 4 resting positions with `BLOCKEY_NOW=10:20`, `15:30`, `21:00`, at default and `accessibility1`, light and dark. Measure the now-line at 24 pt (give or take 2) and the pill whole.
- A past day (`-blockeyDayOffset -1`) opens at its window start, not its bottom.
- The grabber and the trailing time at default and `accessibility1` on a `single` block: no overlap in any column count.
- The overlap marker on a block against a meeting, light and dark, both chip densities that carry it.
- The sheet at default, `accessibility1` and `accessibility3`, with no overlap, one overlap, and the midnight error.
- Read `TimelineCanvas` for a surviving scroll on `visible` change.

## 11. Open questions, with recommendations

1. **Swipe without finger-tracking.** The day changes on release, so the canvas does not follow the finger like a paged calendar. Ship it, or build paging (TabView or a custom three-page layout)? Recommend: ship release-only. Paging needs adjacent-day fetches and is an L story. Revisit if friends say the swipe feels dead.
2. **Should two overlapping Blockey blocks also show the marker?** The plan decided "overlap a fixed event". Recommend: no. Blocks already sit in columns, the user stacked them on purpose, and a marker on every pair would be noise. It is a one-line change in `conflicts` input if the owner disagrees.
3. **Swipes cannot start on a block.** On a day packed with editable blocks the only starts are the gutter, 4 pt insets and the header. Keep the plan's rule? Recommend: keep it (it is what the acceptance says and it removes the conflict with pickup), and rely on the header swipe and chevrons. If friends complain on a full day, allow day swipe from a block's upper-left 60 percent only. Decide after the phone test.
4. **Grabber always visible.** Always drawn on blocks of 30 minutes or more, versus a selection model. Recommend: always visible. Selection costs a tap and a new state, and the 28 pt strip already makes it safe.
5. **Detail sheet: chips above the stepper, and a `.large` detent.** The plan allows the stepper to stay beside the chips. Recommend: chips first, stepper below as the fine control, medium and large detents. It adds one row and one detent, nothing else.
6. **A "Now" button when the user has scrolled away from the now-line.** Not in sprint 2. Recommend: no. The "Today" button exists only for other days and E5's scope is the rule that the canvas never moves by itself. If testers get lost, add a small "Now" pill driven by the `onScrollGeometryChange` offset already added in 4.4.

## 12. What I could not verify, and what the owner must try on the phone

**Not verified here:**
- No new screenshots. I had no shell. The three earlier screenshots may predate the E6 and E7 changes on the branch.
- Every gesture claim. The simulator cannot touch, so the hit-testing order, the recogniser versus the scroll view, the sequence long press then drag, and the 8 pt resize start are all unobserved. This is the plan's risk 5 and it stays open until the phone.
- Whether `UIGestureRecognizerRepresentable` receives touches on a `Color.clear` layer inside a `ScrollView`, and how it ranks against the scroll view's pan.
- Whether `ScrollPosition.scrollTo(y:)` measures from the inset-adjusted top.
- The cause of "opens near 11 AM" (4.5).
- `.accessibilityScrollAction` three-finger handling with an inner scroll view (3.5).
- The marker's contrast. The two ratios are hand-computed from the token hex values, with a tolerance of about 0.05; the contrast test should pin them.
- The meeting list: I assumed `contents.fixed` is exactly what the timeline draws as meetings (declined events handled upstream, per the 2026-10-03 fix). I did not re-check `CalendarService.contents`.
- The simulator cannot show real haptics, VoiceOver speech, or the hour rolling over.

**Owner phone checklist (CP3 candidate, one pass, about 15 minutes):**
1. Swipe left and right with one thumb on free time, on the gutter, on a meeting, on the header title: the day changes each time. Under Reduce Motion it cross-fades.
2. Scroll vertically starting on free time, with a slightly diagonal thumb: it scrolls, the day does not change.
3. Swipe sideways starting on a block: nothing happens. Then press and hold on it, and drag: it picks up and moves. On a day full of blocks, can you still reach a swipe? (Question 3.)
4. Move a block to overlap a meeting: marker appears while dragging, a firmer haptic on drop. Resize a block into a meeting: same.
5. Drag a block hard up and hard down: it stops at midnight, never vanishes.
6. Resize 30, 45 and 60 minute blocks with the thumb: can you hit the zone without moving the block by mistake? Does scrolling from the right edge of a long block ever resize by accident?
7. Open a 30 minute block, tap "1.5h", Save: 90 minutes. Try a 10 PM block and "2h": chip disabled, "Runs past midnight".
8. Let the hour roll over while looking at 4 PM: the screen does not move. Open the app cold at 15:30 and at 21:00: the now-line sits just under the header, pill whole.
9. VoiceOver: swipe up and down on the day title changes day and speaks it. Try the three-finger swipe.
10. Haptics: place a task, Add my Workday, Place all, drag across snaps. Confirm each is felt and distinguishable.

Related: `docs/ui-spec-chip-anatomy.md` (chip anatomy, glyph slot reserved for A3a), `docs/ui-spec-today-chrome.md` (header, banner), `docs/design-tokens.md` (type, spacing, `warning`, `canvas`).

## Architect review

Reviewed 2026-12-15 against `sprint-2` at `d3fb3e7`, by reading and grepping the code, not by running it. Read: `CLAUDE.md`, ADR 001, 007, 008, 009, `docs/sprint-2-plan.md` sections 2, 3 and 5 (E4, E5, A1, A2, A3), and this spec.

**Verdict: approved to build, as two stories (R5), with the corrections in R0 and the deviations listed in R7.** The spec's mechanisms exist as it describes, apart from the points in R0. The one overlap policy fits the owner's decisions. The day swipe needs a one-hour spike on the phone before it is built.

### R0. What the code says that the spec gets wrong or leaves out

Verified against the source. The engineer should treat these as corrections to the sections named.

1. **A block that crosses midnight does not "save and then vanish" (7.1 rule 2).** `CalendarService.contents(for:)` fetches with `predicateForEvents(withStart: startOfDay, end: nextStartOfDay)`, which returns every event that *intersects* the day. Known gap 3 (a multi-day timed event fills the whole day) is the in-repo proof. So a block from 22:00 to 01:00:
   - shows on **both** days. `visibleRange` takes the busy maximum, so day one's timeline stretches to 01:00 and day two's starts at 22:00 the day before;
   - counts as busy on both days;
   - is deleted by **Clear on either day** (`deleteAllBlocks(on:)` uses the same intersecting predicate). If it came from a task, that task goes back to the inbox from a day the user may not think it belongs to;
   - is excluded from A3b rollover on the second day (ADR 008 section 3: "A block that crosses midnight into today does not roll").

   Only a block moved **wholly** off the day vanishes. That is the case the existing `moveGesture` comment describes, and it can happen today when `visible.start` is before midnight. Blocking a midnight crossing is still right, but for these reasons: one block belongs to one day for Clear, for template-from-day (E9), for A1's per-day coverage and for rollover. The rule stays, with a corrected reason. Owner question 1 asks whether to keep it.
2. **A block that already crosses midnight would get stuck.** Such blocks exist: Calendar.app can make one, and today's drag and sheet can too. With the spec as written, the block would be clamped into the day the moment it is picked up (`dayBounds` does not contain it). In the sheet, its current length would exceed `maxMinutes`, so Save would be disabled and the user could not even rename it. The rule has to be "**an edit may not create a midnight crossing**", not "no block may cross":
   - drag and resize are not offered on a block whose stored range is not inside the selected day. It behaves like region U for those two gestures, and tap still opens the sheet;
   - the sheet disables Save for a midnight crossing only when the proposed range **differs** from the stored one. An unchanged range always saves, so title and category edits always work.
3. **The `maxMinutes` test numbers in section 10 are wrong.** US daylight saving in 2027 changes at 02:00 on 14 March and 7 November, so from 10:00 both days have 14 hours (840 minutes) left to midnight, not 780 or 900. The 780 case also contradicts the spec's own 480 cap. With a 480 cap and changes at 02:00, the daylight-saving change can never move a capped result, so the test as framed proves nothing. Fix: split the function (R1). Test the uncapped part from 00:00: 1380 minutes on 2027-03-14 New York, 1500 on 2027-11-07, and the same pair for London on 2027-03-28 and 2027-10-31. Test the capped part on an ordinary day: 22:00 gives 120, 16:00 gives 480, 16:03 gives 475, 23:58 gives 0.
4. **A crash in the sheet as written.** `Stepper(..., in: 5...maxMinutes)` traps at runtime when `maxMinutes` is below 5. `5...0` is an invalid `ClosedRange`, and 23:58 gives 0. Use `5...max(5, maxMinutes)` and let the notice row and the disabled Save carry the error. Add a test that nothing in the sheet builds a range from an unguarded `maxMinutes`, or keep the guard in the one helper the sheet calls.
5. **The scroll rule depends on the `.id`.** Today the canvas scrolls on a day change only *by accident*, through `.onChange(of: visible)`. Removing that modifier without keying the canvas by `.id(startOfDay)` breaks "scrolls to now on date change" for the chevrons, Today, Tomorrow and Try tomorrow, not only for the swipe. The `.id` and the removal must land in the same commit (R5 keeps them in one story).
6. **Hour rollover already moves the content, early in the morning.** `visibleRange` on today takes `min(window.start, now)` floored to the hour. Before the window opens (default 07:00, `SettingsKey.defaultDayStart`), `visible.start` moves one hour *later* at every rollover. Rows disappear from the top and the content jumps up 64 pt each hour. So `compensation` (4.4) is not polish. Without it the acceptance line "when `visible` changes (the hour rolls over), it does not scroll" is false between midnight and 07:00. Keep it in the minimum, and add the "moves later" case to its tests.
7. **The empty-day card blocks the swipe.** `TodayView.emptyDayCard` is an `.overlay` on the timeline with an opaque material background. On an empty day, which is exactly when a user swipes to tomorrow, a swipe that starts on the card reaches nothing. Attach the same day-swipe recogniser to the card's container.
8. **Do not make meeting chips non-hit-testable as a shortcut.** It is tempting to give `FixedEventChip` `allowsHitTesting(false)` so that `tapLayer` gets the swipe with one recogniser fewer. But a tap on a meeting would then reach `FreeTimeTap.route`, and `DaySchedule.resolveTap` checks the window and `passed` *before* busy. A tap on a meeting outside the window or earlier today would then show a hint banner. Attach the recogniser to the chips, as the spec says.
9. **`selectedDate` has four writers**: the initial `Date()`, the demo day offset (`.task`, which calls `reload()` itself straight after), `shiftDay` and `goToToday`. Once `changeDay` reloads, every writer reloads, so **remove `.onChange(of: selectedDate)`** rather than guarding a double fetch. Normalising `selectedDate` to the start of the day is safe: every reader (`isPastDay`, `plannableWindow`, `contents`, `deleteAllBlocks`, `UndoBatch.day` via `applyUndo`, `existingTokenIDs`) already takes `startOfDay` itself.
10. **`LengthChipRow(minutes: Binding<Int>)` must keep the composer's behaviour.** The composer's chips call `draft.select(minutes:)` and read `draft.customMinutes`, not a plain integer. When the composer adopts the row, it passes `Binding(get: { draft.minutes }, set: { draft.select(minutes: $0) })`. The custom label then derives from "not a preset", which is what `customMinutes` does. QA re-runs the composer's chip cases.

Confirmed as the spec states: no day swipe exists. `onMove` carries both move and resize, and there is no `onResize`. Neither has a busy check or a midnight check, and neither does the sheet's `calendars.update`. The resize capsule is 26 x 3 with a hit shape inset by minus 10, `DragGesture(minimumDistance: 4)`, floor of one snap step. The pickup haptic fires twice. The sheet is `[.medium]` with a 5 to 480 stepper. `CustomLength.maximum` rounds down to free time. The deployment target is 18.0 in all four build configurations.

### R1. Layering and signatures

`Scheduling/` holds time arithmetic only. Pure rules about points and gestures go in `Views/` as Foundation-only enums with tests, as `FreeTimeTap` (`Views/TodayFirstRules.swift`) and `TimelineCanvas.pillCoversLabel` already do. Nothing below imports SwiftUI, EventKit or SwiftData.

| Spec | Decision |
|---|---|
| `Scheduling/DaySwipe.resolve(dx:dy:velocityX:isRightToLeft:)` | **Move to `Views/DaySwipe.swift`.** It is thresholds in points, not time. It stays pure and tested. The recogniser lives beside it. |
| `Scheduling/DaySwipe.targetDate(from:by:calendar:)` | **Becomes `DaySchedule.day(offsetBy delta: Int, from date: Date, calendar: Calendar) -> Date`** in `Scheduling/DaySchedule.swift`, next to `isPastDay` and `plannableWindow`. It returns the start of the target day and returns `startOfDay(date)` if the calendar gives nil. The tests are as in section 10. |
| `ManualEdit` | **`Scheduling/ManualEdit.swift`, as proposed**, with the changes below. |
| `TimelineScroll.anchorTime` | **`Scheduling/TimelineScroll.swift`**, but as `anchorTime(day: Date, now: Date, window: TimeRange, visible: TimeRange, firstItemStart: Date?, calendar: Calendar) -> Date`. "Today" is derived from `now` and the calendar, as `plannableWindow` does, so there is no `isToday` argument that could disagree with the pinned demo clock. `firstItemStart` is clamped to the start of `day`, so a block from the night before does not open the day at 22:00 yesterday. The "notice showing, go to the top" case stays in the view: it is about layout, not time. The result is clamped into `visible`. |
| `TimelineScroll.compensation(oldStart:newStart:hourHeight:)` | Same file, but `pointsPerHour: Double` in and `Double` out, with no `CGFloat`. E4 makes `hourHeight` a scaled metric, so the scale is always passed in, never a constant. |
| `PlanFeedback` | **View layer, `Views/`.** It exists to feed `.sensoryFeedback`. A plain `Kind` enum (`success`, `warning`, `error`), with the mapping to `SensoryFeedback` in a `Views/` extension. The kind comes from `PlanMessage.isWarning` and the error path, as the spec says. |

`ManualEdit` signatures, all pure, all taking a `Calendar`, translations in seconds (the view converts points to seconds with its own `hourHeight`):

```swift
enum ManualEdit {
    static let minimumResizableDuration: TimeInterval = 30 * 60
    static let sheetCeilingMinutes = CustomLength.inboxMaximum            // 480, one number
    static func dayBounds(day: Date, visible: TimeRange, calendar: Calendar) -> TimeRange?
    static func isInsideDay(_ range: TimeRange, day: Date, calendar: Calendar) -> Bool   // gates drag and resize
    static func snappedMove(original: TimeRange, translation: TimeInterval, snapMinutes: Int,
                            bounds: TimeRange, calendar: Calendar) -> TimeRange
    static func snappedResize(original: TimeRange, translation: TimeInterval, snapMinutes: Int,
                              bounds: TimeRange, calendar: Calendar) -> TimeRange
    static func canResize(duration: TimeInterval) -> Bool
    static func roomToMidnight(start: Date, calendar: Calendar) -> Int    // whole minutes, uncapped
    static func maxMinutes(start: Date, calendar: Calendar) -> Int        // min(480, room) rounded down to 5; may be 0
    static func crossesMidnightByEdit(original: TimeRange, proposed: TimeRange, calendar: Calendar) -> Bool
    static func conflicts<T>(_ range: TimeRange, with items: [T], range: (T) -> TimeRange) -> [T]
}
```

`dayBounds` is optional because `TimeRange.clamped(to:)` is. It is non-nil on every real day, and nil means "no edit". `crossesMidnightByEdit` is false when `proposed == original`, which is R0.2 in one function. `conflicts` uses `TimeRange.overlaps`, which is half-open: touching is not a conflict, the same predicate `RestoreFilter.split` uses. It keeps `conflicts` in `ManualEdit`, not beside `DaySchedule.gaps`. Automatic placement never asks "which meetings does this overlap"; only manual edits do.

**Tests first, in this order:** `ManualEdit`, which is the policy, so everything in R0.2 to R0.4 plus section 10's cases with the corrected numbers. Add the half-open boundary: a range ending exactly at the next start of day is inside the day, so 23:00 for 60 minutes is allowed, `crossesMidnightByEdit` is false, and `maxMinutes` at 23:00 is 60. Then `DaySchedule.day(offsetBy:)`, including the Buddhist-calendar instance. Then `TimelineScroll`, including "moves later" from R0.6. Then `DaySwipe.resolve` in `Views/`. Build dates with an explicit `Calendar` and time zone, never `Date(timeIntervalSince1970:)` by hand.

### R2. The one overlap policy against the existing rules

- **"Fixed events always win" is untouched.** It governs stamp, Fill day, Place all, the armed slots and the free-time tap. All of them go through `DaySchedule.gaps`, `resolveTap` or `firstFreeSlot` over `contents.busy`, and E5 changes none of them. A manual overlap makes a meeting and a block share time. `busy` merges them, so automatic placement still avoids both. No collision.
- **`BlockWriting` needs no change.** `update` is deliberately not in the protocol (ADR 007, "`update`, only when a `Planning/` caller needs it"), and a manual edit is a single-store change the views may make directly. E5 adds no `Planning/` caller. **No midnight guard in `CalendarService.update`** (the spec's question in section 9). The adapter has no `Calendar` argument, the rule is a scheduling rule, and Calendar.app can create a crossing block whatever Blockey does. `ManualEdit` is the one gate. All four inputs (drag, resize, sheet, and E4's VoiceOver actions) must call it, and QA greps for any `calendars.update(` that does not.
- **Drag preserves the done marker.** `update(_:range:)` touches the URL only when a category slug is passed, so `d=1` and `r=1` (ADR 008) survive a move or resize. The overlap marker sits in the trailing strip and A3a's done state sits in the leading glyph slot, so they do not compete.
- **One real collision, accepted for sprint 2: Undo of Start over.** `DayPlanner` passes cleared blocks through `RestoreFilter.split` against the fresh fixed ranges, under ADR 007's "fixed events always win, including new ones". A block the user *deliberately* put over a meeting, then cleared by Start over, is therefore not restored by Undo. It is kept in the inbox, so no work is lost and ADR 007's governing rule holds. But the message says "a meeting is there now", which misleads: the meeting was there before the clear too. Fixing it needs the clear-time fixed ranges in the `UndoRecord`, so that only *new* meetings block a restore. That is a `Planning/` change with tests and is out of E5. File it as a follow-up issue; it is not a blocker.
- **A1's per-day coverage rule** stays compatible through the seam in R3: a fully covered day turns the event into a banner, and banners never mark anything.

### R3. The derived marker and the A1 seam

**Do not feed the marker `contents.fixed`, which is what is drawn. Feed it what blocks time.** The plan says A1 adds a "show but don't block time" state. After A1, such events are drawn as meetings but must not mark a block or appear in the sheet's notice. A1 may also take events marked Free, or a fully covered day, out of busy.

The seam, added in E5 (owner `backend-engineer`, two lines in `Calendar/Block.swift`):

```swift
struct DayContents {
    /// Fixed events that take time: what manual edits are warned about and what busy is built from.
    /// Today, every drawn fixed event. A1 redefines this one property and nothing else moves.
    var blockingFixed: [Block] { fixed }
    var busy: [TimeRange] { (blocks + blockingFixed).map(\.range) }
}
```

The marker, the sheet's notice row, the drop haptic and E4's spoken suffix all read `contents.blockingFixed`. In 6.7 the sheet receives that list, not `contents.fixed`.

For "A1 changes one property" to be true, every reader of `.fixed` has to be on the right side of the seam. The grep, on 2026-12-15, found these readers:

| Reader | Reads after E5 |
|---|---|
| `TodayView` passing `fixed:` to `TimelineCanvas`, and so `TimelineLayout.columns` and the meeting chips | `fixed`: drawing |
| `TodayView` meetings-only empty-state check (`contents.blocks.isEmpty, !contents.fixed.isEmpty`) | `fixed`: what the user sees |
| `DayContents.busy` | `blockingFixed` |
| `DayPlanner` stamp preview (`StampPreview.make(fixed: contents.fixed...)`) | `blockingFixed` |
| `DayPlanner` Start-over Undo (`RestoreFilter.split(..., avoiding: fresh.fixed...)`) | `blockingFixed` |
| The new marker, sheet notice, drop haptic, E4 suffix | `blockingFixed` |

`blockingFixed == fixed` today, so moving the two `DayPlanner` readers changes no behaviour and no test. It goes in R8 step 1. A1 then changes `blockingFixed` (and where a fully covered event is filed) and E5 needs no rework. Until A1 lands, a multi-day timed event marks every block on a day it covers, and the sheet names it. That is the current gap 3 made visible, and it is expected. QA notes it in the state matrix instead of filing it.

The marker needs no clipping. It compares a block with the events from the same day's fetch, using their raw ranges.

**Cost:** compute once per body pass as `[Block.ID: [Block]]`, `ManualEdit.conflicts` per block against `blockingFixed`. That is blocks times meetings, tens times tens, cheaper than the `TimelineLayout.columns` pass already done on every render. While dragging, recompute only the dragged block's proposed range. Nothing is cached in state and nothing is stored.

### R4. The day swipe

**Recommendation: build it with `UIGestureRecognizerRepresentable`, as the spec says, but only after a one-hour spike passes on the phone. Do not write the `DragGesture` fallback unless the spike fails, and never ship both behind a flag** (a deviation from the impact table). Dead code in a gesture path is a second thing to keep correct.

Risks, and what answers each:

| Risk | Assessment |
|---|---|
| Recogniser against the `ScrollView` pan | The main unknown. Two pans in one hierarchy: whichever begins first wins. A delegate refusing to begin on a vertical start is the standard UIKit pattern for swipe-in-a-list, but SwiftUI's `ScrollView` is not ours to configure. Escape hatch inside UIKit: `gestureRecognizer(_:shouldRecognizeSimultaneouslyWith:)` returning true for the scroll pan. The cost is a few points of vertical drift during a swipe, which the 2:1 release test already tolerates. |
| Block drag | Separated by structure: chips sit above `tapLayer`, so a touch on an editable chip never reaches the recogniser. Uneditable (U) and meeting chips get their own attachment. Verified in the code: meeting chips have no gesture but an opaque fill, so they absorb touches (R0.8). |
| Armed-slot layer | Slots already have `.gesture(SpatialTapGesture)`. Attach the recogniser through the representable `.gesture(_:)` overload. Tap and pan are exclusive by movement, so they should not contend. The spike checks this once. |
| Empty-day card | Blocks the swipe today (R0.7). Attach there too. |
| VoiceOver | No conflict: VoiceOver takes one-finger swipes for itself. The chevrons are the guaranteed route and already in reading order. The adjustable header is the better route but is cuttable (R5). **Cut the three-finger `accessibilityScrollAction` now.** It is unverified, it competes with the inner scroll view, and two routes already exist. |
| Transition | Old and new canvases need a common container for both transitions to run. Keep `.overlay { emptyDayCard }` outside the keyed view, or it slides too. |
| `DragGesture` fallback | Weaker on iOS 18: a plain `.gesture(DragGesture())` inside a `ScrollView` competes with scrolling, so the fallback must be `.simultaneousGesture`. That accepts some scroll during a swipe. `DragGesture.Value.velocity` (iOS 17 and later) replaces the spec's `predictedEndTranslation` arithmetic. Confirm at compile time. |

**The spike (step 1 of E5b, about 1 h of `frontend-engineer`, 10 min of owner time).** On a throwaway branch, add the recogniser to `tapLayer` and to meeting chips only, calling the existing `shiftDay`. Build to the phone. The owner tries:
1. a horizontal swipe on free time and on a meeting, which should change the day;
2. a slow vertical and a diagonal thumb scroll from free time, which should scroll and never change the day;
3. a long press and drag on a block, which should move it;
4. a sideways swipe starting on a block, which should do nothing;
5. a tap on free time, which should still open New block.

All five pass: build E5b as specified. 2 or 5 fail: try `shouldRecognizeSimultaneouslyWith`. Still failing: the `.simultaneousGesture` `DragGesture` with the same layers and `DaySwipe.resolve`.

Agents cannot drive touches in the simulator. The owner can run a first pass in Simulator.app with a trackpad, but arbitration timing differs from a thumb, so the phone is the gate. The spike branch is deleted afterwards.

### R5. Scope: L, split into two stories

I agree with the designer: this is L, not M. Split it along the line of device risk. Each story has a full acceptance of its own and can merge alone.

**E5a. Edit a block** (M, about 1.5 owner h: phone check, then merge). The logic and the layouts can be checked by tests and screenshots. Drag, resize, the 44 pt zone and the haptics need the owner's thumb.
- Must: `ManualEdit` with tests (R1), the `blockingFixed` seam (R3), and the midnight rule on drag, resize and the sheet, including R0.2 and R0.4. The static overlap marker on the chip. The 28 pt trailing strip, the grabber only on editable blocks of 30 minutes or more, and the 44 pt wide zone. `LengthChipRow` in the sheet, the stepper limited to `maxMinutes`, the notice row and the Save rule. Haptics: drag snap, pickup and drop, and `PlanFeedback` for place, Add my Workday and Place all. That covers the acceptance's whole haptics line in one story.
- Cut first, in order: live proposed time on the chip (2.5); the drop `.warning` variant (keep the light impact); the opacity transitions on the marker, notice row and grabber; overlap copy beyond two forms ("Overlaps Design review." and "Overlaps 3 meetings.").

**E5b. Day flow** (M, about 2.0 owner h: the spike's 10 minutes, the phone gesture pass, merge). It starts with the spike (R4).
- Must: `DaySchedule.day(offsetBy:)` and `changeDay` (every day change goes through it), the canvas keyed `.id(startOfDay)`, and a Reduce Motion cross-fade. The scroll rule in the same commit as the `.id` (R0.5): remove `.onChange(of: visible)`, add `ScrollPosition` with the 24 pt offset, the `hasLoaded` second pass, and `compensation` (R0.6). Remove `.onChange(of: selectedDate)` (R0.9). The swipe, using the mechanism the spike chose, on `tapLayer`, meeting and U chips, armed slots, the header title block and the empty-day card.
- Cut first, in order: the three-finger scroll action (cut already); the VoiceOver announcement on chevron paths (E4 can own it); the adjustable header element (the chevrons remain the VoiceOver route, which meets the acceptance); the slide (cross-fade for everyone).

**The minimum that keeps the acceptance honest** is the two "Must" lists. Nothing on them can be cut without making an acceptance line false:
- the grabber strip ("never overlaps chip text");
- the chips ("two taps");
- the midnight rule and the marker ("never clipped silently" and the owner's overlap decision);
- `compensation` ("does not scroll" when the hour rolls over);
- the empty-card attachment ("swipe changes the day" on the day it matters most).

**Hours.** Together, about 3.5 owner hours against the plan's 2.5: plus 1.0 h. Week 2 (21 to 27 Dec, 6 h) was planned as E8 2.5 plus E5 2.5. E8 (`7f09039`) and E10 (`a9e86e0`) are already committed on `sprint-2` in week 1. If their owner checks are also done, week 2 holds E5a and E5b at 3.5 plus re-signing, with about 2 h spare. That is my reading of the git log, not a re-plan: I could not see whether the owner's phone checks for E8 and E10 are done. The section 7 tail (E4, E9, A1, A3a) is unchanged by the split if week 2 holds. Order: **E5a first.** It has no device risk, and E4 (next in merge order) builds its VoiceOver move and length actions on `ManualEdit`. Run the E5b spike in parallel with E5a's build, so the mechanism is known before E5b starts.

### R6. The designer's open questions (section 11)

1. **Release-only swipe: decided, ship it.** Finger-tracking paging needs adjacent-day fetches and three canvases, each with its own scroll position. That is an L on its own. Revisit if testers say the swipe feels dead.
2. **Marker on block-to-block overlap: decided, no.** The owner's rule names fixed events, and blocks already sit in columns.
3. **No swipe starting on a block: decided, keep it.** It is the acceptance's own failure case. The header and the empty-day card cover a packed day and an empty one. Reopen only on phone evidence.
4. **Grabber always visible at 30 minutes or more: decided, yes.** A selection model costs a tap and new state, and the strip makes it safe.
5. **Chips above the stepper, `[.medium, .large]`: decided, yes.**
6. **"Now" button: decided, no**, not in sprint 2.

None needs the owner. The owner questions are below.

### R7. Deviations from the spec, in one list

- `DaySwipe.resolve` moves to `Views/`. `targetDate` becomes `DaySchedule.day(offsetBy:from:calendar:)`. `anchorTime` loses `isToday` and gains `calendar`. `compensation` works in `Double` (R1).
- `ManualEdit` gains `isInsideDay`, `roomToMidnight` and `crossesMidnightByEdit`. `dayBounds` returns an optional (R1).
- The midnight rule is "an edit may not create a crossing". Blocks that already cross midnight are not draggable but remain fully editable in the sheet (R0.2).
- The sheet and the marker read `contents.blockingFixed`, not `contents.fixed`. `busy`, the stamp preview and the Start-over restore filter move onto it too, with no change in behaviour (R3).
- The stepper range is guarded against a `maxMinutes` below 5 (R0.4).
- Section 10's `maxMinutes` daylight-saving expectations are replaced (R0.3).
- `.onChange(of: selectedDate)` is removed, not guarded (R0.9).
- The day swipe is also attached to the empty-day card (R0.7).
- No `DragGesture` fallback behind a flag: spike first, and build only the mechanism that passes (R4). The three-finger VoiceOver action is cut (R4).
- No midnight guard in `CalendarService.update`, and no change to `BlockWriting` (R2).

### R8. Build order

1. `backend-engineer`, can start now: `Scheduling/ManualEdit.swift` with tests first (R1, with R0.2 to R0.4). `DayContents.blockingFixed`, with `busy`, the stamp preview and the Start-over restore filter moved onto it (R3 table). `scripts/test.sh` green.
2. `frontend-engineer`, in parallel with step 1: the E5b swipe spike on a throwaway branch (R4). Owner runs the five checks on the phone.
3. `frontend-engineer`: E5a views. Grabber strip and zone, marker, drag and resize through `ManualEdit`, `LengthChipRow` extraction and sheet, `PlanFeedback` and drag haptics.
4. `qa-engineer`: E5a. Composer chip regression (R0.10), the sheet at three sizes including the midnight error and a block that already crosses midnight, the grabber in three columns at `accessibility1`, and a grep for any `calendars.update(` that does not go through `ManualEdit`. Owner: phone checklist items 4 to 7 and 10, then merge.
5. `backend-engineer`: `DaySchedule.day(offsetBy:)` and `Scheduling/TimelineScroll.swift` with tests, then `Views/DaySwipe.resolve` with tests.
6. `frontend-engineer`: E5b. `changeDay`, `.id`, the scroll rule and the removals in one commit, then the swipe using the mechanism the spike chose.
7. `qa-engineer`: E5b. Section 4's pinned-now screenshots plus one at `BLOCKEY_NOW=06:30` for R0.6 (reasoned through from the code, since a pinned clock cannot roll over), the past-day open position, and the DST days. Owner: phone checklist items 1 to 3, 8 and 9, then merge.
8. `architect` or `backend-engineer`, after sprint 2 or when Undo is next touched: the follow-up on Start over Undo and user-chosen overlaps (R2).

### R9. Questions for the owner

1. **Midnight.** Under this design, no edit can make a block run past midnight, so a late study session from 23:00 to 01:00 has to be two blocks. The reason is that a crossing block shows on both days and Clear on either day deletes it. Keep this for sprint 2? Default if no answer: yes.
2. **The split.** E5 becomes E5a, "Edit a block", and E5b, "Day flow". Owner time goes from 2.5 h to about 3.5 h, which week 2's spare room absorbs if E8 and E10 need no more owner time. Accept? Default: yes.

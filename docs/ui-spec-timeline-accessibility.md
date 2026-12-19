# UI spec: Timeline accessibility and Dynamic Type (E4, issue #14)

Status: designer deliverable for sprint 2 story E4. Input to `frontend-engineer` (with `backend-engineer` for the pure functions), then `qa-engineer`. No app code is changed by this document.

Written 2026-12-19 against branch `sprint-2` (HEAD `21193d9`, E5a built, E5b not built). Sources read: `CLAUDE.md`, `docs/sprint-2-plan.md` (E4 and its two "Added from" paragraphs), `docs/ui-spec-timeline-touch.md` (E5a and the architect addendum), `docs/ui-spec-today-chrome.md`, `docs/design-tokens.md`, `docs/design-review.md` (S1, S2), `docs/adr/008-task-completion.md`, and the code in `Views/TimelineCanvas.swift`, `Views/TimelineLayout.swift`, `Views/DesignSystem/` (Typography, Spacing, Stroke), `Views/ChipMark.swift`, `Views/Emoji.swift`, `Views/OverlapCopy.swift`, `Views/BlockDetailSheet.swift`, `Views/LengthChipRow.swift`, `Views/PlanFeedback.swift`, `Views/TodayView.swift`, `Views/TodayFirstRules.swift` (`SpokenDuration`), `Scheduling/ManualEdit.swift`, `Calendar/Block.swift`, `BlockeyTests/ChipDensityTests.swift`, `Models/DemoScenario.swift`, `scripts/demo.sh`.

## What I could not do

- **I could not read issue #14.** This session has no shell, so `gh issue view 14` did not run. The acceptance below comes from the plan's E4 section, which says it mirrors the issue. If the issue text differs, the issue wins and this spec needs a pass.
- No screenshots, no builds, no test runs. Every point figure below that depends on a font is an **estimate** and is labelled one. The only measured font numbers I rely on are the two recorded in the repo's own comments: caption2 line 16.1 pt at default and 29.6 pt at `accessibility1` (`ChipDensity` doc comment), and the subheadline line 20.9 pt at default. I did not re-measure them. Where a number matters, this spec states an **inequality** and asks QA to pin it per size category in a test, the way `ChipLineHeightTests` already measures with `UIFont.preferredFont(...).lineHeight`.
- I could not run VoiceOver, and the simulator cannot. Reading order, focus after a move, double speech and every Thai string are unverified. Section 11 lists them.
- I grepped for every mechanism cited. The drift found is in section 1.

## 0. Decisions in one screen

1. **One cap rule: everything on the canvas follows Dynamic Type up to `accessibility1` and stops there, text and geometry together.** Applied once, by `TodayView` on the `TimelineCanvas(...)` call, before `.overlay { emptyDayCard }`. The per-chip `maxTypeSize`, the `titleOnly` hold at `large` and the pill's own cap are deleted. Sheets, inbox, banner, plan sheet and the action area scale to `accessibility5` as before. (Section 2.1.)
2. **Metrics that hold text scale with the text, so density per block length is the same at every size.** 15 minutes is `titleOnly`, 30 is `single`, 60 is `full`, at default, `xxxLarge` and `accessibility1`, and `accessibility3` and `accessibility5` are identical to `accessibility1` because of the cap. (Section 2.5.)
3. **`hourHeight` is the larger of 64 scaled by `.caption2` and 64 scaled by `.subheadline`.** Caption2 is the style of the 15 minute chip's one line, so scaling with it keeps that chip's overhang constant; taking the max makes the density matrix hold by construction instead of by my memory of which style grows faster. (Section 2.2.)
4. **Density thresholds and the `titleOnly` floor come from measured line heights** (`UIFont.preferredFont(...).lineHeight` at the capped size, the same measurement the tests use), not from constants: `ChipDensity.init(height:lines:)`. Default result is 46 and 30 (the full threshold moves from 47 to 46; no 5 minute grid duration is affected). (Section 2.3.)
5. **No meeting is hidden** needs more than scaling: a 5 minute meeting followed by a block is covered today at every size. `TimelineLayout.columns` gains a 15 minute minimum footprint. (Section 2.7.)
6. **Gutter labels cannot truncate, and the gutter does not balloon.** The gutter is sized from the measured widest label (floor 52, ceiling 72), the label picks the form that fits (single line, stacked two lines for 12 hour locales, then a scale factor), and a test measures all 24 labels in four locale and hour-cycle combinations. This replaces the plan's `@ScaledMetric` gutter, which would take about 96 pt of a 393 pt screen at `accessibility1` for a label that needs about 70. (Section 2.4.)
6b. **Narrow chips shed ornaments before they clip.** At accessibility sizes a chip too narrow for glyph, title and time drops the time, then the glyph. (Section 2.8.)
7. **Spoken text comes from one pure helper**, `TimelineSpeech`, built on formatters and the system's 12 or 24 hour setting. "Not movable" moves from the label to the value so the string reads in the plan's order. The hour labels in the gutter are hidden from VoiceOver. The now line becomes one element. (Sections 3 and 4.)
8. **Rotor actions** are four named custom actions on an editable block, going through the existing `commit` path, `ManualEdit` and `onMove`. A new pure `ManualEdit.nudge` returns a refusal instead of clamping. Fixed 15 minute step, no snap, bounded by the calendar day, 480 minute ceiling on "longer", 15 minute floor on "shorter". Success and refusals are spoken with `AccessibilityNotification.Announcement`. Focus is restored by key. (Section 5.)
9. **E5a's numbers stand.** The 28 pt strip, the 20 x 3 grabber and the 44 pt wide zone with height `min(44, drawn / 2)` are not changed. The plan's literal "44 x 44" is met only where the drawn chip is 88 pt or taller. The sheet's length chips and the rotor are the 44 pt routes below that. The owner is asked to amend the acceptance wording. (Section 6.)

## 1. What exists (verified in the code) and what the docs get wrong

| Fact | Where |
|---|---|
| `hourHeight` 64, `gutterWidth` 52, `minimumBlockHeight` 20 are `private let` constants. No `@ScaledMetric` in the canvas. (The design review quotes 24 for the minimum; it is 20.) | `TimelineCanvas` |
| **The cap is not applied "once on the container" as `Typography.swift` line 6 and `design-tokens.md` section 1 say.** It is applied per chip with `.dynamicTypeSize(...density.maxTypeSize)`, once on the now pill with `...accessibility1`, and once on the header. The gutter hour labels in `hourGrid` have **no cap at all**, so they scale past `accessibility1` today. | `BlockChip`, `FixedEventChip`, `nowIndicator`, `hourGrid`, `TodayView.dayHeader` |
| `ChipDensity.maxTypeSize` holds `titleOnly` at `.large` and is pinned by `titleOnlyIsCappedBecauseAccessibility1DoesNotFit`. | `ChipDensity`, `ChipDensityTests` |
| Density thresholds are 47 and 30, derived in a comment from line heights 20.9 and 16.1 plus an inset of 4 and a hairline. The sums are exact: full = 20.9 + 16.1 + 2 x 4 = 45.0, single = 20.9 + 2 x 4 = 28.9, each plus the 1 pt hairline. | `ChipDensity.init(height:)` |
| Glyph slot is a fixed 20 pt (16 for `titleOnly`); the mark font is a text style that scales. This is the "glyph overlapping the title" in `e3-light-ax1.png`. | `ChipMarkView` |
| `nowPillHeight` is a `static let` 20. `pillCoversLabel` hard-codes `nowPillHeight / 2 + 6`. The pill text is capped at `accessibility1` with `minimumScaleFactor(0.7)`. | `TimelineCanvas` |
| The canvas still opens with `scrollTo(anchorHour, anchor: .center)` and re-scrolls on `onChange(of: visible)`. **E5b (#29) is not built**, so the 24 pt anchor and the top inset of E5b section 4.3 do not exist yet. | `TimelineCanvas.body` |
| `TimelineLayout.columns` clusters by the real time range. A chip is drawn at least `minimumBlockHeight` (20 pt, about 19 minutes at default) tall. Blocks have `.zIndex(1)`, meetings have none. | `TimelineLayout`, `scheduleLayer`, `blockView` |
| Reading order: free slots and chips set `accessibilitySortPriority(readingPriority(start))`, which is `-seconds from visible.start`. The **hour labels are plain `Text`, not hidden, with the default priority 0**, so they tie with the first item and read before the rest. The overlay `ZStack` is not an accessibility container. | `hourGrid`, `overlays` |
| The now line is `accessibilityHidden(true)`. | `nowIndicator` |
| Meeting chip: label "Standup, meeting, not movable", value the time range. The plan wants "Standup, meeting, 9:30 to 10 AM, not movable". VoiceOver reads label then value, so the current order puts the time last, and "not movable" before it. **The design review S2 item 1 ("meetings are invisible") is stale**: the chip is now a combined element with a label. | `FixedEventChip` |
| Block chip: label "title, category title" and done suffix, value `timeRangeText(range)` plus `OverlapCopy.spokenSuffix`. `timeRangeText` gives "9:30 – 10:00 AM" (interval style, an en dash), which is not "9:30 to 10 AM". | `BlockChip`, `timeRangeText` |
| Free slot (not armed): label "Free slot", value "2:00 PM to 3:00 PM" from `PlanCopy.timeText`, hint "Opens the new block form". Armed slot: label "Free slot", value is the **start time only**. | `freeSlotElements`, `gapLayer` |
| Resize zone and overlap marker are `accessibilityHidden(true)`. | `resizeZone`, `OverlapMarker` |
| `ManualEdit.snappedMove` and `snappedResize` clamp silently. `snappedResize` states it is never capped at 480; the sheet is (`sheetCeilingMinutes`). | `ManualEdit` |
| `commit(_:to:)` is the one write path for drag and resize: checks `crossesMidnightByEdit`, calls `onMove`, bumps `drop` for the haptic. `onMove` calls `perform { calendars.update }`, which shows an announced banner on failure. | `TimelineCanvas`, `TodayView.timeline` |
| `Block.id` is the EventKit identifier, which CLAUDE.md says is not stable across all edits. The stable identity is the token uuid (`block.token?.id`). `ForEach` in `scheduleLayer` is keyed by `Block.id`. | `Block`, `BlockToken` |
| ADR 008 done markers (`d=1`, `r=1`) **do not exist in the code**: `BlockToken` has no such field, and nothing writes `completedAt`. `BlockChip.isDone` exists and nothing passes `true`. A3a (#25) has not built it. | `BlockToken.swift`, `BlockChip` |
| No `.xcstrings` or `.strings` file exists anywhere in the repo. **All copy is English literals.** Times and dates come from formatters, so Thai affects only those. | glob of the repo |
| `SpokenDuration.text(minutes:)` exists ("1 hour 30 minutes") and is English-only. `OverlapCopy` lives in `Views/`, not `Planning/`. | `TodayFirstRules.swift`, `OverlapCopy.swift` |
| Existing announcements use `AccessibilityNotification.Announcement(...).post()`, some gated on `voiceOverRunning`. The banner announces itself once per banner id. | `TodayView`, `BlockDetailSheet`, `PlanSheet` |
| `demo.sh` forwards `${BLOCKEY_EXTRA}` unquoted to `simctl launch`, after the fixed flags. Demo meetings: Standup 09:30 for 15 minutes, Design review 11:00 for 60, 1:1 with Sam 14:00 for 30, Sprint planning 16:00 for 45. `-blockeyEvening` seeds 15, 30, 60 and 90 minute blocks; `-blockeyOverlap` puts "Notes" over Sprint planning. | `scripts/demo.sh`, `DemoScenario` |

**Where the plan or an earlier spec is wrong, and what I chose**

| Source | Wrong or ambiguous | Chosen |
|---|---|---|
| Plan E4 acceptance 1 | "`hourHeight` and `gutterWidth` scale up to `accessibility5`" and "canvas text capped at `accessibility1`" cannot both hold literally. | Both scale to the cap and stop. At `accessibility5` they equal their `accessibility1` values. Owner question 1. |
| Plan E4 acceptance 1 | "The cap is written in a code comment and the token doc." Both already say so, and both describe an application (once, on the container) the code does not follow. | Make the code match the documents, and amend the two sentences (section 7). |
| Plan E4 acceptance, resize | "44 x 44 without covering short blocks" | Not literally satisfiable below an 88 pt chip (E5a 5.3 already said so). Owner question 2. |
| Plan E4, E6 paragraph | "Top margin of half the pill height" and "24 pt below the top" | E5b section 4.3 uses a fixed 12 pt inset and a 20 pt pill. The pill now scales, so the inset is `max(Spacing.sm, ceil(pill / 2))`. Section 2.6. |
| Design review S2 | Action names "Add 15 minutes", "Remove 15 minutes" | "Make 15 minutes longer" and "Make 15 minutes shorter", the plan's own wording ("longer or shorter"). |
| E5a section 7.4 | Refusal text "Can't move past midnight." | Split by direction, so the user hears which way is blocked (section 5.4). |
| E3 `ChipDensity` doc | "E4 owns scaling them" for thresholds | Done here, by computation (section 2.3). |

## 2. Dynamic Type

### 2.1 The one rule

> **Canvas text and the geometry that holds it follow Dynamic Type up to `accessibility1`, and stop there.** Past `accessibility1` the canvas is identical to `accessibility1`. Everything off the canvas (sheets, inbox, banner, plan sheet, action area) scales to `accessibility5`. At `accessibility2` to `accessibility5` the way to read a block is the block sheet, which scales fully, and VoiceOver.

This reconciles the plan's two statements and the E3 review. The plan's cap stays, for one reason that has not changed: at 64 pt an hour a 12 hour day is 768 pt at default, and a canvas that kept growing past `accessibility1` would be about three times that, so a user at the largest sizes would scroll for the whole day to find one block, and the chrome above it (the header) is already capped at `accessibility1` (E6 decision A3). The E3 review's remedy is applied **inside** the cap: the `titleOnly` hold at `large` goes, so 15 minute titles, the meeting lock and the glyph scale up to `accessibility1` like every other chip. The pill's separate cap and the per-chip `maxTypeSize` go because the single cap covers them.

**Which text keeps the cap, and why**

| Text | Capped at `accessibility1`? | Why |
|---|---|---|
| Chip titles, times, the glyph, the lock | Yes | Dense, positioned by time. |
| Gutter hour labels | Yes (they are not capped today; this is a fix) | Same axis as the chips. |
| Now pill | Yes | Sits in the gutter. |
| "Tap to place" in an armed slot | Yes | Drawn inside a slot sized by time. |
| Day header, toolbar, all-day line | Yes (E6, unchanged) | Chrome above the canvas. |
| State notices passed into the canvas as `header` at accessibility sizes | Yes, a consequence of the single cap | They are the same content E6 capped when pinned. |
| Block sheet, new block sheet, inbox, plan sheet, templates, settings, banner, starter card, empty-day card, action area, armed bar | **No**, they scale to `accessibility5` | Not positioned by time; they can grow and scroll. |

**Where the cap goes (a trap).** `@ScaledMetric` reads the environment of the view that declares it. If the cap sits inside `TimelineCanvas.body`, the canvas's own `@ScaledMetric` properties keep scaling past `accessibility1` while the text stops, and the grid and the text disagree. So:

- `TodayView.timeline` adds `.dynamicTypeSize(...DynamicTypeSize.accessibility1)` to the `TimelineCanvas(...)` call **before** `.overlay { emptyDayCard }` (the card must keep scaling).
- `TimelineCanvas` has no `dynamicTypeSize` modifier of its own. `BlockChip`, `FixedEventChip`, `ChipMarkView` and the pill lose theirs.
- The three-line comment above the modifier, and `Typography.swift` line 6, say: "Canvas text and the geometry that holds it stop growing at accessibility1. Applied here, on the call, so the canvas's `@ScaledMetric` values read the capped size."
- `docs/design-tokens.md` section 1 line 45 is rewritten to the rule above (the doc already records the cap; it gains "and the canvas geometry" and "applied on the call in `TodayView`").

### 2.2 Metrics

All are `@ScaledMetric(relativeTo:)` on `TimelineCanvas`, built once into a plain value `TimelineMetrics` and passed to the chips (so the chips do not each re-derive them). Base values are at the default size (`large`).

| Metric | Base | `relativeTo` | What it holds | Notes |
|---|---|---|---|---|
| `hourHeight` | 64 | the larger of `.caption2` and `.subheadline` scaling | One caption2 line per quarter hour | Two `@ScaledMetric` properties, `max` of the two. Estimate at `accessibility1`: 64 x 1.84 = about 118 (ratio 29.6 / 16.1 from the repo comment) if caption2 is the larger. |
| `minimumBlockHeight` | derived | measured | One `titleOnly` line plus its insets and the hairline | `max(20 scaled by .caption2, microLine + 2 * ChipDensity.titleOnly.verticalInset + Stroke.hairline)`. The second term makes the `titleOnly` fit true by construction. Estimate at `accessibility1`: about 37. |
| `gutterWidth` | derived | measured | The widest hour label and the pill | **Not** a plain `@ScaledMetric`. `clamp(widest chosen label form + 12, 52, 72)` (2.4). The plan's scaled 52 would be about 96 at `accessibility1`. |
| `nowPillHeight` | 20 | `.caption2` | One caption2 line | Replaces `static let`. Estimate about 37. |
| `labelHang` | 5 | `.caption2` | How far an hour label rises above its rule | Today `offset(y: -5)`. |
| `pillLabelClearance` | 6 | `.caption2` | The gap `pillCoversLabel` adds | Today the literal 6. |
| `glyphSlot` (full, single) | 20 | `.subheadline` | The leading glyph slot | Replaces the 20. |
| `glyphSlotCompact` (`titleOnly`) | 16 | `.caption2` | The `titleOnly` glyph slot | Replaces the 16. |
| `titleLine` | measured | n/a | One line of `chipTitle` | `UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: UITraitCollection(preferredContentSizeCategory:)).lineHeight`, with semibold weight, at the capped size. The category comes from a small pure mapping `DynamicTypeSize` to `UIContentSizeCategory` (a `switch`, tested for all cases). Default value about 20.9 (repo comment). |
| `microLine` | measured | n/a | One line of `micro` and `chipTitleCompact` | Same, `.caption2`; the rounded design for `micro` and semibold for `chipTitleCompact`, whichever is taller. Default about 16.1. |

**Not scaled, and why**

- The trailing strip (28), grabber (20 x 3), resize zone (44 wide, up to 44 tall), marker disc (16) and its 10 pt mark. These are touch targets and shapes, not text. E5a already fixed them for exactly this reason (the chip is capped). "Grabber strip width if needed": **not needed**, because the title and time lay out in what is left of the chip, and at `accessibility1` a chip is also taller, not narrower.
- Insets (`Spacing.xxs` 4, 1 for `titleOnly`), the spine width, radii, hairlines, the 8 pt gap between label and rule. Spacing tokens never scale.
- The 24 pt anchor of the now line (E5b) and `Spacing.sm` base of the top inset (2.6).

**Why `hourHeight` follows caption2, with the subheadline as a floor.** A 15 minute block earns `hourHeight / 4`, which at default is 16.0 pt for a caption2 line of 16.1. Its chip is the `minimumBlockHeight` floor, so it is drawn 20 pt and the next chip starts 16 pt down, covering the last 4 pt of it, of which the title's own 1 pt inset and descender take 1.1 pt. If `hourHeight`, `minimumBlockHeight` and the line all scale by the caption2 ratio, that overhang stays the same fraction at every size. If `hourHeight` followed a style that grows more slowly than caption2, the quarter hour would earn less than the line and back-to-back 15 minute chips would cover noticeably more of it. I believe caption2 grows fastest but I have not verified it, so `hourHeight` takes the larger of the two scalings, which makes the matrix in 2.5 true by construction. The one cost is that `single` and `full` chips can get a little more height than they need at large sizes, which is harmless.

### 2.3 Density thresholds, computed

Replace the two constants with a pure function over measured line heights. Foundation only, in `Views/` next to `ChipDensity`, with tests (section 8).

```
struct ChipLines { var title: CGFloat; var micro: CGFloat }   // titleLine, microLine at the current size
requiredFull   = title + micro + 2 * Spacing.xxs
requiredSingle = title + 2 * Spacing.xxs
threshold(x)   = ceil(x + Stroke.hairline - 0.001)   // hairline: a chip draws one hairline short of the height it earns; 0.001 only absorbs float noise
ChipDensity(height:lines:)  full if height >= threshold(requiredFull), single if >= threshold(requiredSingle), else titleOnly
```

`ChipLines` is built from the measured `UIFont` line heights at the capped size (2.2), so the runtime and the tests use the same measurement. No rounding to 0.1: a measured 20.93 + 16.11 + 8 + 1 = 46.04 must ceil to 47, not round down to 46 and under-allocate. The 1 pt hairline is already spent by `drawnHeight`, so it is **not** headroom for any tolerance.

- At the default's recorded line heights (20.9 and 16.1): full = ceil(45.0 + 1 - 0.001) = **46**, single = ceil(28.9 + 1 - 0.001) = **30**. The old full threshold was 47. If the real measurement is 45.04, the formula gives 47, which is the old value; the number to pin is whatever `UIFont` measures, and the test asserts `layoutFitsWithinTheSlot` against it. Where the result is 46, it changes the outcome only for a stored duration between 43.1 and 44 minutes (46 to 46.9 pt), which the 5 minute grid cannot produce, but a Calendar.app block could. `ChipDensityTests.thresholds` is rewritten (it pins 46.9 as `single`); the monotonic and "layout fits within the slot" tests stay and now run per size category.
- The `titleOnly` fit is **not** a threshold, it is the floor: `minimumBlockHeight - Stroke.hairline >= microLine + 2 * ChipDensity.titleOnly.verticalInset`. At default 19 >= 18.1. At `accessibility1` (estimate) 36 >= 31.6. The test states this inequality for every size category (section 8). `ChipLineHeightTests.titleOnlyIsCappedBecauseAccessibility1DoesNotFit` is **replaced**, not deleted, by this fit test, and `maxTypeSize` is removed from `ChipDensity`.
- A second title line is allowed only when it fits: `lineLimit` is 2 when `height >= ceil(2 * title + micro + 2 * Spacing.xxs + hairline - 0.001)`, else 1. At the recorded default lines that is 67, so a 60 minute chip with a long title shows one title line plus its time instead of clipping the time (it clips today). This is a behaviour change at default size; flagged in section 10.
- Narrow chips at accessibility sizes shed ornaments in order (2.8). This replaces my earlier "drop the time" rule, which was too narrow a fix.
- `@ScaledMetric` is used only where there is no fit inequality to protect (`hourHeight`, the 20 pt base of `minimumBlockHeight`, glyph slots, pill height, label hang and clearance). The two line heights and the floor derived from them are measured, because a ratio-scaled base can disagree with `UIFont.lineHeight` by a point or more (and `micro` is the rounded design). A test also pins the measured default values against the recorded 20.9 and 16.1 (tolerance 0.1) so an OS change is noticed.

### 2.4 Gutter hour labels

Requirement: no hour label truncates at any size, in Thai and English, 12 and 24 hour.

- The label is `Text(mark, format: .dateTime.hour())` in a frame of `gutterWidth - 8`, trailing aligned. Keep the format; it is the one the hour rules already use.
- **The gutter is sized from the label, between 52 and 72 pt.** `GutterMetrics.choose(single: [CGFloat], stacked: [CGFloat]?, pill: CGFloat) -> (width: CGFloat, form: .single | .stacked | .scaled(factor))`, where each array holds the measured width of all 24 labels in that form (stacked is nil for 24 hour locales), and `pill` is the widest pill string. The rule, in order: let `need(w) = ceil(w) + 12` (the 8 pt gap to the rule and 4 pt of padding). If `max(need(single.max), pill + 8 + 4) <= 72` the form is `.single` and the width is `max(52, that)`. Else if `stacked` exists and `max(need(stacked.max), pill + 12) <= 72` the form is `.stacked` and the width is `max(52, that)`. Else width 72 and `.scaled(factor)` with `factor = (72 - 12) / single.max` (never below 0.6). Never an ellipsis: `lineLimit(1)` for single and scaled; stacked has two lines by construction.
- Why not a scaled 52: the plan's `@ScaledMetric` gutter would be about 96 pt at `accessibility1` (estimate), 24 percent of a 393 pt screen, for an English label that needs about 70 (estimate, "12 PM" in caption2 rounded at about 20 pt). That 26 pt matters in a three-column cluster (2.8). A measured gutter also covers Thai, where a scaled constant would be a guess.
- The measurement is made once per (locale, hour cycle, size category) in the view layer, with `NSString.size(withAttributes:)` on a `UIFont.preferredFont(forTextStyle: .caption2)` rounded variant at the capped category, plus 2 pt tolerance per string, and handed to the pure function. QA's test calls the same view-layer measurement and asserts the chosen width and form fit.
- Locales and hour cycles in the test: `en_US` 12 hour; `en_GB` 24 hour; `th_TH` 24 hour (the Thai default, and the likelier phone setting); `th_TH` 12 hour. Build the last with `Locale.Components(languageCode:languageRegion:hourCycle:)`, not by hand-written strings. **I do not know what Thai 12 hour labels render as** (the day-period words in Thai are long), and I expect the stacked or scaled form to be the one that fits. The acceptance is the measurement, not my guess.
- The now pill sits in `gutterWidth - 4` and its text is `NowPillText` ("9:50", no period). It is an input to the gutter rule above, so the gutter is wide enough for the widest pill string ("23:59" and "12:59") plus `2 * Spacing.xxs` of padding; `minimumScaleFactor(0.7)` stays as a safety net only.
- If a hidden-label case (`isUnderNowPill`) hides a label, nothing else changes.

### 2.5 Matrix: expected chip density and heights

Under the single cap, `accessibility3` and `accessibility5` equal `accessibility1`. The matrix exists to prove it. QA fills the measured columns; the "expected" density cells are the acceptance.

The second column is `xxxLarge`, not `large`: `large` **is** the default on iOS, so "default and large" would be one column. `xxxLarge` is the largest non-accessibility size and the first at which the scaling is visible.

| Size category | `hourHeight` | Gutter | Pill | 15 min block | 30 min block | 60 min block |
|---|---|---|---|---|---|---|
| default (`large`) | 64 | 52 (the floor; the label needs less) | 20 | `titleOnly`, drawn 19 | `single`, drawn 31 | `full`, drawn 63 |
| `xxxLarge` | measured | measured, 52 to 72 | measured | `titleOnly` | `single` | `full` |
| `accessibility1` | about 118 (estimate) | about 70 for `en_US` 12 hour (estimate), never over 72 | about 37 (estimate) | `titleOnly`, drawn about 36 | `single`, about 58 | `full`, about 117 |
| `accessibility3` | same as `accessibility1` | same | same | `titleOnly` | `single` | `full` |
| `accessibility5` | same as `accessibility1` | same | same | `titleOnly` | `single` | `full` |

Intermediate lengths are not in the matrix but the same rule decides them: 45 minutes is `full` and 40 minutes is `single` at every size, because the thresholds and the earned heights scale together.

By construction (2.2): `hourHeight` is at least as large as either style's ratio times 64, and the floor and thresholds come from measured lines, so 15 minutes stays `titleOnly` (the floor), 60 stays `full` and 30 stays at least `single`. That 30 minutes is **not** `full` is an upper bound I cannot get by construction, so it is checked by the test (`density(minutes: 15/30/45/60)` per category), not asserted from memory.

### 2.6 The now pill, the top inset, and who owns the 24 pt anchor

- `nowPillHeight` scales (2.2) and the pill is a capsule of that height holding one line, so the pill no longer squashes the line at `accessibility1` (today a 20 pt pill holds a 29.6 pt line only by `minimumScaleFactor`). Keep `minimumScaleFactor(0.7)` as a width safety net only.
- `pillCoversLabel(hourY:nowY:pillHeight:clearance:)` takes the two scaled values: `abs(hourY - nowY) < pillHeight / 2 + clearance`. At every size that is 15 minutes either side of the hour (16 pt at default), so the existing test keeps its meaning and gains one case per scaled size.
- **Top inset.** The content gets a top inset of `max(Spacing.sm, ceil(nowPillHeight / 2))`: 12 at default (the value E5b section 4.3 already specifies), and about 19 at `accessibility1` (estimate). It is added outside the grid's zone and overlay modifiers so `y(for:)` does not move. It also clears the first hour label (`labelHang` is about 9 at `accessibility1`).
- **The 24 pt anchor** (the E6 paragraph in the plan) is E5b section 4.3's `targetY` rule and needs `ScrollPosition`, which the canvas does not use yet. **E4 does not rebuild it.** E4 supplies the scaled inputs (the pill height, the inset formula) and the acceptance: with `BLOCKEY_NOW` at 10:20, 15:30 and 21:00, at default and `accessibility1`, the now-line is 24 pt (give or take 2) below the header's bottom hairline and the pill's top edge is at least 4 pt below it. At `accessibility1` the pill's top is about 24 - 18 = 6 pt below the header (estimate), so 24 holds at every capped size and needs no scaling.
- If E5b has not merged when E4 is built, the anchor acceptance cannot be met and is deferred to #29, tracked on that issue. The plan lists it under E4 and the merge order puts "E5" before E4, but only E5a is on the branch. Owner question 3 asks for E5b first.

### 2.7 No meeting hidden

Scaling alone does not satisfy "no meeting is hidden", and the failure exists at default size today.

- Failure: a 5 minute meeting 09:00 to 09:05 earns 5.3 pt and is drawn 20 pt (19 after the hairline). A block starting 09:05 is in a different cluster (`start >= clusterEnd`), so it is full width, starts 5.3 pt down, and has `.zIndex(1)`: it covers the meeting's title. At `accessibility1` (min chip about 37) it covers nearly all of it.
- Fix: `TimelineLayout.columns(for:range:minimumDuration:)` with `minimumDuration` defaulting to 0 (so E5a's tests are unaffected), and the view passing **15 minutes**. For clustering and column choice only, an item's effective end is `max(end, start + minimumDuration)`. Real ranges are still used for overlap detection, the marker, the sheet and everything written.
- Why 15 and not `minimumBlockHeight / hourHeight`: that is 18.75 minutes at default, so two back-to-back 15 minute blocks (a common stack) would share a cluster and be drawn half width. At 15 minutes they stay in separate clusters and full width, because the effective end of the first equals the start of the second. 15 minutes is also the caption2-line quarter hour of 2.2, constant across sizes.
- Result: the 5 minute meeting and the 09:05 block sit side by side until 09:15. A 10 minute block next to a meeting that starts at +10 does the same. That is the intended cost, stated here so QA does not file it.

### 2.8 Narrow chips (three columns, accessibility size)

E5a named three columns, `single`, `accessibility1` as the case to check. Scaling makes it the worst case in the app, so it needs a rule and numbers. All figures assume a 393 pt wide screen (an assumption; QA also checks the narrowest device the simulator offers, 375 pt) and are estimates for the glyph slot:

| | Default | `accessibility1`, scaled 52 gutter (rejected) | `accessibility1`, measured gutter (chosen, about 70) |
|---|---|---|---|
| Canvas width after the gutter | 341 | 297 | 323 |
| Column width, three columns (`(width - 8) / 3 - 2`, from `columnFrame`) | about 109 | about 94 | about 103 |
| Left for the title and time, after 8 leading padding, the 4 pt spine (`Stroke.spineWidth`), two 4 pt gaps, the glyph slot (20 and about 33), and the 28 pt strip | about 41 | about 13 | about 22 |

So at `accessibility1` a three-column editable `single` chip cannot show a glyph and a readable title. The rule (accessibility sizes only, so default is unchanged and E3's anatomy is intact):

- Each density's content row is a `ViewThatFits(in: .horizontal)` ladder, tried in order, each candidate judged by the **ideal** (untruncated) width of its title: 1) glyph, title, time (`single`) or glyph, title, time under (`full`); 2) glyph and title, the time dropped; 3) title alone, the glyph dropped; the last candidate is allowed to truncate. A shed ornament is not lost information: the spine and fill still carry the category, the full title and time are one tap away in the sheet, and VoiceOver speaks all of it.
- Consequence: the glyph is drawn only when the title fits whole beside it, so the glyph and the title never overlap and the glyph never takes room a title needs. (The overlap in `e3-light-ax1.png` came from the fixed 20 pt slot against a scaled emoji; the scaled slot in 2.2 fixes that case, and the ladder fixes the narrow one.)
- The 28 pt strip is **not** shed: it is E5a's and holds the marker and the grabber.

Acceptance with numbers (screenshot, `BLOCKEY_EVENING` plus the demo meetings, three overlapping items, `accessibility1`, 393 pt): no glyph overlaps a title; no time overlaps a title; with a title under about 13 pt of room the chip shows spine and fill only plus a truncated title; a lone full-width `single` chip (about 297 pt of canvas, about 230 pt for the title and time) shows glyph, title and time. QA files nothing for a three-column title that truncates, which is expected and stated here.

### 2.9 Acceptance for section 2 (testable)

1. In `TodayView`, the cap is one `.dynamicTypeSize(...DynamicTypeSize.accessibility1)` on `TimelineCanvas(...)`; `grep -rn "maxTypeSize"` returns nothing; no `dynamicTypeSize` modifier remains inside `TimelineCanvas.swift` (the empty-day card and sheets are outside it).
2. For each of `large`, `xxxLarge`, `accessibility1`, `accessibility3`, `accessibility5`: a 15 minute block is `titleOnly`, 30 `single`, 45 and 60 `full`; and the `titleOnly` fit inequality of 2.3 holds; and the metrics at `accessibility3` and `accessibility5` equal those at `accessibility1`.
3. At `accessibility1` a 15 minute block's title and meeting lock are visible whole, with the glyph not overlapping the title (screenshot, light and dark, BLOCKEY_EVENING and the demo meetings).
4. Gutter: for the four locale and hour-cycle combinations in 2.4 and for default, `xxxLarge`, `accessibility1` and `accessibility5`, the chosen form fits for all 24 labels and the pill string fits.
5. Now pill: at `accessibility1` and `accessibility5`, with `BLOCKEY_NOW` 10:20, 15:30 and 21:00, the pill is fully visible (no clip by the header or the content top), after E5b; before E5b, with `BLOCKEY_NOW=00:10` (the pill is near the top of the content) it is fully visible, which tests the inset.
6. A 5 minute meeting followed by a block starting at its end shows both titles at default and `accessibility1`. Two back-to-back 15 minute blocks are each full width.
7. `ChipDensityTests` and `ChipLineHeightTests` are updated as in 2.3 and pass for every size category.

## 3. VoiceOver labels and values

### 3.1 How strings are built and localised

- **One pure helper**, `enum TimelineSpeech` in `Views/TimelineSpeech.swift` (Foundation only, beside `OverlapCopy`). Every string in this section comes from it, so a test can pin them and the chip, the free slot, the rotor announcement and the walkthrough cannot drift.
- **Narrow no-break space.** Since iOS 17 an `en_US` 12 hour time is formatted with U+202F (narrow no-break space) before "AM" and "PM", not an ordinary space. The elision step (point 3 below) removes the period symbol **and** any U+202F or U+00A0 beside it, and the helper's tests compare after replacing U+202F and U+00A0 with a plain space. Treat this as the first thing to check on the first test run: if the expected "9:30 to 10 AM" fails by one invisible character, that is why. The spoken output is unaffected.
- **Words are English literals.** There is no String Catalog (glob of the repo, section 1). "meeting", "block", "not movable", "to" and the rest are not localised, like every other string in the app. Whether to add a catalog before TestFlight is an owner question (question 4). Note for a Thai-language phone: VoiceOver would read English words in whatever voice the phone language selects. That is unverified and not solved here.
- **Times are formatter-built, never hard-coded.** `TimelineSpeech.range(_ range: TimeRange, calendar: Calendar, locale: Locale) -> String`:
  1. Make a `DateFormatter` with the given `calendar` and `locale`. The owner's Mac is Buddhist and tests must pass an explicit calendar (CLAUDE.md).
  2. Pick the template by the locale's hour cycle: 12 hour if `DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale)` contains `a` (the same test `NowPillText` uses). 12 hour: `setLocalizedDateFormatFromTemplate("j")` when the minute is 0, "jm" otherwise. 24 hour: always "jm" ("09:30", "10:00"; a spoken "10" would be ambiguous).
  3. In a 12 hour locale, if both ends fall in the same half of the day, remove the **first** end's day-period symbol (the formatter's `amSymbol` or `pmSymbol`) from its string and trim. Different halves keep both ("11:30 AM to 12:30 PM").
  4. Join with the word "to": "\(start) to \(end)".
- This yields the plan's strings in `en_US` 12 hour: 9:30 to 10:00 AM is "9:30 to 10 AM", and 2:00 to 3:00 PM is "2 to 3 PM". The user's 12 or 24 hour setting (Settings, General, Date and Time) flows through `locale`, because the view passes `.autoupdatingCurrent`.
- A single time ("Now", the free slot start) uses `TimelineSpeech.time(_:calendar:locale:)`, the same template rule without the elision.
- **Durations** reuse `SpokenDuration.text(minutes:)`. **Lists** (several all-day events) use `ListFormatter.localizedString(byJoining:)`, which localises "and".
- **Titles:** a blank title or "(no title)" (what `Block.init(event:)` writes) is spoken "Untitled" in a label, and "an event" inside a sentence (`OverlapCopy.name`, unchanged).
- Tests pin `en_US` (12 hour), `en_GB` (24 hour) with exact strings; for `th_TH` they assert shape only (contains " to ", no Latin "AM" or "PM" in the 24 hour case), because I cannot verify Thai output.

### 3.2 The strings

| Element | Label | Value | Traits and hint |
|---|---|---|---|
| Meeting (fixed event) | "Standup, meeting" | "9:30 to 10 AM, not movable" | None. VoiceOver reads "Standup, meeting, 9:30 to 10 AM, not movable". |
| Untitled meeting | "Untitled, meeting" | as above | None. |
| Block | "Deep work block" when the title equals the category title (case-insensitive); otherwise "Write the post, Deep work block". Pattern: "{title}, {category} block". The category title is `catalog.style(slug).title`, so custom names read right ("Gym block"). | "2 to 3 PM", then `OverlapCopy.spokenSuffix` (", overlaps Design review"), then ", not movable" if `!isEditable` | `.isButton`. Hint "Opens the block to edit it". |
| Block, done (A3a) | "{block label}, done" | as above | Reserved: no data exists yet (ADR 008 markers are not in the code), so only the pure function is built and pinned now. A3a wires `isDone`. |
| Block over a meeting | as Block | "2 to 3 PM, overlaps Design review"; two: ", overlaps Design review and 1 more" | The suffix is E5a's `OverlapCopy.spokenSuffix`, unchanged: it says "event" (not "meeting") for an untitled one ("overlaps an event"), as E5a decided. Meeting chips keep "meeting". |
| Free slot | "Free slot, 45 minutes" | "1:15 to 2 PM" | `.isButton`. Hint "Opens the new block form". |
| Free slot while armed | "Free slot, 45 minutes" | "1:15 to 2 PM" | `.isButton`. Hint: Places "{task title}" here (curly quotes). The canvas gains `armedTitle: String?`. |
| All-day banner | "All day" | "Holiday and Exam week" | One combined element, icon hidden. The visual line stays one line at default and may wrap (`lineLimit(nil)`) at accessibility sizes. |
| Now line | "Now" | "2:41 PM" | Static text. The pill's visual stays `accessibilityHidden`; the whole `HStack` becomes one element, `.accessibilityElement(children: .ignore)`. |
| Day header | **E5b's element** (E5b section 3.5): label "Day", value "Tuesday 16 December, 3 blocks, 4 hours free", adjustable (swipe up for the next day, down for the previous), hint "Swipe up for the next day, down for the previous day" | E4 owns only the **spoken summary** string, `TimelineSpeech.summary(...)`, which E5b's value uses: the " · " separator becomes ", ", "4h free" becomes "4 hours free", "45 min free" becomes "45 minutes free" (E5b writes "4h free"; **"4 hours free" wins**, because VoiceOver reads "4h" as "4 h"). If E5b has not merged, E4 ships a stand-in (below), not a second design. |
| Gutter hour labels | hidden | | `accessibilityHidden(true)`. The time is in every element's value. |
| Resize zone, marker | hidden (already) | | Actions replace the grabber. |

**Header stand-in until E5b merges** (a smaller version of the same element, so E5b replaces it rather than fighting it): the title `Text` gets `.accessibilityLabel(<day title>)`, `.accessibilityValue(<spoken summary>)` and `.accessibilityAddTraits(.isHeader)`, and the summary `Text` is `.accessibilityHidden(true)`. This works at default and at accessibility sizes, where the title sits in the chevron row and the summary on its own row below: the label and value live on the title, and the summary row is hidden, so there is one stop either way. The chevrons and the "Today" button stay separate controls. E5b's adjustable element then replaces the title element's label ("Day") and adds the adjustable action; nothing else changes.

Where each string is applied:

- `FixedEventChip`: replace `.accessibilityLabel` and `.accessibilityValue` with `TimelineSpeech.meetingLabel/meetingValue`. This moves "not movable" into the value, which is what puts it last as the plan wants. **This changes E3's label** ("Standup, meeting, not movable"); no test pins it that I found, but QA greps `BlockeyTests` for the old string.
- `BlockChip`: label from `TimelineSpeech.blockLabel(title:categoryTitle:isDone:)`, value from `blockValue(range:overlaps:isEditable:)`. The chip's `displayRange` keeps feeding the value, so a drag in progress speaks the live range.
- `freeSlotElements` and `gapLayer`: the strings above. The two share one function so they cannot disagree.
- `nowIndicator`: new element.
- `TodayView.allDayBanner` and `dayHeader`: the combined elements.

### 3.3 Acceptance for section 3

1. `TimelineSpeech` tests in `en_US` and `en_GB`: the meeting reads exactly "Standup, meeting" plus "9:30 to 10 AM, not movable"; the block "Deep work block" plus "2 to 3 PM"; a block titled "Write" in a custom category "Gym" reads "Write, Gym block"; a block titled "Gym" in category "Gym" reads "Gym block"; 11:30 AM to 12:30 PM keeps both periods; 23:00 to the next midnight reads "11 PM to 12 AM" (both ends are in different halves, so no elision); and a range ending at midnight on a 23 or 25 hour day produces a non-empty string with no crash.
2. The same strings come from every site (chip, rotor announcement, free slot): a grep for `timeRangeText(` in an `accessibilityValue` or `Announcement` finds none.
3. No string in `TimelineCanvas.swift` contains a hard-coded time ("AM", "PM", digits followed by ":").
4. Phone (CP5, section 7): the strings are heard as written.

## 4. Reading order

Goal: the day reads top to bottom in time, free slots and blocks interleaved, with the now line in its place.

### 4.1 Structure

```
header (outside the canvas, natural order): previous chevron, day header element (E5b's, or the stand-in in 3.2), Today button, next chevron, all-day element
canvas container (one accessibility container, label hidden from the rotor's name list):
    (hourGrid: accessibilityHidden(true), applied BEFORE .background/.overlay so the overlay is not hidden)
    overlays ZStack: .accessibilityElement(children: .contain)
        tapLayer (hidden), gapLayer, freeSlotElements, scheduleLayer (meetings, blocks), nowIndicator (now element)
```

- Apply `.accessibilityHidden(true)` to `hourGrid` **before** `.background(alignment: .topLeading) { zones }` and `.overlay(...)` in `TimelineCanvas.body`. Modifier order matters: after the overlay it would hide the overlay's contents.
- `.accessibilityElement(children: .contain)` on the overlays `ZStack` makes the day's items one container, so `accessibilitySortPriority` is evaluated among them and not against the header's controls or the state notices. I could not run VoiceOver, so this is the specified structure and the first thing the phone walkthrough checks (section 7, step 4). **Fallback if the order is wrong on the phone:** replace the priorities with `accessibilityChildren` on the container fed by one sorted `ForEach`. That gives exact order but gives every child the container's frame (touch exploration no longer lands on a single chip), so it is the second choice.
- Hiding the hour labels removes the only elements at priority 0 that tied with the first item. This is the likely cause of "reads gaps first" or "reads all hours first" that the Today-first spec flagged as unchecked.

### 4.2 Order, ties and overlaps

`readingPriority` (larger reads first) becomes:

```
priority = -(secondsFromVisibleStart) - rank * 0.25 - column * 0.01
rank:  meeting 0, block 1, free slot 2, (now: see below)
now:   -(secondsFromVisibleStart(now)) - 0.1
```

- Same start: a meeting reads before a block (the fixed thing defines where you cannot plan), then by column left to right. A free slot cannot share a start with an item (it starts where busy time ends).
- The now line is placed at its own time. An item that started before now reads before it; an item that starts after reads after. So the user hears "...Design review", "Now, 11:40 AM", "Free slot, 20 minutes...".
- **Overlapping elements** (a block over a meeting, or three stacked meetings): each is its own element, read in start order by the rule above. The block's value names what it overlaps (3.2), so the user is told without having to land on the meeting. Side-by-side columns are not read column by column.
- All values are `Double`, safe to 86,400 seconds with these decimals.
- During a drag the dragged chip's priority uses its **stored** start, so the order does not reshuffle mid-gesture.

### 4.3 Acceptance

1. `TimelineSpeech.readingPriority(...)` is a pure function with tests: earlier is larger; same start puts meeting above block above higher column; a slot sits between its neighbours; now sits between items either side of it; a 23 and 25 hour day orders correctly (priorities use elapsed seconds).
2. Swiping right through the day on the phone hears no hour label ("9 AM" alone), only items, free slots and the now line, in ascending time (CP5, step 4).

## 5. Rotor actions on a block

Four named custom actions, offered in VoiceOver's Actions rotor (swipe up or down on the focused block). Plus the default activation (double tap), which opens the sheet as today.

### 5.1 Which blocks get them

Exactly the blocks that can be dragged: `canMoveOrResize(block)` (editable and wholly inside the selected day). A recurring block, a block that crosses midnight, a fixed event, and any block while a task is armed get **no** actions; the default action still opens the sheet (where a block that crosses midnight stays fully editable, E5a R0.2). While armed, `onSelectBlock` does nothing, so the actions are withheld too: `armedDuration != nil`.

### 5.2 Names, order and rules

| Order | Action name | Effect | Refused when |
|---|---|---|---|
| 1 | "Move 15 minutes earlier" | start and end move back 15 minutes | the new start is before the start of the calendar day |
| 2 | "Move 15 minutes later" | start and end move forward 15 minutes | the new end is after the end of the calendar day |
| 3 | "Make 15 minutes longer" | end moves forward 15 minutes | the new end is after the end of the day, or the new length is over 480 minutes |
| 4 | "Make 15 minutes shorter" | end moves back 15 minutes | the new length is under 15 minutes |

Decisions and why:

- **Fixed 15 minute step, no snapping.** The drag snap setting is 5, 10, 15 or 30 minutes. A fixed step is predictable for a user who cannot see the grid, and exact arithmetic means a block that is off-grid (a Calendar.app edit, stray seconds) is moved by exactly 900 seconds and keeps its seconds. This is a deviation from "the same as drag" in one respect (no snap) and not in any rule.
- **Bound: the calendar day, not `visible`.** Drag uses the day intersected with `visible` (`dayBounds`). A VoiceOver user cannot perceive `visible`, which is usually the planning window plus busy time; refusing a move at 9 PM because the grid happens to end there would be a refusal for a reason they cannot see. The canvas already extends `visible` after a write. This deviates from `dayBounds` and is flagged in section 10.
- **480 minute ceiling on "longer".** The plan asks for it and the sheet has it (`sheetCeilingMinutes`); `snappedResize` deliberately does not (a drag is bounded by the day). I keep both as they are: the rotor cap exists because "longer" can be repeated without limit. A block already over 480 (Calendar.app can make one) can still be made shorter, but not longer. **Decided, not an owner question:** drag stays as E5a built it (no 480 cap) so E5a is not reopened; the rotor's ceiling is a repeatable-action guard.
- **15 minute floor on "shorter"**, whatever the snap setting (drag's floor is `max(snap, 15)`; at snap 30 the drag floor is 30). The floor is a rule; the snap-30 floor is a consequence of the grid.
- **No partial steps.** At 00:10 "Move earlier" is refused, not clamped to 00:00. Refusing is predictable and the user is told the reason. The drag clamps because a finger shows the result continuously.
- **Overlap with a fixed event is allowed** (E5a policy). The action does not consult meetings to refuse. The result speaks the overlap, and the drop haptic fires `.warning` through the same `commit`.

### 5.3 The write path (nothing new)

The actions call the **same** `commit(_:to:)` that drag and resize call, so the haptic, the midnight gate and `onMove` (and so `perform`, `reload` and the error banner) are shared. No second write path, no second gate. Today `commit` returns `Void` (it returns early on a failed write); it changes to `@discardableResult ... -> Bool`, true only when the write happened, so the rotor knows whether to announce success. Drag and resize ignore the result.

New pure function in `Scheduling/ManualEdit.swift`, tests first:

```
enum AccessibilityNudge: CaseIterable { case earlier, later, longer, shorter }
enum NudgeRefusal: Equatable { case startsBeforeMidnight, endsAfterMidnight, tooLong, tooShort }
enum NudgeOutcome: Equatable { case changed(TimeRange), refused(NudgeRefusal) }
static let nudgeMinutes = 15
static func nudge(_ nudge: AccessibilityNudge, original: TimeRange, calendar: Calendar) -> NudgeOutcome
```

- The day is the one that contains `original.start` (the same `dayRange` the other functions use, so a 23 or 25 hour day is right and the end is the half-open next midnight: 22:45 to 23:45 later is 23:00 to 24:00, allowed).
- Arithmetic is `addingTimeInterval(900)` on the stored range, so seconds survive.
- `longer` reports `endsAfterMidnight` when the room to midnight is under the new length, and `tooLong` only when the room allows it but the new length exceeds `sheetCeilingMinutes`. A block over 480 minutes: `longer` is `tooLong`.
- It never looks at meetings.

### 5.4 Spoken text

Built by `TimelineSpeech`. The range is the new range; `suffix` is `OverlapCopy.spokenSuffix` against `blockingFixed`, empty when none.

| Outcome | Spoken |
|---|---|
| Moved (earlier or later) | "Moved to 2:15 to 3:15 PM" + suffix |
| Longer or shorter | "Now 1 hour 15 minutes, 2 to 3:15 PM" + suffix |
| Moved onto a meeting | "Moved to 11 AM to 12 PM, overlaps Design review" (warning haptic as drag) |
| Refused, earlier | "Can't move earlier. It would start on the day before." |
| Refused, later | "Can't move later. It would end after midnight." |
| Refused, longer, midnight | "Can't make it longer. It would end after midnight." |
| Refused, longer, ceiling | "Can't make it longer. 8 hours is the longest." |
| Refused, shorter | "Can't make it shorter. 15 minutes is the shortest." |

The "8 hours" is `SpokenDuration.text(minutes: ManualEdit.sheetCeilingMinutes)`, not a literal. No refusal blames the user ("It would end after midnight" is a fact about the block).

### 5.5 Announcement, focus and the moving frame

- **Mechanism: `AccessibilityNotification.Announcement`**, the same as the sheet's midnight error and the banner. Refusals produce no value change, so they need an announcement regardless; using it for success too gives one mechanism. To keep the announcement from being cut off by the value change that follows a successful move (the chip's value is the new range), post it as an `AttributedString` with `accessibilitySpeechAnnouncementPriority = .high`. The value is also updated, so a user who moves focus away and back hears the current range. I could not run VoiceOver, so **double speech** (the announcement, then the value read again) is the first thing the walkthrough checks; if it happens, drop the announcement for success and keep it for refusals.
- **Do not post a second announcement when the write fails.** `onMove` returns `false` when `perform` caught an error, and `perform` has already shown a banner that announces itself once per id. The rotor posts only on success (`commit` succeeded) and on a `ManualEdit` refusal (which never reaches `onMove`).
- **Focus after a move.** The element's frame changes (its `y` offset and, after `reload`, its `Block` value), and `Block.id` (the EventKit identifier) may not survive an edit. Two changes:
  1. A pure `Block.stableKeys(for items: [Block]) -> [String]` (in `Calendar/Block.swift`) gives each item a key for the day: the token uuid string when it is **unique among that day's items**, otherwise the item's `id`. `scheduleLayer`'s `ForEach` and the focus state use it, so view identity survives a time edit. The uniqueness check matters: the token is user-editable from Calendar.app (CLAUDE.md), and a duplicated event very likely copies the whole url (unverified), so two blocks can share a uuid. A shared key would make `ForEach` drop one chip, which is a hidden block, and would confuse the focus state. Test: two blocks with one token uuid get their `id`s, and a lone block gets its uuid.
  2. `@AccessibilityFocusState private var focusedKey: String?` in the canvas. Each block chip carries `.accessibilityFocused($focusedKey, equals: key)`, where `key` is that block's entry from `Block.stableKeys(for:)`. After a successful action, set `focusedKey = key` on the next main-actor turn (after `reload()` has run, which `perform` does synchronously).
  Expected: focus stays on the same block at its new position, and the next swipe right goes to what follows it in time. If the block is recreated and the focus lands on the container instead, the acceptance fails and the key approach is the thing to debug.
- A refusal changes nothing, so focus does not move.
- The stored order of the rotor's other actions and the default activation are unchanged by a move.

### 5.6 Acceptance for section 5

1. `ManualEdit.nudge` tests, with explicit calendars (`America/New_York`, Buddhist, and one default):
   - later: 14:00 to 15:00 gives 14:15 to 15:15; earlier from 00:00 to 01:00 is `startsBeforeMidnight`; earlier from 00:10 is `startsBeforeMidnight` (no partial step);
   - later: 22:45 to 23:45 gives 23:00 to 24:00; 23:00 to 24:00 later is `endsAfterMidnight`;
   - longer: 22:00 for 105 minutes gives 120 (ends at midnight); 22:00 for 120 is `endsAfterMidnight`; 8:00 for 465 minutes gives 480; for 480 is `tooLong`; for 470 is `tooLong`; a 30 minute block at 23:45 is a `longer` that is `endsAfterMidnight` (not `tooLong`);
   - shorter: 30 gives 15; 15 is `tooShort`; 20 is `tooShort` (20 - 15 = 5, under the floor);
   - 2027-03-14 and 2027-11-07 in `America/New_York`: a block ending at the real end of the day (23 and 25 hour days) cannot move later;
   - stray seconds: 14:00:30 to 15:00:30 moved later is 14:15:30 to 15:15:30; the function never reads a meeting list.
2. The copy tests in 5.4 for `en_US`.
3. Grep: every `calendars.update(` is reached through `ManualEdit`; the rotor calls `commit`, not `onMove` directly (QA adds this to the E5a grep).
4. Phone (CP5 step 5): all four actions on a block, a refusal at each edge, and a move onto a meeting speaking the overlap and buzzing a warning; focus stays on the block.

## 6. Resize handle

### 6.1 What the plan asks and what is possible

Plan: "hit area at least 44 x 44 without covering short blocks; blocks shorter than 30 minutes have no resize gesture." E5a (section 5, built) already has: no grabber and no gesture under 30 minutes (decided from the stored duration), a 28 pt trailing strip, a 20 x 3 grabber, and a zone 44 wide and `min(44, drawn / 2)` tall, inside the chip only. That is the answer to both halves, and I keep every one of E5a's numbers.

The conflict is only that the zone is 44 tall only when the drawn chip is 88 pt or more. The zone cannot be taller on a shorter chip without covering more than half of it (the move and tap area), or reaching into the next chip or the 1 pt seam.

### 6.2 What E4 changes about the zone: nothing in points, one thing in effect

Because `hourHeight` now scales with the text, the minimum length that earns a full 44 pt tall zone is shorter at large sizes:

| Size | Chip drawn height at 60 min | Zone at 60 min | Length for a full 44 x 44 |
|---|---|---|---|
| default | 63 | 44 x 31.5 | about 84 minutes (88 pt drawn), so 90 minutes on the 5 minute grid |
| `accessibility1` (estimate) | about 117 | 44 x 44 | about 45 minutes and up |

Blocks of 30 to 44 minutes at default (31 to 46 pt drawn) get zones of 44 x 15.5 to 44 x 23. Below those, the 44 pt routes are the sheet's length chips (44 pt tall, E5a) and the rotor actions (VoiceOver and Switch Control). That is what E5a section 5.3 already said; E4 adds the rotor as the second route.

### 6.3 Hidden from VoiceOver

Verified in the code: `resizeZone` has `.accessibilityHidden(true)` and the marker too. Actions replace the grabber. No change. Acceptance: with VoiceOver on, no stop is spoken for the zone or the grabber (CP5 step 4).

### 6.4 The proposed amendment (owner question 2)

Replace the plan's sentence with: "Given the resize handle, when measured, then its hit area is 44 pt wide and as tall as the block allows up to 44 pt, inside the block only; blocks shorter than 30 minutes have no resize gesture; and every block can be lengthened or shortened by a control at least 44 pt tall (the sheet's length chips and the VoiceOver actions)."

## 7. VoiceOver walkthrough for the owner's phone (CP5)

About 20 minutes. Needs: VoiceOver on (Settings, Accessibility, VoiceOver), Blockey on **Today** with at least one meeting, one Blockey block, a free gap of 30 minutes or more, one all-day event if you have one, and at least one task in the inbox. Phone language English. Strings below use the demo data's shape; your own titles and times will differ, so compare the **pattern**. Say what you heard out loud or record it. The 12 or 24 hour setting changes the time words (24 hour reads "09:30 to 10:00"), which is correct.

Pass wording: "Heard exactly the pattern, in this order". Fail wording: "Heard X, expected Y at step N". File each failure as an issue titled "VO: step N, heard X, expected Y", linked to #14.

| Step | Do | Expected speech | Pass when |
|---|---|---|---|
| 1 Header | Touch the top left, then swipe right one item at a time | (streak, only if you have one) / "Inbox, 3 tasks, button, Opens your saved tasks" / "More, button" / "Previous day, button" / the day element: **with E5b merged** "Day, Tuesday 16 December, 3 blocks, 4 hours free, adjustable, Swipe up for the next day, down for the previous day"; **stand-in** "Today, 3 blocks, 4 hours free, heading" / "Next day, button" | The day title and summary are **one** stop; the summary says "4 hours", not "4 h". With E5b: swipe up on it, the day changes. |
| 2 All day (if present) | Swipe right | "All day, Holiday" (two: "All day, Holiday and Exam week") | One stop; no "calendar" icon word. |
| 3 Timeline entry | Swipe right | The first item of the day, never an hour label ("9 AM") | No bare hour is spoken anywhere in steps 3 to 7. |
| 4 A meeting | Swipe to a meeting | "Standup, meeting, 9:30 to 9:45 AM, not movable" | Word order is title, "meeting", time, "not movable". No hint, no "button". |
| 4b Order | Keep swiping through the whole day | Items ascend in time; the now line reads "Now, 10:20 AM" between the items either side of it; free slots sit between blocks and meetings in time order | Not all free slots first, not all hours first, now in the right place. |
| 5 A block | Swipe to a block | "Write, Deep work block, 9:45 to 10:30 AM, button, Opens the block to edit it" (when the title equals the category: "Deep work block, ...") | Category name is the one on screen, including a custom one. |
| 5b Actions | Swipe up once, twice, three, four times | "Move 15 minutes earlier" / "Move 15 minutes later" / "Make 15 minutes longer" / "Make 15 minutes shorter" | Four actions in that order, nothing else. No "resize" or "grabber" stop. |
| 5c Move | Choose "Move 15 minutes later", double tap | "Moved to 10 to 10:45 AM" | Spoken once (not twice). Focus is still on the block: swipe right goes to the next item in time, not to the top of the screen. |
| 5d Overlap | Move it onto a meeting | "Moved to 11 to 11:45 AM, overlaps Design review" | A firm haptic; the next read of the block says the overlap. |
| 5e Refusals | Move a block to the day's end, "later" repeatedly; shorten a 15 minute block | "Can't move later. It would end after midnight." and "Can't make it shorter. 15 minutes is the shortest." | The reason is spoken, the block does not move, focus stays. |
| 5f Default | Double tap the block | The block sheet opens ("Write", the title, as the sheet's heading) | Focus lands inside the sheet. |
| 6 A free slot | Back on the timeline, swipe to a free slot | "Free slot, 45 minutes, 1:15 to 2 PM, button, Opens the new block form" | Duration, then time, then button and hint. Double tap opens the New block sheet. |
| 7 Inbox | Go to the toolbar, activate the inbox button, then pick a task | The sheet reads as "Inbox"; a task row; after picking it, "Then tap a slot on the day"; slots now read "Free slot, 45 minutes, 1:15 to 2 PM, button, Places "Write the launch post" here" (curly quotes) | The armed slots say what they will place. Double tap on a slot places it, and the banner is announced once. |
| 8 Plan sheet | Activate "Add my Workday" (turn "Skip plan preview" off if it is on) | "Now planning today" and a sheet titled "Plan today", sections "On your day" and "Goes to your inbox" as headings, each row read with its time | The sheet announces itself and its section headings are headings. Confirm button speaks its hint if disabled. |
| 9 Day change | Chevrons: "Next day", then "Today"; with E5b, also swipe up and down on the day element | The new day is announced or the element speaks its new value | (E5b owns the announcement; skip the speech check if not merged.) |

**Large-text pass, same session** (Settings, Accessibility, Display and Text Size, Larger Text, on, slider to the right). Check at the default, the largest non-accessibility size, then `accessibility1`, and once at the maximum:

1. A 15 minute, a 30 minute and a 60 minute block show title (and time for the longer two) with no clipped line and the emoji beside, not over, the title.
2. "9 PM", "12 AM" (or the 24 hour equivalents) in the left column are whole at every size; at the maximum the screen looks like `accessibility1` on the canvas and the sheets are larger.
3. Open Today at a time near the top of the planning window: the red now pill is whole (see the E5b note in 2.6).
4. A 5 minute meeting followed by a block still shows both titles (use your own, or Calendar to add one).
5. Open a block: the sheet is at the largest size and every control reachable.

## 8. Build checklist

Order: pure logic first with tests first, then views, then demo flags.

### 8.1 Pure logic (tests first; each item lists the tests it needs)

`Scheduling/` (time arithmetic only, per the architect's R1):

1. `ManualEdit.nudge` and the three enums (5.3), with the tests in 5.6 item 1. `backend-engineer`.

`Views/` (Foundation-only, tested, like `FreeTimeTap` and `OverlapCopy`):

2. `ChipDensity.init(height:lines:)`, `ChipLines`, the `titleLineLimit` rule, and `TimelineMetrics` (the scaled base values as a plain struct built from supplied ratios, so the arithmetic is testable without a view). Tests: defaults give 46 and 30; the fit inequality for each of five size categories using `UIFont` line heights; density for 15, 30, 45 and 60 minutes per category; monotonic; the measured bases equal the constants within 0.1. Update `ChipDensityTests` and `ChipLineHeightTests` (replace `titleOnlyIsCappedBecauseAccessibility1DoesNotFit`).
3. `TimelineLayout.columns(for:range:minimumDuration:)`. Tests: default 0 leaves every existing result unchanged; a 5 minute meeting and a block at its end share a cluster at 15; two back-to-back 15 minute blocks do not; a 10 minute item then an item at +10 shares one.
4. `GutterMetrics.choose` (2.4) and the `DynamicTypeSize` to `UIContentSizeCategory` mapping. Tests: the three forms and the 52 and 72 clamp; the four locale and hour-cycle combinations measured at default and `accessibility1` (fit asserted); the mapping covers every case.
5. `pillCoversLabel(hourY:nowY:pillHeight:clearance:)`. Tests: the existing cases plus 15 minutes either side at a scaled `hourHeight`.
6. `TimelineSpeech` (3.1 and 3.2, 4.2, 5.4): `range`, `time`, `meetingLabel/Value`, `blockLabel/Value`, `freeSlot`, `allDay`, `now`, `headerValue`, `readingPriority`, `moved`, `lengthChanged`, `refusal`. Tests in section 3.3 and 4.3; `en_US` and `en_GB` exact, `th_TH` shape.
7. `Block.stableKeys(for:)` (in `Calendar/Block.swift`, pure). Tests: token uuid for a lone block; `id` for a fixed event or a tokenless block; two blocks sharing one uuid both get their `id`; the keys of a day are unique.

### 8.2 Views (`frontend-engineer`)

1. `TodayView`: the single cap on `TimelineCanvas(...)` (2.1); pass `armedTitle`; the header stand-in (3.2) unless E5b is merged, then E5b's element fed by `TimelineSpeech.summary`; the all-day element, wrapping at accessibility sizes.
2. `TimelineCanvas`: `@ScaledMetric` set into `TimelineMetrics` and passed to chips; remove `maxTypeSize` and every `dynamicTypeSize` inside the file; gutter label forms; pill height, `pillCoversLabel` with scaled inputs, top inset formula; `columns(... minimumDuration: 15 * 60)`; `hourGrid` hidden before `.overlay`; overlay container; priorities; the now element; free-slot and chip strings; the four rotor actions on `blockView` (only when `canMoveOrResize` and not armed) calling `commit`; announcement; `@AccessibilityFocusState`; `ForEach` keyed by `Block.stableKeys(for:)`; `commit` returns `Bool`; `ViewThatFits` ladder for narrow chips (2.8); the gutter from `GutterMetrics.choose`.
3. `ChipMarkView`: slots from metrics (`glyphSlot`, `glyphSlotCompact`).
4. `BlockChip` and `FixedEventChip`: density from `ChipLines`; `single` as `ViewThatFits`; title line limit rule; strings.
5. Docs: `docs/design-tokens.md` section 1 (the cap sentence), `Typography.swift` line 6 comment, and `docs/sprint-2-plan.md` E4 acceptance 1 sentence if the owner accepts question 1.

### 8.3 Demo and test flags

- **Large sizes in the simulator.** `scripts/demo.sh` forwards `${BLOCKEY_EXTRA}` after its fixed flags, so a size is passed as an `-UIPreferredContentSizeCategoryName <category>` pair through it. Category identifiers (**unverified, check on first use**): `UICTContentSizeCategoryL` (default), `UICTContentSizeCategoryXXXL`, `UICTContentSizeCategoryAccessibilityM` (`accessibility1`), `...AccessibilityXL` (`accessibility3`), `...AccessibilityXXXL` (`accessibility5`). Alternative that does not need a launch argument: `xcrun simctl ui <device> content_size accessibility-medium` (also unverified). Do not add a second mechanism to `demo.sh`; document the one that works in `docs/` after first use.
- **Locale and hour cycle** for the gutter and the strings, also via `BLOCKEY_EXTRA` (unverified): `-AppleLanguages "(th)" -AppleLocale th_TH`, and `-AppleICUForce24HourTime YES` or `-AppleICUForce12HourTime YES`. Unit tests do not depend on these (they pass an explicit `Locale`).
- Existing flags that already cover most states: `-blockeyDemo` with `-blockeyNow`, `-blockeyEvening` (15, 30, 60, 90 minute blocks and a 15 minute block at 22:30), `-blockeyOverlap` (a block over Sprint planning), `-blockeyOpenBlock`, `-blockeyDayOffset`. Demo meetings include a 15 minute meeting (Standup, 09:30).
- **New flags needed** (one place, `DemoScenario`, `#if DEBUG && targetEnvironment(simulator)`, no real calendar): `-blockeyTinyMeeting` (a 5 minute meeting and a block starting at its end, for 2.7); `-blockeyAllDay` if none exists (check first: grep `allDay` in `seedDemo*`). Nothing else.
- Screenshots required for the review: default, `xxxLarge`, `accessibility1`, `accessibility5`; light and dark; BLOCKEY_EVENING and the demo meetings; `-blockeyTinyMeeting`; `BLOCKEY_NOW` 00:10, 10:20, 15:30, 21:00. A simulator screenshot is not accepted for emoji (Q5).

### 8.4 What only the phone can verify (cannot be done in the simulator)

- Everything spoken: strings, order, "Now" placement, the container and sort-priority structure, double speech after a rotor action, focus after a move, the rotor's action list, hidden hour labels, the grabber not being a stop.
- Haptics on a rotor move onto a meeting (`.warning`).
- Emoji beside the title at `accessibility1`.
- Thai strings and Thai 12 hour labels.
- `ViewThatFits` choices in the gutter, which depend on real text metrics (the simulator measures them correctly, but the Thai fonts differ on device).

QA review: `qa-engineer` runs the Dynamic Type matrix to `accessibility5` (the plan's Review line), the pure tests, and the greps in 5.6 and 2.9. I grepped `BlockeyTests` for "not movable": no test pins the meeting label, so the label change breaks none.

## 9. Impact table

| File | Change | Size |
|---|---|---|
| `Scheduling/ManualEdit.swift` | `nudge` and enums | S |
| `Views/TimelineSpeech.swift` (new) | all spoken strings and `readingPriority` | M |
| `Views/TimelineMetrics.swift` (new, or in `TimelineCanvas.swift`) | `ChipLines`, thresholds, gutter fit, pill rules | S |
| `Views/TimelineLayout.swift` | `minimumDuration` | S |
| `Views/TimelineCanvas.swift` | scaled metrics, cap removal, gutter, pill, inset, container, priorities, now element, rotor, focus, ids | L |
| `Views/ChipMark.swift` | slots from metrics | S |
| `Views/TodayView.swift` | cap, header and all-day elements, `armedTitle` | S |
| `Calendar/Block.swift` | `stableKeys(for:)` | S |
| `Models/DemoScenario.swift` | `-blockeyTinyMeeting` (and all-day if missing) | S |
| `BlockeyTests/` | section 8.1 | M |
| `docs/design-tokens.md`, `Typography.swift` comment, plan sentence | the cap rule | S |

Honest size: the plan says L at 4.0 owner hours. This is L and I do not see a way to cut it below that without breaking an acceptance line. If it must shrink, cut in this order: the `single` `ViewThatFits` (2.3), the stacked gutter form (keep the scale-factor fallback and the test), the second title line rule, the all-day element. Do not cut the cap placement, the scaled floor, `columns` footprint, the hour-label hiding, the strings, or focus.

## 10. Conflicts with E5a, and other things that change earlier work

**E5a conflicts: none in numbers.** E5a's strip (28), grabber (20 x 3), zone (44 wide, `min(44, drawn / 2)` tall), the 30 minute rule, the marker (16 pt, 10 pt mark), the sheet and `LengthChipRow` are untouched. Items that touch E5a-era code:

1. **Plan acceptance vs E5a (not a code conflict):** the literal 44 x 44 is not met below an 88 pt chip (section 6). Owner question 2.
2. E5a section 7.4's refusal text "Can't move past midnight." is **replaced** by the directional strings in 5.4.
3. `OverlapCopy.spokenSuffix` is unchanged and is reused. The block's spoken **value** moves from `timeRangeText` ("9:30 – 10:00 AM") to `TimelineSpeech.range`.
4. `pillCoversLabel` and `nowPillHeight` (an E5a-era `static let`, referenced by E5b's formula) become scaled and parameterised. E5b section 4.3's fixed 12 pt inset and 20 pt pill are superseded by `max(Spacing.sm, ceil(pill / 2))` and the scaled pill; at default they are the same numbers.
5. `BlockChip` overlay marker position uses `drawn < 24`. Under a scaled minimum the chip is never under 24 at `accessibility1`, and at default it is unchanged. Derive 24 as `Strip.markerDiameter + 2 * Spacing.xxs`, no change in value.
6. `TimelineLayout.columns` gains a parameter with default 0, so E5a's tests are unaffected.

**Earlier-work changes this story makes on purpose (E3 and E6):** the full threshold 47 to 46; `ChipDensity.maxTypeSize` and its test removed; the meeting chip's label order ("not movable" moves to the value); a 60 minute chip with a long title shows one title line plus time instead of clipping the time; the state notices at accessibility sizes are now capped at `accessibility1` as a side effect of the single cap.

## 11. What I could not verify

- Issue #14's text, and every measured font size except the three the repo's own comments record.
- Where `ScaledMetric` ratios differ from `UIFont` line-height ratios, and whether the rounded `micro` line matches the plain test font. The 1.0 pt tolerance and 1 pt headroom are my estimate of a safe margin.
- That `.dynamicTypeSize(...accessibility1)` on the `TimelineCanvas(...)` call is what the canvas's `@ScaledMetric` reads (documented SwiftUI behaviour for environment; not observed here).
- Whether `.accessibilityElement(children: .contain)` on the overlay `ZStack` makes sort priority behave as specified, and whether `accessibilityChildren` is needed (4.1).
- VoiceOver speech of any string, including whether "to" and the elision read naturally and whether `accessibilitySpeechAnnouncementPriority` prevents double speech.
- That `block.token?.id` survives a time edit and keeps view identity (the `ForEach` key) so focus holds.
- Thai output: 24 hour and 12 hour hour labels, the Thai formatter's range string, and how English words sound under a Thai VoiceOver voice.
- The simulator launch-argument names for size category and locale.

## 12. Open questions for the owner

1. **Freeze the canvas at `accessibility1`, or raise the cap?** The plan says both "scale to `accessibility5`" and "capped at `accessibility1`". I chose the cap (2.1): text and geometry both stop at `accessibility1`, and sheets and VoiceOver carry larger sizes. The cost is a user at `accessibility3` to `accessibility5` reads the canvas at `accessibility1` size. Raising it (say to `accessibility3`) would make a 12 hour day about 2.3 times longer to scroll than default at that size (estimate) and would need the header to follow. **Recommend: keep `accessibility1`**, and have the first Thai friend on a large setting tell you if it hurts.
2. **Amend the "44 x 44 handle" acceptance** to the wording in 6.4? It is not satisfiable literally below an 88 pt chip without covering the block, and the sheet chips and rotor give a 44 pt route. **Recommend: yes.**
3. **Build E5b (#29) before E4?** The 24 pt now-line anchor and the top inset are E5b's scroll rule, and E4's acceptance lists them. Only E5a is built. **Recommend: E5b first**, as the merge order says; otherwise defer the anchor line to #29.
4. **Add a String Catalog (Thai) before the TestFlight build?** Nothing in the app is localised, so a Thai-language phone reads English words with Thai-formatted times, and VoiceOver may use a Thai voice for English words. This is not an E4 task. **Recommend: decide it before TestFlight**, not in this story; it is the biggest remaining accessibility gap for the stated users.

**Decided by the designer, recorded so they are not re-asked:** narrow chips shed the time, then the glyph, at accessibility sizes (2.8); the rotor stops "longer" at 480 minutes while a drag keeps E5a's day bound (5.2); the rotor is bounded by the calendar day, not `visible` (5.2); the header element is E5b's and E4 supplies only the spoken summary (3.2); the gutter is measured, not a scaled 52 (2.4).

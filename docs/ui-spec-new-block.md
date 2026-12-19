# UI spec: the New block page (sprint 2 redesign)

Status: build spec for `frontend-engineer`. Owner-approved design in Figma file `wOVpatc7B5QA6tHwYr73OO`, page 2, frames `New block / Light` (41:408), `/ Length open`, `/ Start open`, `/ Overlap`, `/ Keyboard`, `/ Large text (AX1)`, `/ Dark`. Engineers cannot open Figma, so every number is here. A number marked **(mine)** is not in the mock and was chosen here; a number marked **(mock)** came from the brief. Branch `sprint-2`. Nothing in this document is built yet.

Replaces, in `docs/ui-spec-today-first.md`: section 1.4 (the sheet), the "Not in the sheet" paragraph after 1.5 (it said no start-time editing), and 1.3 step 3 ("never falls back to an overlapping time", true of the *default start* only, see 0.1). Sections 1.1 to 1.3 (how the sheet opens) and section 5 copy not listed in 11 are unchanged.

## 0. What this overturns, and what I chose

Verified against source on 2026-12-19. These are the places where the plan, the mock or an earlier spec disagrees with the shipped code.

### 0.1 Overlap is now allowed. This breaks the current Add path.

- `NewBlockSheet.add()` calls `planner.addBlockIfFree` (`Planning/DayPlanner.swift:731`), which **refuses any range that meets busy time** and returns `.conflict(nextFit)`. The whole conflict flow hangs on that refusal: `settle`, `noRoomLeft`, `PlanCopy.conflict`, the footer notice.
- The mock lets a clash through, with a warning. So Add needs a **new planner method with no busy check** (4.7), written test first. `addBlockIfFree` and its conflict flow are deleted, not left beside it (8.3).
- The length cap also changes. Today it is the free room (`DaySchedule.fitMinutes`, `CustomLength.maximum(availableMinutes:)`, the fit note, `shortenedTo`). A clash must never disable a length, so the cap becomes `ManualEdit.maxMinutes(start:calendar:)` (room to midnight, capped at 480, rounded down to 5), exactly what `BlockDetailSheet` uses (`BlockDetailSheet.swift:68`).
- The CLAUDE.md headline rule ("fixed events always win") says "Automatic placement (stamping, fill-day) must never overlap". It does not cover a manual add. The **default** start still comes from `DaySchedule.firstFreeSlot` and never overlaps; an overlap can only come from the person moving the start or length. Nothing about the bottom bar's "Add a block", tap-a-gap, stamping or fill-day changes.
- Never silent: see 1.6 (the overlap line) and 3.5 (Add refuses to write a clash the person has not been shown).

### 0.2 Legal range: **the calendar day, not before now.** (Choice made; owner to confirm, Q1.)

The shipped Add gate is `NewBlockPlacement.check`, which requires `plannableWindow.contains(chosen)`, the **whole range** (`TodayFirstRules.swift:100`). With a 480 minute ruler that is a trap: a 3 hour block at 21:00 with the window ending at 22:00 comes back `.noRoom` and Add is dead. So I use the same gate as drag and the block sheet:

- Start is not before `ceil5(now)` on today (any time of day on a future day).
- The whole range lies inside the calendar day (`ManualEdit.isInsideDay`), ending exactly at midnight is allowed.
- The planning window (Settings, "Day starts" and "Day ends") is **not** a limit for a manual add. It still decides where the *default* goes. A block placed outside the window extends the timeline, because `TodayView.visibleRange` already grows to include every busy item (`TodayView.swift:143`).

`NewBlockPlacement.check` loses its production caller. Its only job after this (the "start passed while the person typed" re-check) is a simpler pure function, 4.2. Delete `check` and its tests in the same change.

### 0.3 The midnight trap.

`ManualEdit.crossesMidnightByEdit(original:proposed:)` returns false whenever `proposed == original` at minute resolution. A new block has **no original**. Passing the proposed range as the original reads as "unchanged" and returns false every time, so it would never refuse anything. Do not use it here. Use `ManualEdit.isInsideDay(range, day:, calendar:)` for the gate and `ManualEdit.maxMinutes` for the length ceiling. A test pins this (4.2, case 11).

### 0.4 The snap premise.

`ManualEdit` does **not** snap to 5. Drag and resize use the `snapMinutes` setting (`SettingsKey.snapMinutes`, default 15, allowed 5, 10, 15 or 30: `Backup.swift:210`). The 5 minute step lives in `CustomLength.step` (the old Custom wheel) and in the block sheet's `Stepper(... step: 5)`. Reconciliation:

- The sheet's pickers are **always 5 minute**, whatever the snap setting. Every allowed snap value is a multiple of 5, so a 5 minute grid can show any snapped time.
- The snap setting only affects the **default start** (`firstFreeSlot` rounds up to it) and drags.
- But `firstFreeSlot` and `resolveTap` can return an **off-grid start**: the start is clamped to `gap.end - 15 min` (`DaySchedule.swift:254, 273`), so a meeting at 14:07 gives a latest start of 13:52. The wheel cannot show 13:52. Opening rule (4.3, `opening`): round the start **up** to the next 5 minutes and shorten the room by the same amount; the default length is then fitted to that room. It never rounds down (that could land on the previous meeting) and never opens in a clash.
- The "first free quarter hour" in the owner's words is really "first free slot of at least 15 minutes, snapped up to the snap setting". Keep the code's meaning.

### 0.5 Haptics.

- There is **no existing success haptic on Add today**: `TodayView.newBlockAdded` fires nothing (`TodayView.swift:1175`). It is new, built from the existing `PlanFeedback.Kind.success` (and `.warning` for a clash), no new pattern. The owner said "light haptic" and the brief said "success". I chose **success** (a completed action), **warning** when the block overlaps.
- `PlanFeedback.Kind` has no selection case (`PlanFeedback.swift`: success, warning, error). Ruler ticks use the `TimelineCanvas` pattern, `.sensoryFeedback(.selection, trigger:)` in closure form (`TimelineCanvas.swift:787`). `PlanFeedback` is not used for ticks.
- A native wheel already ticks by itself. Do not add feedback on wheel rows (6).

### 0.6 Mock numbers that are not tokens. (`Radius.swift` records that 10 and 14 were rejected, decision D2.)

| Mock value | Used as | Rule |
|---|---|---|
| Row radius 14 | collapsed rows | `Radius.card` (12). Not a new 14. |
| Ruler radius 16 | ruler and wheel panels | `Radius.sheet` (16), an existing token. |
| Sheet top radius 20 | sheet | Leave the system's. Do not call `presentationCornerRadius`. |
| Swatch 44 | swatch side | `Spacing.minTap` (44), scaled (2.5). |
| Ring 2 pt | selected swatch | `Stroke.selection` (2). |
| Add button 56, pill | Add | Size constant `NewBlockMetrics.addHeight = 56` (like `minTap`, a size not a space). The pill is `PrimaryButtonStyle`'s `Capsule`. The shipped sheet's `.buttonBorderShape(.roundedRectangle(radius: Radius.card))` has **no effect** on that style; delete it. |
| Ruler 84, indicator 3 x 46, panel 160 | sizes | Size constants in `NewBlockMetrics` (2.1). Not on the spacing scale, never snapped to it. |

### 0.7 Mock vs the owner's earlier spec: things the mock silently drops

These are **questions for the owner** (11), not decisions: the suggestion chips and "Same as last" (today-first 1.5, owner decision Q5), the "last-used category" default, and the Category **New** chip with its stand-in and archived handling. Section 3.2 and 2.4 say what I do meanwhile.

### 0.8 Smaller corrections

- Placeholder `What are you working on?` (mock) replaces `What will you do?`. No test pins either string (grep: only `NewBlockSheet.swift:123` and docs).
- Button label becomes `Add block` (mock), with no time: the time is now a visible row. `PlanCopy.addBlockButton(start:)` loses its caller but is **still tested** (`PlanCopyNewBlockTests.swift:49, 78`); delete it with those two assertions.
- The overlap line uses `OverlapCopy.row` ("Overlaps Client call, 1:00 PM to 2:00 PM.") plus ` You can still add it.` The mock draws a hyphen; the app's one source of overlap words wins, so the sheet, the chip's spoken value and this line cannot drift.
- The mock's nav "Cancel, centred title, no trailing button" is the existing toolbar; no change in structure.

## 1. Flow, states and transitions

### 1.1 The flow (unchanged entry points)

1. Person taps **Add a block** in the bottom bar, or a free gap on the timeline (`TodayView.openNewBlockFromBar`, `tapFreeTime`). `NewBlockRequest(start:room:)` carries the start and the free room. `-blockeyNewBlock` opens it for screenshots (`DemoScenario.wantsNewBlock`).
2. The page slides up (system sheet, `.presentationDetents([.large])`, drag indicator visible, Today dimmed behind). The title field is focused, so the keyboard is up (the "Keyboard" frame is therefore the **opening** state; the keyboard-closed frames appear after Return, a scroll, or opening a picker).
3. Person types a title, optionally picks a category, opens Length and Starts if the defaults are wrong, and taps **Add block**.
4. The page slides down, Today scrolls to the new block, which is highlighted briefly; a haptic fires; the existing advisory banner says what was added.

Minimum path: type a title, tap Add block. Two actions. Everything else has a default (3).

### 1.2 Detent

`.large` only, with `.presentationDragIndicator(.visible)`. The mock's "page grows to the top" in the Keyboard frame is satisfied by a single detent. If the non-keyboard frames show a *shorter* sheet with Today peeking out more, that needs `[.height(N), .large]` and a state to manage; I cannot read the frame, so I did not build it (Q5). Background: the sheet is raised surface: `.presentationBackground(ColorRole.raised.color)`. Note the other sheets (block, plan, inbox) use `canvas`; the mock uses `raised`, and `controlFill` (light = meeting fill, dark = one step above `raised`) reads correctly on it. Follow the mock.

### 1.3 State table

| State | What shows | Add block |
|---|---|---|
| **Opening (keyboard)** | Nav row, title field focused (placeholder), Category header and swatches, Length row collapsed, Starts row collapsed. Summary line **hidden**. Gaps 16. | Above the keyboard. Disabled until the title has a non-space character. |
| **Default (keyboard closed)** | Same, plus the summary line under the Starts row. Gaps 24. | Pinned at the bottom. |
| **Length open** | Length row chevron flipped (up); the ruler panel directly under the row; Starts collapsed. Keyboard dismissed. | Enabled iff title valid. |
| **Starts open** | Starts row chevron flipped; the wheels panel directly under the row; Length collapsed. Keyboard dismissed. | same |
| **Overlap** | Summary line becomes the overlap line (1.6). Everything else as before, including both pickers. | **Enabled.** Add still works. |
| **Title empty** | Add dimmed to 0.4 (the `PrimaryButtonStyle` disabled recipe). | Disabled. VoiceOver hint `Type a title first`. |
| **Large text** | 2.7. | |
| **Writing** | `isDone` set on success, so a second tap during the dismiss cannot add a second block. | Disabled. |
| **Save failed** | Inline notice above Add (the existing footer notice): `Couldn’t save the block to your calendar. Nothing was added. Try again.` (existing string). Sheet stays, all input kept. | Enabled. |
| **Start passed while typing** | 3.5. Notice above Add: `That time has passed. Moved to 2:45 PM.` Start moves, sheet stays. | Enabled. |
| **No time left** | Only reachable if the sheet is open at 23:56 or later today. Notice: `There is no time left today.` (with the day phrase for other days, never occurs). | Disabled, label `Add block`. |
| **Success** | Sheet dismisses, 1.7. | n/a |

There is no loading state: nothing is fetched to draw the page except suggestions (3.2), which fill in silently. There is no empty state: every field has a default.

### 1.4 Picker rows: the rules

- Both rows start **collapsed**. A panel appears **only after its row is tapped** (owner instruction).
- One open at a time. Tapping the other row closes the open one and opens the new one. Tapping the open row closes it.
- Opening a row dismisses the keyboard (`titleFocused = false`). Closing a row does **not** refocus the title.
- The row value updates **live** while the person scrolls the panel (it reads the same binding).
- Tapping the title field while a panel is open closes the panel (the keyboard and a 160 pt panel cannot share the screen).
- Open animation: `withAnimation(.snappy(duration: 0.25))` (the value `BlockComposerFields` already uses), height and chevron together; under Reduce Motion both are instant (no animation). After opening, scroll the panel fully into view with `ScrollViewReader.scrollTo(id, anchor: nil)` (least movement) after the animation.
- Chevron: `chevron.down` closed, `chevron.up` open (SF Symbols, `font(.footnote)`, `inkSecondary`). Not a rotation, so it is exact under Reduce Motion.

### 1.5 Category

Header row: `Category` (`label` role, `inkSecondary`) leading, the **chosen category's name** trailing (`label` role, `inkPrimary`, one line, truncating tail). Under it, a wrapping grid of swatches. Selecting a swatch changes the trailing name immediately. No haptic. Nothing dismisses the keyboard.

### 1.6 The summary and overlap line

Reads from the **live** range (start, length). One line of `supporting` role normally. It wraps to as many lines as needed at large text; it never truncates.

| Situation | Text |
|---|---|
| Free after the block, a later busy item exists that day | `12:00 – 12:45 · free until 13:00` (the next busy start, any meeting or own block) |
| Free after, nothing later that day | `12:00 – 12:45 · free until 22:00` where 22:00 is the end of the planning window, **only if** the block ends before it |
| Block ends exactly when something starts, or at or after the window end with nothing later | `12:00 – 12:45` (no tail) |
| Overlaps one or more of your **own blocks** only | `12:00 – 12:45` (no tail, no warning). Same as dragging a block over another: the timeline lays them in columns. |
| Overlaps a fixed event (blocking meeting) | The **overlap line** replaces the whole summary: an orange dot (8 pt circle, `ColorRole.warning`, decorative, hidden from VoiceOver) then the text in **`inkPrimary`**, not orange (the warning pair is not 4.5:1 on every surface; the dot carries the colour). |

Time text: `timeRangeText(range)` (`TimelineCanvas.swift:877`, locale driven, `.interval.hour().minute()`), and `PlanCopy.timeText(date)` for single times. Never hard-code 12 or 24 hour.

Overlap line text is `OverlapCopy.row(meetings)` plus a space and `You can still add it.`:

- One: `Overlaps Client call, 1:00 PM to 2:00 PM. You can still add it.`
- Two: `Overlaps Client call and Design review. You can still add it.`
- Three or more: `Overlaps Client call and 2 more events. You can still add it.`
- An event with no title reads `an event` (existing `OverlapCopy.name`).

The line is a clash with `blockingFixed` only (what the marker and drag haptic read: `ui-spec-timeline-touch.md` lines 591 and 602), the same set the block sheet's notice uses.

The summary is hidden while the keyboard is up (mock). It reappears when the keyboard goes. The overlap, if any, is still enforced and spoken (5.6) while hidden; it is hidden visually because the keyboard covers it, and Add's refusal rule (3.5) covers the gap.

### 1.7 After Add

Sequence (this is the order, because the buzz must not be spent under an animating sheet; it is the `savedOverlappingMeeting` pattern, `TodayView.swift:61, 311`):

1. `planner.addBlock(...)` writes. On throw: stay, show `saveFailed` notice, no haptic.
2. `onAdded(title, block, overlaps)` to `TodayView`: `reload()`, `pendingBanner` set, `pendingFeedback` set (`.success`, or `.warning` if `overlaps`), `pendingFocus = block.id`, `newBlockRequest = nil`.
3. Sheet slides down (system).
4. `onDismiss`: `showPendingBanner()` (existing), then `planFeedback.fire(pendingFeedback)`, then the timeline scrolls to the block and highlights it.
5. **Scroll**: the canvas scrolls so the block is visible with the hour before it above it, only if it is not already fully on screen. New mechanism: `TimelineCanvas` has `scrollToNow` only (`TimelineCanvas.swift:200 to 222`), nothing scrolls to a block. Add `focusBlockID: Block.ID?` and reuse the `scrollTo(anchorHour, anchor:)` approach. Coordinate with E5b, which is changing the canvas scroll (`ui-spec-timeline-touch.md` line 416): this is the one new canvas input, and it must be the last scroll write after reload.
6. **Highlight**: `AccentWash` fill over the chip, fade in 0.2 s, hold 0.8 s, fade out 0.2 s, then `focusBlockID = nil`. Under Reduce Motion: appears and disappears with no fade, same 1.0 s hold. The overlap marker (drawn by the canvas from `blockingFixed`, `TimelineCanvas.swift:490`) appears by itself for a clash; nothing to add.
7. **Banner** (advisory, no Undo, existing `PlanBanner.added`): clean add `Added “Gym” at 2:30 PM` (existing `PlanCopy.added`). Overlapping add: `Added “Gym” at 1:00 PM. Overlaps Client call, 1:00 PM to 2:00 PM.` as a **warning** banner (`isWarning` true). Built as `PlanCopy.added(...) + ". " + OverlapCopy.row(...)`. Banner timing and VoiceOver announcement are the banner's existing behaviour.

### 1.8 Cancel and swipe-down

Nothing is written until Add, so Cancel and swipe-down just dismiss. **No confirmation, including with a typed title** (decided). Reason: a title is seconds to retype, the sheet is a quick capture, and a confirm dialog is the one decision the owner asked us to remove. Swipe-down is not disabled. Category, length and start are never worth confirming. The existing `Cancel` button is unchanged. (If TestFlight shows lost titles, the cheapest change is `interactiveDismissDisabled(titleHasText)`, not a dialog. Not built now.)

## 2. Layout, tokens and numbers

All horizontal padding is `Spacing.pageMargin` (16). Roles are `TypeRole`. Colours are `ColorRole`, never a literal.

### 2.1 Metrics (new `NewBlockMetrics`, constants only, in `Views/`)

| Name | Value | Source |
|---|---|---|
| `addHeight` | 56 | mock |
| `rulerHeight` | 84 | mock |
| `rulerPointsPerStep` | 8 per 5 minutes | mock |
| `rulerIndicatorSize` | 3 wide x 46 tall | mock |
| `wheelPanelHeight` | 160 (5 rows of 32) | mock |
| `rulerEdgeFade` | 32 (`Spacing.xl`) | mine |
| `tickHeights` | minor 12, medium 20, major 28 | mine |
| `tickWidth` | 1 (`Stroke.hairline`) | mine |
| `swatchSide` | 44 scaled, see 2.5 | mock |
| `swatchRingGap` | 2 (`Stroke.selection`) outside the 44 | mock |
| `gapDefault` / `gapKeyboard` | 24 (`Spacing.lg`) / 16 (`Spacing.md`) | mock says 16 for keyboard; the default 24 is mine |
| `rowMinHeight` | `Spacing.minTap` (44) plus `Spacing.sm` (12) top and bottom padding around content | mine |

### 2.2 Top to bottom

Everything inside a `ScrollView` with `.scrollDismissesKeyboard(.interactively)` (as shipped), Add pinned with `.safeAreaInset(edge: .bottom, spacing: 0)` so it rides above the keyboard (as shipped).

1. **Navigation bar**: inline title `New block` (`screenTitle`), leading `Cancel`, no trailing item (unchanged toolbar).
2. **Title field**: `TextField("What are you working on?", text:, axis: .vertical)`, `lineLimit(1...2)`, role `rowTitle`. The mock's "large" title is read as `rowTitle` with generous padding; do not invent a new role (flag it if the frame shows a bigger size). A single bottom rule: `Rectangle` 1 pt (`Stroke.hairline`) in `ColorRole.hairline`, becoming `inkPrimary` while focused. No `controlFill` well (the mock has none; this replaces the shipped well). Min height `Spacing.minTap`. `submitLabel(.done)`. The field keeps the 200 character cap and Thai-safe trimming from `BlockComposerFields.titleRow` (`onChange` rewrite, `ComposerTitle.forSubmit`): extract that into a small shared `ComposerTitleField` view used by the sheet; the inbox keeps its own (8.2). Because `axis: .vertical` makes Return insert a newline, the `onChange` treats a typed `\n` as Done: strip it and set `titleFocused = false`. It does **not** submit Add. (Simulator and phone check, 10.)
3. **Category**: header row (1.5), then the swatch grid, 8 pt gap between header and grid (`Spacing.xs`).
4. **Length row** (and its panel).
5. **Starts row** (and its panel).
6. **Summary line** (1.6), hidden while the keyboard is up.
7. Bottom inset: **Add block** (2.6).

Between each of 2 to 6: `gapDefault` (24), or `gapKeyboard` (16) while the keyboard is up. Page top padding `Spacing.xs`.

### 2.3 Collapsed row (Length and Starts)

One `Button` filling the width. Background `ColorRole.controlFill`, `RoundedRectangle(cornerRadius: Radius.card)`. Padding horizontal `Spacing.md`, vertical `Spacing.sm`, min height 44. Leading label (`rowTitle`, `inkPrimary`): `Length` / `Starts`. Trailing: value (`rowTitle`, `inkSecondary` is **not** allowed here, use `inkPrimary`) then the chevron. `buttonStyle(.plain)`; pressed state `opacity(0.8)` like `PrimaryButtonStyle`.

Values: Length `45m`, `1h`, `3h 10m` (`CustomLength.label`, the same string the old Custom chip drew). Starts: `PlanCopy.timeText(start)` (`12:00`, or `2:30 PM`).

The row with its panel open: the row stays; the panel sits **under** it, 8 pt gap (`Spacing.xs`), same width. Panel background `controlFill`, `Radius.sheet` (16). Row and panel are separate shapes, not merged.

### 2.4 Swatches

- A wrapping grid: `LazyVGrid(columns: [GridItem(.adaptive(minimum: swatchSide + 2 * swatchRingGap), spacing: Spacing.xs)], spacing: Spacing.xs)`. At 393 pt wide, 361 pt content: 6 per row at default size (56 pt cells, 8 gaps: 6 x 48 + 5 x 8 = 328; a seventh needs 384, does not fit). I computed this, not measured.
- Each swatch: a 44 pt `Circle` filled with the category's own fill (`CategoryStyle(category).fill`), hairline border `CategoryStyle.border`, and `CategoryGlyph(style:, size: .title3, tinted: false)` centred. The selected swatch adds a **2 pt `inkPrimary` ring outside** the circle (a `Circle().strokeBorder` on a frame 48 pt, always reserved so selecting never moves anything), plus a small `checkmark` is **not** added (the ring and the spoken state carry selection; the shipped chips add a check because they have no ring).
- Order and set: `CategoryChoiceLayout(catalog:, current:).chipOrder` (unarchived in the owner's order, then the current one if it is archived or a stand-in). That keeps archived and stand-in categories working as the selection.
- **New category**: the last grid cell is a 44 pt outline circle (`Stroke.hairline`, `inkTertiary`) with a `plus` symbol, label `New category`, hint `Opens the category editor`. It opens `CategoryEditorSheet(mode: .add, ...)` and selects the result, exactly as the shipped `New` chip does (`BlockComposerFields.swift:85`). The mock omits it; losing category creation from the main add flow would be a regression. Pending Q3.
- No collapse: the shipped `ComposerCategoryRow.isCollapsed` (more than 8, or an accessibility size) is **not** used by this sheet. The grid wraps at any count. (More than about 12 unarchived categories makes a tall grid; the page scrolls. Accept.) The inbox keeps using `isCollapsed`.
- The simulator draws tofu for emoji (CLAUDE.md). `CategoryGlyph` already falls back to a symbol where `Emoji.isSupported` is false. A simulator screenshot is not acceptance for the emoji (phone checklist).

### 2.5 Swatch size at large text

`@ScaledMetric(relativeTo: .title3) var swatchSide = 44`, floor 44, no cap (the sheet scales to accessibility5 like every sheet: `ui-spec-timeline-accessibility.md` line 84). The adaptive grid then holds 4 at AX1 and 3 at AX5 (computed from a scale of about 1.6 to 2.3, an **estimate**; QA fills the measured counts). Never fewer than one per row.

### 2.6 Add block

Pinned bar: horizontal `Spacing.pageMargin`, vertical `Spacing.xs`, background `.bar` as shipped. Button: `Text("Add block")` in `control` role, `.buttonStyle(.primary)` (ink fill `ColorRole.accent`, label `onAccent`, `Capsule`), `frame(maxWidth: .infinity, minHeight: 56)`, `lineLimit(3)` at accessibility sizes else 1 (as shipped). The in-sheet notice (save failed, start passed, no time left) sits directly above it in `label` role with the `exclamationmark.triangle.fill` symbol in `ColorRole.warning` and the text in `inkPrimary` (the shipped `footer`).

### 2.7 Dark theme and large text

- Dark: tokens only. `controlFill` dark is one step above `raised` (never type either value). Contrast pairs already measured by `DesignTokenContrastTests`: ink on `controlFill`, `onAccent` on accent fill. The orange dot uses `ColorRole.warning` (light and dark values differ); the line text is `inkPrimary`. Tick colours: minor `inkTertiary`, medium `inkSecondary`, major and indicator `inkPrimary`, labels `inkSecondary`. Decorative ticks are not held to 4.5:1; **labels are** (`inkSecondary` on `controlFill`, measured pair).
- Large text: the sheet scales to `accessibility5`, uncapped (the E4 cap of `accessibility1` is the **canvas only**, `TodayView.swift:467`; do not add `.dynamicTypeSize` limits to this sheet). Matrix in 5.8. At AX: rows stack label above value (`AnyLayout(VStackLayout)`, the repo's pattern at `BlockComposerFields.swift:219`); title wraps to two lines then scrolls; swatch grid wraps; Add label up to 3 lines.

### 2.8 Ruler panel

- Container 84 pt tall (`rulerHeight`), full width, `controlFill`, `Radius.sheet`, clipped.
- Content: ticks every 5 minutes, 8 pt apart. **Minor** every 5 minutes (12 pt, `inkTertiary`), **medium** every 15 (20 pt, `inkSecondary`), **major** every 60 (28 pt, `inkPrimary`). Ticks hang from the bottom edge with 12 pt below (`Spacing.sm`).
- Labels (`micro` role, `inkSecondary`) above the tick: majors read `1h`, `2h` ... `8h`; in the **first hour only**, the medium ticks read `15`, `30`, `45` (minutes). After the first hour the medium ticks are unlabelled, because `75` reading "15" would lie and the live row value is the truth. **My reading of "also label 15, 30, 45" in the brief; confirm against the frame.** At accessibility sizes show hour labels only (sub-hour labels at 24 pt spacing collide once the text passes about 20 pt).
- Fixed centre indicator: 3 x 46 pt, `inkPrimary`, rounded ends (`Capsule`), centred in the panel, not part of the scroll content, `allowsHitTesting(false)`.
- Edge fades: 32 pt `LinearGradient` masks from `controlFill` to clear at both edges.
- Range: 5 to 480 minutes, 96 ticks, content width `95 x 8 = 760` between first and last tick centres plus half the viewport each side.
- Ticks beyond the current limit (`ManualEdit.maxMinutes(start:)`) draw at **0.3 opacity** (the existing disabled recipe) so the person sees the end of the usable length. The dial stops there.
- The panel has **no title or caption**; the row above it carries the value.

### 2.9 Wheels panel

- Container `controlFill`, `Radius.sheet`, height 160 (`wheelPanelHeight`), 5 visible rows (32 pt each), the system selection band.
- The control: a `UIDatePicker` wrapper (7.2). Two wheels in 24 hour locales (hours, minutes); in 12 hour locales the system adds the third AM or PM wheel. The mock draws 24 hour; the real control follows the **system 12 or 24 hour setting and the locale**. Thai locale and a Buddhist calendar are handled by the system picker. Never format the wheels' strings yourself.
- Minutes in 5 minute steps (`minuteInterval = 5`), as 0.4.
- At accessibility sizes the panel height is `@ScaledMetric(relativeTo: .title3) 160`, capped at 320. Whether the system wheel's text scales is **unverified** (the SwiftUI `Picker(.wheel)` used in `CustomLengthPicker` does grow its rows at accessibility sizes, per its own comment; `UIDatePicker` is believed not to). If it does not scale, the row above the panel (which does scale) is the readable value. Phone check.

## 3. Defaults and rules

### 3.1 Start and length (from `NewBlockRequest`)

`request.start` and `request.room` come from `DaySchedule.firstFreeSlot` (bar) or `resolveTap` (timeline tap). Apply `NewBlockRange.opening` (4.3):

1. `start = ceil5(request.start)`, where `ceil5` rounds **up** to the next 5 minute mark from the start of the day (anchor as `DaySchedule.snap`, `DaySchedule.swift:84`). If already on the mark, unchanged.
2. `room = request.room - (start - request.start)`.
3. `minutes = DaySchedule.defaultMinutes(preferred: 30, presets: ComposerDraft.presetDurations, availableMinutes: floor5(room/60))`, falling back to `5` if that returns nil. So 30 normally; the longest of 15, 30, 45... that fits otherwise. The room is at least 15 minutes by construction (`minimumTapDuration`), so after step 2 it is at least 11, giving 10 at worst. It **never opens in a clash**.

Verified existing default: the sheet today opens on `30` or the longest preset that fits (`NewBlockSheet.init`, lines 72 to 77).

### 3.2 Category and suggestions

- Default category: `catalog.defaultSlugForNewWork` (shipped; today-first 1.5: "Nothing is pre-filled"). The owner's grill said "last-used category". These disagree; Q3.
- Suggestions and "Same as last": the mock has none. Until the owner answers Q3, build them as **one optional row** between the title and Category: shown only when `ComposerSources.load` returns chips or a usable last-used choice, with no reserved height when empty (so the zero-history state is exactly the mock). It reuses `ComposerSuggestionRow`, `TitleSuggestion`, `LastUsedBlock` and the chip views from `BlockComposerFields` (extract the chip views, 8.2). Applying one sets title (suggestion only), category and length, through the same setters the pickers use (3.4). If the owner says drop it, delete the row; nothing else depends on it.

### 3.3 Title

- Add is **disabled while `ComposerTitle.forSubmit(title)` is empty** (trim, newline to space, 200 cap). This is the shipped behaviour (`NewBlockSheet.canAdd`). Kept. `DefaultTitles.newBlock` ("New block") is **not** used for an empty title: grep shows it is only the template row default and the suggestion exclusion (`TitleSuggestions.swift:49`). The disabled state is explained to VoiceOver by the hint; sighted users have the focused, empty field and the placeholder.
- The return key does nothing on an empty title (it only closes the keyboard); on a non-empty title it closes the keyboard and **does not** submit. (Shipped: Return submits. Changed because the page now has settings the person may want to see before committing, and one-handed capture is still Return then Add. Q4 if you disagree.)

### 3.4 One way to set values

The length and the start each have one setter that enforces 3.5, used by the pickers, the suggestion row and the VoiceOver actions alike. There is no other write path.

### 3.5 Limits between length and start (who wins)

The thing the person is **editing now wins**, the other is clamped, and the change is announced:

- Editing **Length**: new length is clamped to `maxMinutes(start)`. Start never moves.
- Editing **Starts**: new start is clamped to `[earliest, latestStart(minutes)]`. Length never changes. (`latestStart(minutes) = dayEnd - minutes`, rounded down to 5.)
- Feasible by construction: `maxMinutes(earliest) >= 5` whenever any start exists. If a long length makes the legal start range empty, the **length** is reduced to `maxMinutes(earliest)` once, and `Shortened to 3h to fit the day.` is shown in the notice slot (new string, `PlanCopy.shortenedToDay(minutes:)`).
- The wheels never show an illegal time as selectable: the system picker's `minimumDate` and `maximumDate` bound it (7.2); the ruler dims and stops past the limit (2.8).
- **Add re-validates from fresh inputs** (`makeInputs()`, read at Add, as shipped): if `start < ceil5(now)` (the start passed while typing), move the start to `ceil5(now)`, keep the length (clamped), show `That time has passed. Moved to 2:45 PM.` and **do not write**; the person taps Add again. If the range would leave the day, reduce the length. If no start exists (`ceil5(now) + 5 min` past midnight), show `There is no time left today.` and disable Add.
- **Add never writes a clash the person has not seen.** On Add, recompute the fixed-event overlap from fresh `contents`. If it contains a meeting that the on-screen summary did not already name (one arrived while the page was open), **do not write**: update the summary line, post the announcement (5.6), keep everything, and the next Add writes. If the same overlap was already shown, write immediately.

## 4. Pure logic, tests first

All Foundation-only, no SwiftUI or EventKit. `Calendar` is always a parameter. Tests build dates with `Calendar.current` (CLAUDE.md; the owner's Mac is Buddhist) and use the same `fixture` helpers as `ManualEditTests` / `TodayFirstScheduleTests`. Swift Testing.

### 4.1 `Scheduling/LengthRuler.swift` (new)

```swift
enum LengthRuler {
    static let step = 5                   // = CustomLength.step
    static let minimum = 5                // = CustomLength.minimum
    static let maximum = 480              // = ManualEdit.sheetCeilingMinutes
    static let pointsPerStep: CGFloat = 8 // CoreGraphics only; no SwiftUI
    static func offset(forMinutes: Int) -> CGFloat
    static func minutes(forOffset: CGFloat, limit: Int) -> Int
    static func snappedOffset(_ proposed: CGFloat, limit: Int) -> CGFloat   // the scroll target rule
    static func tick(forMinutes: Int) -> Tick        // .minor, .medium, .major
    static func label(forMinutes: Int, showsSubHour: Bool) -> String?
    static var tickMinutes: [Int]                    // 5, 10, ... 480, 96 values
}
```

Rules: `offset(m) = (m - 5) / 5 * 8`. `minutes(x, limit)` = `5 + round(x / 8) * 5`, **halves round up** (`.toNearestOrAwayFromZero`), clamped to `5...limit`. `limit` is `ManualEdit.maxMinutes(...)`, but at least 5 (the stepper trap: never build `5...0`; reuse `ManualEdit.stepperRange`'s floor).

Tests (exact):
1. `offset(5) == 0`; `offset(10) == 8`; `offset(60) == 88`; `offset(480) == 760`.
2. `minutes(0, 480) == 5`; `minutes(760, 480) == 480`; `minutes(88, 480) == 60`.
3. Round trip for every tick: `minutes(offset(m), 480) == m` for all 96.
4. Half step: `minutes(4, 480) == 10` (0.5 rounds up), `minutes(3.9, 480) == 5`, `minutes(12, 480) == 15`... (`12/8 = 1.5` rounds up to 2 giving 15).
5. Clamp low: `minutes(-30, 480) == 5`. Clamp high: `minutes(10_000, 480) == 480`; `minutes(10_000, 120) == 120`; limit below 5 gives 5.
6. `snappedOffset(13, 480)` is a multiple of 8 (16); `snappedOffset(9999, 120)` equals `offset(120)`.
7. `tick`: 5 minor, 15 medium, 30 medium, 60 major, 75 medium, 120 major, 480 major.
8. `label`: 60 `1h`, 120 `2h`, 480 `8h`; 15, 30, 45 `15`, `30`, `45` when `showsSubHour`, nil when not; 75, 90, 105 nil; 5 nil.
9. Every `tickMinutes` value is on the 5 grid and ascending; count 96.
10. Value types shared with the old wheel: `step`, `minimum`, `maximum` equal `CustomLength.step`, `.minimum`, `ManualEdit.sheetCeilingMinutes` (one source).

### 4.2 `Scheduling/NewBlockRange.swift` (new)

```swift
enum NewBlockRange {
    static func earliestStart(day: Date, now: Date, calendar: Calendar) -> Date?   // nil: past day or no 5-min slot left
    static func latestStart(minutes: Int, day: Date, calendar: Calendar) -> Date?
    static func maxMinutes(start: Date, calendar: Calendar) -> Int  // ManualEdit.maxMinutes
    static func clampStart(_ start: Date, minutes: Int, day: Date, now: Date, calendar: Calendar) -> Date?
    static func clampMinutes(_ minutes: Int, start: Date, calendar: Calendar) -> Int
    static func opening(requestStart: Date, requestRoom: TimeInterval, calendar: Calendar) -> (start: Date, minutes: Int)
    static func validate(_ range: TimeRange, day: Date, now: Date, calendar: Calendar) -> Verdict
    enum Verdict: Equatable { case ok, startPassed(earliest: Date), leavesDay, noTimeLeft }
}
```

`day` is the viewed day. `earliestStart`: on `startOfDay(now)` day, `ceil5(now)` (seconds count: 14:40:30 gives 14:45, 14:40:00 gives 14:40); a future day, `startOfDay`; a past day, nil. nil also when `ceil5(now)` plus 5 minutes would pass the day's end. `latestStart`: day end (from `ManualEdit.roomToMidnight(start: startOfDay)`, elapsed minutes) minus `minutes`, rounded **down** to the 5 grid from the start of the day. `validate` uses `ManualEdit.isInsideDay` for `leavesDay`; **never** `crossesMidnightByEdit` (0.3).

Tests (exact):
1. Today 14:41:00, now: earliest 14:45. 14:40:00: 14:40. 14:40:30: 14:45. 23:56: nil. 23:55: 23:55 (a 5 minute block ending at midnight).
2. Future day: earliest is `startOfDay`. Past day: nil.
3. `latestStart(480)` on a 24 hour day is 16:00. `latestStart(60)` is 23:00 (ends exactly at midnight). `latestStart(45)` is 23:15. `latestStart(5)` is 23:55.
4. DST: America/New_York 2027-03-14 (23 hour day): `latestStart(60)` is 22:00 wall time and `daysCovered` of the resulting range has one element. 2027-11-07 (25 hour day): `latestStart(60)` is 23:00 wall time. (Uses the elapsed minutes, as `roomToMidnight` does: 1380 and 1500.)
5. `maxMinutes` is `ManualEdit.maxMinutes`: 480 at 09:00, 120 at 22:00, 0 at 23:58.
6. `clampMinutes(480, start: 22:00)` is 120. `clampMinutes(5, ...)` is 5.
7. `opening`: request 13:52, room 15 min: start 13:55, room 12, minutes 10. Request 10:00 on-grid, room 3 h: 10:00, 30. Request 14:00, room 20 min: 14:00, 15 (longest preset that fits). Request 10:03, room 15: 10:05, 10.
8. `opening` never returns a range that extends past `requestStart + requestRoom`.
9. `validate`: range 14:30 to 15:00 with now 14:41 gives `.startPassed(earliest: 14:45)`; 23:30 for 60 min gives `.leavesDay`; exactly 23:00 for 60 gives `.ok`; now 23:57 gives `.noTimeLeft`.
10. `clampStart` returns the nearest legal start inside `[earliest, latestStart(minutes)]`; for length 480 on a day with now 18:00 the legal range is empty, the function returns nil, and the caller reduces the length to `maxMinutes(earliest)` (assert that value is 360).
11. Trap test: `ManualEdit.crossesMidnightByEdit(original: r, proposed: r, calendar:)` is false for `r` = 23:30 to 00:30 next day, and `NewBlockRange.validate(r, ...)` is `.leavesDay`. Documents why 0.3 exists.
12. Single-day proof: for every legal (start, minutes) on a sample of start times and lengths, `ManualEdit.daysCovered(by:)` has exactly one element. This is why the sheet does **not** need `blockingEvents(covering:viewedDay:...)`: a range inside its day touches one day, and `contents.blockingFixed` (viewed day) is complete. Say so in a comment.

### 4.3 Clash and summary: `Views/NewBlockSummary.swift` (new, Foundation only, like `TodayFirstRules`)

```swift
enum NewBlockSummary {
    enum State: Equatable {
        case free(until: Date?)                       // nil: no tail
        case overlapsFixed([OverlapCopy.Meeting])
    }
    static func state(range: TimeRange, fixed: [OverlapCopy.Meeting], busy: [TimeRange],
                      windowEnd: Date) -> State
    static func text(_ state: State, range: TimeRange, locale: Locale) -> String
    static func overlapLine(_ meetings: [OverlapCopy.Meeting]) -> String?   // OverlapCopy.row + " You can still add it."
    static func spoken(_ state: State, range: TimeRange, calendar: Calendar, locale: Locale) -> String
    static func newMeetings(shown: [OverlapCopy.Meeting], fresh: [OverlapCopy.Meeting]) -> [OverlapCopy.Meeting]
}
```

Clash detection is `ManualEdit.conflicts(range, with: fixed, range:)` (half-open, zero length items ignored, sorted by start): a block ending at 13:00 against a 13:00 meeting is **no** clash. `fixed` is `contents.blockingFixed`, mapped to `OverlapCopy.Meeting`. `busy` is `contents.busy` (meetings and own blocks). `free(until:)` is the earliest start `>= range.end` among `busy`; if none, `windowEnd` if `range.end < windowEnd`, else nil; nil also when the next start equals `range.end`; nil when `range` overlaps an own block (no warning, no tail).

Tests:
1. Block 12:00 to 12:45, meeting 13:00 to 14:00: `.free(until: 13:00)`; text `12:00 – 12:45 · free until 13:00` (24 hour locale `en_GB`) and the 12 hour `en_US` form `12:00 – 12:45 PM · free until 1:00 PM` (the range from `timeRangeText`, the tail from `PlanCopy.timeText`).
2. Block ending exactly at 13:00 with a meeting at 13:00: no overlap, `.free(until: nil)`.
3. Block 12:30 to 13:15 over the 13:00 meeting: `.overlapsFixed`, line `Overlaps Client call, 1:00 PM to 2:00 PM. You can still add it.`
4. Two meetings: `Overlaps Client call and Design review. You can still add it.` Three: `... and 2 more events. ...`. Untitled: `Overlaps an event, ...`.
5. Nothing later and window ends 22:00, block 20:00 to 20:30: `free until 22:00`. Block 21:45 to 22:30: no tail.
6. Overlapping only an own block: `.free(until: nil)`, no overlap line.
7. A zero length meeting is not a clash (existing `conflicts` rule).
8. `newMeetings(shown:fresh:)` returns the meetings in `fresh` not in `shown`, comparing title and range (a recurring event shares an id across days).
9. The overlap text never contains an em dash and the mock's hyphen form is not produced.
10. `spoken` uses `TimelineSpeech.range` and `SpokenDuration` (no `h`/`m` shorthand): `Starts 12:00 to 12:45. Free until 1 PM.` (12 hour) and the overlap line verbatim.

### 4.4 Other pure pieces

- `NewBlockSpeech` (in `Views/`, next to `TimelineSpeech`): `lengthValue(minutes)` (`SpokenDuration.text`), `startValue(date, calendar, locale)` (`TimelineSpeech.time`), `longest = "8 hours is the longest."` (from `ManualEdit.sheetCeilingMinutes`), `shortest = "5 minutes is the shortest."` (**new**: `TimelineSpeech.refusal(.tooShort, ...)` says 15 because `resizeFloorMinutes` is 15, the ruler's floor is 5), `refusal(...)` composing `Can't make it longer. 8 hours is the longest.` and `Can't make it longer. It would end after midnight.` (reusing `TimelineSpeech.refusal(.endsAfterMidnight, for: .longer)`). Tests: strings exact, and 5 minutes reads `5 minutes` not `5 min`.
- `PlanCopy` additions: `shortenedToDay(minutes:)` (`Shortened to 3h to fit the day.`), `startPassed(to:)` (`That time has passed. Moved to 2:45 PM.`), `noTimeLeft(dayPhrase:)` (`There is no time left today.` / `...left on Thursday.`), `addedOverlapping(title:start:dayPhrase:meetings:)`. Tests: exact strings, no em dash (extend `PlanCopyNewBlockTests`' no-em-dash sweep, line 76).
- Haptic throttle for ruler ticks (6): `RulerHaptics.shouldFire(lastFiredAt:now:)` returns false within 40 ms. Test with fixed timestamps.

### 4.5 Test counts and what existing tests keep pinning

Keep (still true): `CustomLengthTests` (the inbox wheel still uses `CustomLength`), `DaySchedule` tests for `firstFreeSlot`, `defaultMinutes`, `fitMinutes` (the inbox and the default still use them), all `ManualEditTests`. Delete with their subject (8.3): `DayPlannerAddBlockTests` (11 hits on `addBlockIfFree`), the `NewBlockPlacement.check` tests in `TodayFirstViewRulesTests` (5), `PlanCopy.conflict`, `fitNote`, `shortened` and `addBlockButton` assertions in `PlanCopyNewBlockTests` (10). Grep before deleting: delete a function only when it has **zero** production callers.

### 4.6 `Planning/`: the new write path (tests first)

`DayPlanner.addBlock(title:range:categorySlug:inputs:) throws -> Block`: validates `range` with `NewBlockRange.validate` (throws a typed `AddBlockRefusal` for `.startPassed`, `.leavesDay`, `.noTimeLeft` without writing), then `writer.createBlock(..., sourceTaskID: nil, alarmMinutesBefore: inputs.alarmMinutesBefore)`. It does **not** read `busy`. Throws, having changed nothing, if the calendar refuses (as `addBlockIfFree` does). Tests against the in-memory fake `BlockWriting` (ADR 007): writes over a meeting; writes at 23:00 for 60; refuses leaving the day and writes nothing; refuses a passed start; writer throwing leaves no block; the written block carries category slug and alarm; two adds create two blocks.

## 5. Accessibility

### 5.1 Focus and reading order

Cancel, then title field, then (optional suggestion row), `Category` header, swatches in grid order, `New category`, Length row, Length panel when open, Starts row, Starts panel when open, summary line, Add block. This is DOM order; no `accessibilitySortPriority`. Add is in a bottom `safeAreaInset`, read after the scroll content. On opening, VoiceOver lands on the title field (focused).

### 5.2 Collapsed rows

Each is a `Button` (one element). Label `Length` / `Starts`. Value `45 minutes` (`SpokenDuration.text`) / `2:30 PM` (`TimelineSpeech.time`). Hint `Expands the length picker` / `Collapses the length picker`; `Expands the start time picker` / `Collapses the start time picker`. The chevron is hidden from VoiceOver. Opening posts `AccessibilityNotification.LayoutChanged` so focus moves to the panel (the ruler or the first wheel).

### 5.3 The ruler: one adjustable element

`accessibilityElement(children: .ignore)`, label `Length`, value `NewBlockSpeech.lengthValue(minutes)`, `accessibilityAdjustableAction`: increment adds 5 (`.increment`), decrement subtracts 5, both through the 3.5 setter. At a limit nothing changes and the refusal is spoken (`AccessibilityNotification.Announcement`): top `Can't make it longer. 8 hours is the longest.` or `... It would end after midnight.` (whichever applies, midnight first, as `ManualEdit.nudge` checks), bottom `Can't make it shorter. 5 minutes is the shortest.` Plus two named actions for speed, reusing `TimelineSpeech.actionName`: `Make 15 minutes longer`, `Make 15 minutes shorter` (a 4 hour length is 48 swipes at 5). Each posts the new spoken length. The unlabelled tick drawing is hidden. The value is also readable from the row.

### 5.4 The wheels

`UIDatePicker` is native and adjustable: VoiceOver reads each wheel (hours, minutes, AM or PM) as a picker with the system value. Set `accessibilityLabel = "Start time"` on the picker. Moving it posts nothing extra; the row value updates and the system speaks the wheel. If the fallback two `Picker(.wheel)` are used (7.2), label them `Hour`, `Minute`, `AM or PM` and give the group `Start time`.

### 5.5 Swatches

The grid is a container labelled `Category` (`accessibilityElement(children: .contain)` and `.accessibilityLabel("Category")`, the shipped idiom, `BlockComposerFields.swift:179`). Each swatch: `accessibilityElement(children: .ignore)`, label `CategoryPickerCopy.listAccessibilityLabel(for:)` (the category name, plus `, archived` or `, not saved as a category`, existing), traits `.isButton` and `.isSelected` when chosen. The header's trailing name is hidden from VoiceOver (duplicate of the selected swatch). The header's `Category` text carries `.isHeader`. The ring and the dimmed glyph are decorative.

### 5.6 The overlap line

When the set of overlapped meetings **changes** (none to some, or a different set), post `AccessibilityNotification.Announcement(NewBlockSummary.overlapLine(...))`. **Debounce 600 ms** (`.task(id:)` with a sleep, as the suggestion row does at `BlockComposerFields.swift:114`) so scrolling the ruler or wheel through three meetings speaks the final state once. Announce `No overlap` is **not** spoken (silence is normal). The line is also a normal static text element, so it is read in focus order. It is announced even while visually hidden by the keyboard. The one exception to debounce: the Add-refusal in 3.5 announces immediately.

### 5.7 Targets, Reduce Motion, other settings

- 44 pt: swatches (44 scaled, never below), rows (min 44), Add (56), Cancel (system), ruler panel (84), wheels (160). The row's whole width is the tap area (`contentShape`).
- Reduce Motion: panel open and close instant; chevron changes without animation; programmatic ruler set (suggestion applied, clamp) without animation; highlight without fade (1.7); no spring anywhere. Haptics are not governed by Reduce Motion (`ui-spec-timeline-touch.md` section 8).
- Reduce Transparency: the sheet and panels are opaque tokens; `.bar` behind Add falls back to `canvas` automatically.
- Bold Text: the `rowTitle` and `label` roles follow. Ruler tick labels follow.
- Differentiate Without Colour: selection is the ring (shape), the open row is the chevron (shape), the clash is the words plus a dot. Colour is never the only carrier.

### 5.8 Dynamic Type matrix (QA fills the measured cells; expected is acceptance)

| Size | Title | Rows | Swatches per row (estimate) | Ruler | Wheels | Add label |
|---|---|---|---|---|---|---|
| Large (default) | 1 line | label leading, value trailing | 6 | 84, labels 15/30/45 and hours | 160, 5 rows | 1 line |
| xxxLarge | up to 2 lines | same | 5 | 84, all labels | 160 scaled | 1 line |
| AX1 | 2 lines, then scroll | label above value | 4 | 84, hour labels only | scaled, at most 320 | up to 2 lines |
| AX3 | 2 lines | stacked | 3 | same | same | up to 3 |
| AX5 | 2 lines | stacked | 3 | same | same | up to 3 lines, no clipping |

Every size: no clipped text, nothing hidden behind the pinned Add (the scroll view has bottom inset), Add reachable, summary and overlap line wrap fully.

## 6. Haptics

All through `.sensoryFeedback`. No `UIImpactFeedbackGenerator`.

| Moment | Haptic | How |
|---|---|---|
| Ruler crosses a 5 minute tick, finger or momentum | `.selection` | Closure form on the minutes value, fired only when the change came from scrolling (not from a programmatic set): `{ old, new in userDriven && old != new ? .selection : nil }`, with the 40 ms throttle (`RulerHaptics`) so a fling does not become a buzz. |
| Wheel row changes | **none added** | `UIDatePicker` ticks itself. Adding ours would double-tap. Phone check; if the system tick is absent, add the same `.selection` closure. |
| Open or close a row | none | |
| Tap a swatch, tap `New category` | none | Matches the chips today. |
| Opening the page | the existing light impact when it came from a timeline tap (`tapFeedback`, `TodayView.swift:337`) | unchanged |
| Add, no overlap | `.success` | `planFeedback.fire(.success)` from `onDismiss` (1.7) |
| Add, overlapping a meeting | `.warning` | `planFeedback.fire(.warning)` from `onDismiss`. The same buzz a drag drop gives (`TimelineCanvas.swift:781`). |
| Save failed | none (the notice is the message) | as shipped |
| Start passed, no time left | none | |

## 7. Implementation approach

Deployment target is **iOS 18.0** (`Blockey.xcodeproj/project.pbxproj`, four lines), so iOS 17 and 18 scroll APIs are available without `#available`.

### 7.1 The ruler: custom `ScrollView`, offset based (recommended)

- `ScrollView(.horizontal, showsIndicators: false)` with an `HStack(spacing: 0)` of 96 tick views, each 8 pt wide, and `.contentMargins(.horizontal, viewportWidth / 2 - 4, for: .scrollContent)` so tick 0 starts centred. Viewport width from `containerRelativeFrame(.horizontal)` or `onGeometryChange`.
- Value: `.onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.x }) { _, x in minutes = LengthRuler.minutes(forOffset: x, limit: limit) }`, write only if different.
- Snap: a small `ScrollTargetBehavior` whose `updateTarget` sets `target.rect.origin.x = LengthRuler.snappedOffset(target.rect.origin.x, limit:)`. The snapping rule is the tested pure function, so the view holds no arithmetic.
- Programmatic set (clamp, suggestion, VoiceOver action): `@State var position = ScrollPosition(x: 0)`, `position.scrollTo(x: LengthRuler.offset(forMinutes:))`, with `withAnimation(.snappy)` unless Reduce Motion. The echoed offset converges to the same minutes, so there is no loop; guard on equality anyway.
- User-driven flag for haptics: `.onScrollPhaseChange { _, new in userDriven = (new is a finger or deceleration phase) }`. Which `ScrollPhase` cases count as user-driven (interacting and decelerating, not the programmatic animation) must be confirmed against the iOS 18 SDK; **I did not verify the enum cases**.
- Performance: 96 simple views plus about 11 labels is trivial; no lazy stack needed. Draw ticks as `Rectangle` frames, not images. If a profile shows trouble, a single `Canvas` can draw the same marks (the element is already one accessibility element).
- Risks: (1) offset to value mapping drifts if the viewport width changes (rotation, AX) while scrolled: recompute margins and re-set the position from `minutes`, not from the stale offset. (2) The limit shrinking (start moved later) must clamp both the value and the scroll position. (3) Overscroll bounce past the limit looks like a value above the limit for a frame; the displayed value is already clamped. (4) Whether the system's own deceleration feels like a ruler is a **phone-only** judgement.
- Alternative A: `.scrollTargetBehavior(.viewAligned(limitBehavior: .never))` on a `scrollTargetLayout()` of 96 ids with `.scrollPosition(id: $tickID, anchor: .center)`. Simpler binding, no custom behavior. Risk: with the default `limitBehavior` a fling may stop after one target on compact width, which would make 96 ticks feel like a stepper; `.never` must be explicit and **I have not verified its behaviour**. Use it only if the custom behavior misbehaves.
- Alternative B: `DragGesture` plus manual inertia. Rejected: re-implements deceleration and fights the sheet's own drag.
- Alternative C: `UIScrollView` wrapper. Rejected unless A and the recommendation both fail.

### 7.2 The start wheels: `UIDatePicker` wrapper (recommended), two `Picker(.wheel)` as fallback

Recommendation: a ~40 line `UIViewRepresentable` (`StartTimeWheel`) around `UIDatePicker` with `datePickerMode = .time`, `preferredDatePickerStyle = .wheels`, `minuteInterval = 5`, `minimumDate`/`maximumDate` from `NewBlockRange`, and the app's `calendar`/`timeZone`. Bind a `Date`; `valueChanged` re-snaps to the 5 grid and writes through the 3.5 setter.

Why: 12 and 24 hour, AM or PM, the Thai locale and Buddhist calendar, and VoiceOver are the system's, for the Thai students this is built for. Fewer states for us to test (no 12/24 mapping of our own).

Risks (all phone-only):
1. An off-grid `date` may display rounded while the bound value is not. Mitigation: always hand it an on-grid date (4.2 `opening` and every clamp), and re-snap in `valueChanged`.
2. `minimumDate`/`maximumDate` **grey the rows out and snap back** rather than hide them. This is system behaviour; acceptable. The clamp is also enforced in our setter.
3. In `.time` mode, whether min/max are honoured relative to the picker's `date` day needs a phone check; set the picker's `date` to the viewed day.
4. Dynamic Type: believed not to scale the wheel text (unverified); see 2.9.
5. The programmatic set (a length change moving the legal range) uses `setDate(_, animated: true)` except Reduce Motion.
6. First use of `UIViewRepresentable` for a view in this app (grep: none in `Blockey/`). It adds no dependency.

Fallback: two `Picker(.wheel)` in an `HStack` (three when 12 hour: hours 1 to 12, minutes, AM or PM). Risks: known hit-area overlap between side-by-side wheels (recalled, **unverified here**; the usual mitigation is `.compositingGroup().clipped()` on each), our own 12/24 and AM or PM mapping (pure and testable, but more code), and no dimming, so the hours and minutes lists would be **filtered** to the legal values (hours from `earliest` to `latest`; minutes filtered when the hour is the first or last legal one), which changes wheel content mid-scroll. Use only if the wrapper fails on the phone.

### 7.3 Everything else

- Panel open and close: a `@State var open: Picker?` enum (`.length`, `.starts`, nil) in the sheet. Single source, one open at a time.
- Keyboard: `titleFocused` is the `FocusState`; opening a row sets it false.
- Swatch grid: `LazyVGrid` adaptive columns (2.4). No custom `Layout`.
- The sheet's `NavigationStack`, `.large` detent and `scrollDismissesKeyboard(.interactively)` stay.

## 8. What changes, what is reused

### 8.1 `NewBlockSheet.swift`

Keeps: `NewBlockRequest`, the `NavigationStack`, `Cancel`, `.large`, `scrollDismissesKeyboard`, pinned footer pattern, `isDone`, `Notice` plumbing (cases change), the `.task` that focuses the title and loads suggestions, `usableLastUsed`, `makeInputs` read at Add.

Removes: `BlockComposerFields` usage, `lengthNote`, `shortenedTo`, `room`/`available`/`fitDraftToRoom`/`setMinutes` fit clamp, `noRoomLeft` (replaced by 3.5's noTimeLeft), `settle`, `settleWithNothing`, `freshGaps`, `busy(for:)`, the `.conflict` notice, the context line (`Today, 2:30 – 3:00 PM`, replaced by the summary), `PlanCopy.addBlockButton` label.

Adds: `@State minutes`, `start`, `category`, `open: Picker?`; the title field, swatch grid, two collapsed rows, `RulerPanel`, `StartTimeWheel`, the summary line; `makeContents: () -> DayContents` (fresh fixed events and busy, read at open and at Add; or pass `contents.blockingFixed` and `contents.busy` plus a refresher); `dayEnd`/`windowEnd`; `onAdded(title, block, overlaps)`.

`TodayView` changes: `newBlockAdded(title:block:overlaps:)`, `pendingFeedback`, `pendingFocus`, `onDismiss` fires feedback and focus, `TimelineCanvas` takes `focusBlockID`.

### 8.2 `BlockComposerFields.swift` and friends: **keep, shared**

Verified by grep: `BlockComposerFields` is used by `InboxTray.swift:102` and `NewBlockSheet.swift:119`. `LengthChipRow` is used by `BlockComposerFields` and `BlockDetailSheet.swift:88`. `CustomLengthPicker` is used only by `LengthChipRow`. So after this change **none of them is unused**; do not delete them and do not alter their behaviour. The only edits: extract the title field (200 character cap, IME-safe) and the three suggestion chip views into small shared views so the new sheet reuses them without copying; the inbox's behaviour and screenshots must not change.

### 8.3 Deleted in the same change (zero production callers after)

`DayPlanner.addBlockIfFree`, `AddBlockOutcome` if unused elsewhere, `NewBlockPlacement` (the `check` function and its enum), `PlanCopy.conflict`, `PlanCopy.fitNote`, `PlanCopy.shortened`, `PlanCopy.addBlockButton`, and their tests (4.5). Grep each name first. `DaySchedule.fitMinutes`, `availableMinutes`, `defaultMinutes` stay (the default length and the inbox use them).

### 8.4 Docs to update

`docs/ui-spec-today-first.md`: replace 1.4, delete the "Not in the sheet" start-time sentence, reword 1.3 step 3 to "the default start never overlaps"; section 5 copy table (sheet buttons, placeholder, conflict string rows). Add `docs/adr` note only if the owner wants it; this is a rule change (manual add may overlap), not a structural one.

## 9. Build checklist

Order is fixed: pure tests, planner, views, canvas, then screenshots.

1. **Tests then code**: `LengthRuler` (4.1), `NewBlockRange` (4.2), `NewBlockSummary` (4.3), `NewBlockSpeech` and `PlanCopy` strings (4.4), `RulerHaptics`. `scripts/test.sh` green.
2. **Planner**: `DayPlanner.addBlock` tests (4.6) then code; then delete `addBlockIfFree` and `NewBlockPlacement` with their tests. Test suite green after each deletion.
3. **Extract** the shared title field and chip views from `BlockComposerFields`; inbox screenshots (`-blockeyInbox`) unchanged.
4. **Views**: static page first (title, swatches, collapsed rows, summary, Add, states in 1.3), then the ruler panel, then `StartTimeWheel`, then the overlap line and announcements, then After Add (feedback, scroll, highlight), last the optional suggestion row (Q3).
5. **Canvas**: `focusBlockID` scroll and highlight. Coordinate with E5b.
6. `scripts/build.sh` and `scripts/test.sh`. Grep gates: no `\u{2014}` in changed strings, no `maxTypeSize`-style `dynamicTypeSize` limit on the sheet, no raw hex, no `UIImpactFeedbackGenerator`, `crossesMidnightByEdit` not called from the sheet.
7. Review loop: `qa-engineer` (Codex per the split policy; strong model only if this is sized L), `designer` for the screenshots against the frames, `architect` for the planner change.

### 9.1 Demo flags (screenshots, `scripts/demo.sh`)

Existing: `-blockeyNewBlock` opens the sheet (800 ms after launch), `-blockeyComposerText <text>` pre-fills a title (the simulator path is `DemoScenario.composerText`, already used by the sheet's `.task`), `-blockeyOverlap` seeds a block over "Sprint planning", `-blockeyNow HH:MM` and the `BLOCKEY_NOW` env, `-blockeyEvening`, `-blockeyDayOffset n`. `BLOCKEY_EXTRA` passes any extras.

New (all inside `#if DEBUG && targetEnvironment(simulator)` in `DemoScenario`):

| Flag | Effect |
|---|---|
| `-blockeyNewBlockOpen length` or `starts` | opens that panel with no tap |
| `-blockeyNewBlockStart HH:MM` | forces the start so the overlap frame is reproducible (13:00 over the seeded meeting) |
| `-blockeyNewBlockMinutes N` | forces the length |
| `-blockeyNewBlockKeyboard off` | does not focus the title, for the keyboard-closed frames |

The Figma frames then map: Light = `-blockeyNewBlock -blockeyNewBlockKeyboard off`; Length open and Start open = plus `-blockeyNewBlockOpen`; Overlap = `-blockeyNewBlockStart 13:00`; Keyboard = default; Dark = the simulator in dark appearance; Large text = `xcrun simctl ui <device> content_size accessibility-extra-large` (and `accessibility-extra-extra-extra-large`). The simulator draws emoji as tofu, so the swatch screenshots are structural only.

### 9.2 What only the phone can verify

Scroll feel and deceleration of the ruler; whether snapping settles on a tick; the haptic per tick and its throttle; the wheel's own tick (and whether a double buzz appears); `UIDatePicker` min/max dimming and the off-grid display; whether the wheel text scales at accessibility sizes; the keyboard (Return behaviour with `axis: .vertical`, the sheet at `.large` with the keyboard up, Add above the keyboard); VoiceOver speech, the adjustable ruler, the overlap announcement debounce; the warning versus success buzz after the sheet has gone; emoji on swatches; the scroll-and-highlight after Add. A simulator screenshot is not acceptance for any of these.

## 10. Phone checklist

Device, light then dark, then once at the largest text size (Settings, Accessibility, Display and Text Size, Larger Text).

1. Tap **Add a block**. The page slides up, keyboard is up, title is focused, summary line is hidden, Add sits above the keyboard.
2. Type `Gym`. Add enables. Tap Return: keyboard closes, nothing is added, the summary line appears.
3. Tap a swatch: ring moves, name at the right of "Category" changes, no buzz. Tap the `+` swatch: the category editor opens; saving selects the new category.
4. Tap the Length row: keyboard is down, ruler appears under it, chevron flips, Starts stays collapsed. Drag the ruler: a tick per 5 minutes, the row value changes live, it snaps to a tick when it stops, it cannot pass 8h, ticks past the limit are dim.
5. Fling the ruler hard: the buzz is a ticking, not a hum. Note the feel.
6. Tap the Starts row: the Length panel closes, the wheels open. Scroll hours then minutes: the system tick on each row, **no second buzz**. Minutes move in 5s.
7. Today: rows earlier than now are unavailable. Set a start inside a meeting: the summary becomes the orange dot and `Overlaps ..., ... to .... You can still add it.` in dark ink. Add is still enabled.
8. Tap Add on the overlap: the page slides down, Today scrolls to the block, it flashes once, the meeting marker shows, a **warning** buzz, banner names the overlap. Repeat on a free time: a **success** buzz, no marker.
9. Set a length of 8h late in the day: the start clamps and the line says what happened; nothing crosses midnight.
10. Leave the page open past the start time (set start to the next 5 minutes, wait): tap Add. Message `That time has passed. Moved to ...`, nothing written; tap Add again, it writes.
11. Cancel, and swipe down, with `Gym` typed: the page closes with no prompt and nothing is added.
12. VoiceOver: the order in 5.1; swatches read name and `selected`; the rows read value and `expands`; the ruler is adjustable, swipe up and down moves 5 minutes and speaks `1 hour 5 minutes`; the three actions work; the overlap line is announced once after scrolling stops.
13. Reduce Motion on: panels open instantly, no highlight fade.
14. AX1 and AX5: title wraps to two lines, swatches wrap, rows stack, nothing is clipped behind Add, the Add label wraps.
15. 12 hour and 24 hour system settings and the Thai region: the Starts row, the wheels and the summary all follow the setting.

## 11. Open questions for the owner

Only the genuine ones. Each has my recommendation and what I did meanwhile.

**Q1. Can a manual New block go outside the day window, as a drag already can?** (0.2) Recommend **yes**: legal range is the calendar day, not before now. It matches drag and the block sheet, and the alternative (the window) kills Add for a long block late in the day. Built that way. If no, the cap becomes `windowEnd - start` and the 480 ruler is mostly dead after lunch.

**Q2. After Add on an overlap, is a warning banner right?** Recommend **yes**: the marker and the haptic already say it, the banner makes it readable and VoiceOver-spoken. Cheap to drop.

**Q3. The mock drops three shipped features: title suggestions and "Same as last" (decision Q5, today-first 1.5), "last-used category" as the default, and the `New` category chip.** Recommend: **keep suggestions and Same as last** as one optional row that is invisible with no history (so the mock is the empty state); **keep the shipped default category** (`defaultSlugForNewWork`) and offer last-used through "Same as last", not a silent pre-selection (which would shift the ring under the person after the history loads); **keep a `+` swatch** for New category. Built in that way, the optional row last so it can be cut.

**Q4. Return on the title: submit or only close the keyboard?** Recommend **close only**. Shipped is submit (`onSubmit: add`). The page now has two settings the person may want to see, and Return then Add is two taps instead of one. If quick capture matters more than the check, restore submit.

**Q5. Is the keyboard-closed sheet shorter than the keyboard-open one in the mock?** I could not read the frame. Built as one `.large` detent. If the mock shows a shorter resting height, say so and I will specify `[.height(N), .large]` with the transitions.

Everything else (no confirm on Cancel, disabled Add on an empty title, 5 minute pickers regardless of the snap setting, the 15/30/45 label rule, success versus light haptic) is decided above and cheap to reverse.

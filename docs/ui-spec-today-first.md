# UI spec: Today first, inbox demoted

Date: 2026-11-14
Author: `designer` agent (spec only, no code changed)
Status: **OWNER-ANSWERED 2026-11-14.** The six open questions in section 8 are decided. Q5 differs from the recommendation (see 1.5). Architect review of the pure-layer changes is still pending.
Builds on: `docs/design-tokens.md` (roles, spacing, radii, state recipes), `docs/ui-spec-issue-3.md` (Plan sheet, Undo banner, Place all, Workday card; none of it changes), `docs/design-review.md` S12 (no way to create a block by touching the timeline).

Owner request: "focus on the current day". Decision already made: the inbox is **not** deleted. It is demoted. Putting a block on a free slot becomes the primary action and needs no inbox step. The inbox moves behind a secondary control. Fill day stays for leftover gaps. If the owner never opens the inbox for about a week, deletion is a later, separate decision (ADR plus architect). **This spec does not design the deletion.**

Every behaviour cited below was read in the source on this date, not taken from a doc. Source lines are `Blockey/Views/` unless stated.

## 0. What the code does today (verified)

| Claim | Evidence |
|---|---|
| The only way to put a block on the day without the inbox is the toolbar `+` ("New block", `TodayView.swift:624`). It **writes** a 30 minute "New block" first, then opens the block sheet (`addBlock()`, `:737-755`). Cancel in that sheet only dismisses (`BlockDetailSheet.swift:74`), so cancelling leaves a stray "New block" on the calendar. | read |
| `addBlock()` falls back to a start time that can **overlap a meeting** when no 30 minute gap exists (`fallback`, `:740-741`). That breaks "fixed events always win". | read |
| Tapping empty time does nothing. Free-slot tap targets exist only while a task is armed (`gapLayer` draws `candidateGaps`, which is empty when `armedTask == nil`; `TimelineCanvas.swift:159`, `TodayView.swift:125-130`). | read |
| Chips for your own blocks take taps (`onTapGesture`, `TimelineCanvas.swift:247`). Meeting chips have no tap gesture. | read |
| The Inbox is the bordered pill in the bottom bar, beside "Add my Workday" (`TodayView.swift:567-576`). Its VoiceOver label reads "Inbox, 1 tasks" for one task (`:576`). | read |
| Place all N is the prominent button at the bottom of the tray, hidden at the short armed detent and when the tray has no tasks (`InboxTray.swift:72-101`). Disabled with a reason line when nothing fits. | read |
| The armed flow: tap a task in the tray, `onArm` shrinks the tray to `.height(112)` (does not dismiss), the armed bar and "Tap to place" slots appear, tap a slot places it (`TodayView.swift:196-204, 782-792`). After a place, `disarm()` returns the tray to `.medium` and leaves it open. | read |
| `plannableWindow` is the whole planning window on any day that is not today, **including past days** (`:77-80`). So today you can add blocks to yesterday. | read |
| The composer (title field, suggestion chips, duration chips, category chips, New category) lives privately inside `InboxTray` (`:103-160, 171-359`). Draft state is `ComposerDraft` plus `ComposerSuggestionRow`, both pure and tested. Duration and category reset to 30 min and the default category every time the tray opens. Nothing remembers the last choice. | read, grep |
| `DayPlanner.addBlock(title:range:categorySlug:inputs:)` already writes one block with no source task and records the day for the streak (`Planning/DayPlanner.swift:672-684`). The write itself needs no new `BlockWriting` method. The re-check before writing does need planner code: see the architect fixes in section 10. | read |
| `DaySchedule.firstFit` already takes `notBefore` (`Scheduling/DaySchedule.swift:63`). `DaySchedule.snap` and `gaps` exist. | read |
| No usage counter exists, so nothing records whether the inbox is opened. | grep: no `analytics`, `telemetry`, `openCount` |

Consequence: this is a small addition to what exists, not a new subsystem. One new sheet, one new tap target on the timeline, one moved control.

## 1. Today as the home of the day: creating a block

### 1.1 Two ways in, one sheet

1. **Tap free time** on the timeline (the direct way).
2. **Add a block** button in the bottom bar (the way when you do not want to aim).

Both open the same sheet. The toolbar `+` is **removed**: it duplicates the button, sits in the hardest thumb corner, and its write-then-edit behaviour is the stray-block bug above.

### 1.2 Flow, tap free time

1. User taps an empty part of the timeline on a day that accepts new blocks (section 4) while nothing is armed and no sheet is up.
2. The app resolves the tap to a start time (rule below). On success: light haptic (`.sensoryFeedback(.impact(weight: .light))`, the same one the drag already uses), then the **New block** sheet opens with the title field focused.
3. User types a title. Optionally taps a suggestion chip (fills title, length and category in one tap), a length chip, or a category chip.
4. User taps **Add block at 2:30 PM**, or the keyboard's Done key. The sheet closes and the banner says `Added “Gym” at 2:30 PM`.

Fewest taps: **2 taps plus typing** (tap the gap, press Done). With a suggestion: 3 taps (gap, chip, Add). No time field, no category step unless the user wants to change it.

**Resolving a tap (rule).** Snap first, then clamp, the same order `gapLayer` uses and documents (`TimelineCanvas.swift:188-196`): snap the tapped time to `snapMinutes`, then clamp the start into the free gap so the block's **minimum length of 15 minutes** still fits (`gap.end - 15 min` is the latest start). Free gaps come from `DaySchedule.gaps(busy:within: plannableWindow, minimumDuration: 15 min)`; 15 minutes matches the summary line (`TodayView.swift:408`) and the shortest length chip. If the tap is not in such a gap, nothing opens; the reason depends on where it landed (table in section 6).

This rule must live in `Scheduling/` as a pure function with tests (project invariant), not in the gesture closure. See section 7.

### 1.3 Flow, Add a block button

1. User taps **Add a block** in the bottom bar.
2. The start time is the **first free 15 minute gap from now** (today) or from the start of the planning window (other days): `DaySchedule.firstFit(duration: 15 min, in: gaps, notBefore: isToday ? now : nil)` then snapped. Same sheet, same fields.
3. If there is no such gap, the button is disabled (section 6, full day). It **never** falls back to an overlapping time.

### 1.4 The sheet: New block

Presented with `.sheet(item:)` from its own `@State` request (not a case of `Sheet`, which has no payload). Detent: `.large` only. Reason: the title field is focused on open, so the keyboard is up, and a `.medium` sheet would be left with almost no room above it. **Unverified on a device.** If the owner finds `.large` heavy, `[.medium, .large]` is the alternative to try. The timeline context stays in the sheet's first line.

Top to bottom (spacing from `Spacing`, roles from `TypeRole`, all inside the 16pt page margin):

| Element | Role and spec |
|---|---|
| Navigation bar | Inline title `New block` (`screenTitle`). Leading `Cancel`. No trailing button; the primary action is pinned at the bottom, within thumb reach. |
| Context line | `supporting`. Today: `Today, 2:30 – 3:00 PM`. Other days: `Thursday, 2:30 – 3:00 PM`. The time range is `timeRangeText(range)` (`TimelineCanvas.swift:369`), so it updates when the length chip changes. VoiceOver reads it as one element. |
| Title field | `rowTitle`, `controlFill` well, `Radius.card`, 12pt padding, `minTap` height. Placeholder `What will you do?`. Return key label Done and submits. Trimmed and capped by the existing `ComposerTitle` rules. |
| Suggestion chips | The existing row (hidden when nothing matches, no reserved space). Same component, same behaviour. |
| Length chips | The existing duration chips (`15m 30m 45m 1h 1.5h 2h`, via `SuggestionChipText.duration`). Default `30m`, or the longest preset that fits if less than 30m is free. A chip that does not fit is **disabled**, not hidden, and a footnote says why (below). |
| Category | The existing chip row, collapsed line and `New` chip, **unchanged**, including the full list sheet. Default `catalog.defaultSlugForNewWork` (the same default `addBlock()` uses today). |
| Fit note | `supporting`, shown only when at least one length chip is disabled: `Only 45m free here.` |
| Inline error | `label` with the `warning` symbol, text `inkPrimary`: see states. Sits directly above the button. |
| Primary button | Pinned with `safeAreaInset(edge: .bottom)` so it rides above the keyboard. Full width, `control` role, accent fill, `onAccent` label, `Radius.card`, `minTap` height. Label `Add block at 2:30 PM`. |

The Add button is disabled while the trimmed title is empty. Disabled recipe from `design-tokens.md` 4.4 (accent at 30 percent). VoiceOver hint on the disabled button: `Type a title first`.

**Reuse.** Extract the composer's title field, suggestion chips, length chips and category rows out of `InboxTray` into one shared view, `BlockComposerFields`, bound to a `ComposerDraft` and a `ComposerSuggestionRow`. The inbox keeps using it. The only differences are the submit action (add to inbox vs add block) and that the new sheet passes an `availableMinutes` limit. Suggestion sources (`loadSuggestionSources`, `InboxTray.swift:367-381`) move with it, so both screens suggest from the same history.

**Fitting a suggestion.** A suggestion chip can carry a length longer than the free time (`ComposerDraft.apply` sets `minutes` directly). After applying, clamp `minutes` to what fits and show once, in place of the fit note: `Shortened to 45m to fit the free time.` Clamp rule is pure (section 7).

**Re-check on Add.** Before writing, the sheet re-reads the day (`calendars.contents(for:ignoring:)`, already used by `reload()`) and checks the chosen range against the fresh `busy`. A meeting may have arrived while the user typed. If the range now overlaps, nothing is written, the sheet stays open with the text kept, and the nearest later fit is offered (`firstFit` with `notBefore` set to the chosen start). Fixed events win even when the user's own tap was valid a minute ago.

After a successful add: dismiss, `reload()`, banner `Added “Gym” at 2:30 PM` (no Undo; consistent with `ui-spec-issue-3.md` 3, which gives Undo only to template and Fill day. Delete is two taps from the block sheet). Banner timer pauses while the sheet is open: add `newBlockRequest != nil` to `isBannerTimerPaused`.

### 1.5 Last used, offered as a suggestion (owner decision, Q5)

Nothing is pre-filled. The sheet still opens on the defaults (`30m`, default category). When a last-used pair exists, the suggestion row shows one extra chip first: `Same as last: Focus, 1h`. Tapping it sets category and length together, and still respects the fit clamp above. It is hidden when nothing matches, like the other chips, and never reserves space.

**Decided (architect, 2026-11-14): derive it from calendar history, not a stored setting.** `blockHistory` samples are already loaded newest first with slug and minutes (`CalendarService.swift:218`, `BlockHistory.swift:36-42`, `InboxTray.swift:375`). One pure function in `Catalog/` returns the first sample that has a category. A sample whose URL was stripped in Calendar.app has no category and is skipped. It is global, not per day. Caveats: the source is the most recently *started* block, not the most recently created one (`BlockHistory.swift:59`); and the chip is hidden when the top title suggestion already gives the same category and length, since the per-title history covers that case. No new setting, no backup field, and it survives the weekly reinstall. Copy: the chip text above is a draft.

Not in the sheet, deliberately (fewer decisions): start-time editing (drag the block, or open it), a "save for later" toggle that would feed the inbox, repeat, notes.

## 2. Where the inbox goes

### 2.1 The control

- **Where:** trailing toolbar item on Today, in the slot the `+` leaves. Order: Inbox button, then the existing More menu (`⋯`).
- **Look:** SF Symbol only. No visible word, to keep the bar quiet. Minimum 44 x 44.
- **Symbol and count rule:**

| Open tasks | Symbol | Count shown | VoiceOver label |
|---|---|---|---|
| 0 | `tray` | none | `Inbox, empty` |
| 1 to 99 | `tray.full` | the number, `label` role, beside the symbol | `Inbox, 1 task` / `Inbox, 4 tasks` |
| 100 or more | `tray.full` | `99+` | `Inbox, more than 99 tasks` |

The count is `openTasks.count`. Today `isDone` is always false (`CLAUDE.md` gap 2), so this equals all tasks. If completion ever lands, the count stays "open tasks" with no change here. This also fixes the current "Inbox, 1 tasks" label.
- **Hint:** `Opens your saved tasks`.
- **Tap:** opens the existing `InboxTray` at `.medium`, exactly as `defaultBar` does now (`inboxDetent = .medium; sheet = .inbox`).
- Hidden while a task is armed? No. The tray is already open then. When the tray is up, the button stays visible and inert (tapping it again does nothing new).

Why the toolbar and not the More menu: the count must be visible so the owner can see the inbox is still there, and during the one-week trial a menu item would make "never opened" mean "never found".

### 2.2 The inbox itself

Unchanged: composer, task list, row notes, swipe to delete, Place all N, banner copy. Changed only:

| Where | Now | New |
|---|---|---|
| Empty state body (`InboxTray.swift:446`) | `Add what needs doing, then tap it to drop it on the day.` | `Things that did not fit your day wait here. Type one above to save it for later.` |
| Empty state title | `Inbox is empty` | unchanged |

This is truthful about the inbox's new job. The app itself still feeds it: template rows that did not fit, "Return to inbox" in the block sheet, and Clear the day (all verified in `DayPlanner`: `stamp`, `returnToInbox`, `clear`). So the inbox does not go quiet just because the owner stops typing into it. That matters for the trial: a non-empty badge may come from the app, not from the owner.

### 2.3 The armed flow must still work

Nothing about arming changes. Open the tray from the toolbar, tap a task, the tray drops to `.height(112)`, slots show "Tap to place", tap one, it places and the tray returns to `.medium`. The Cancel and Tomorrow buttons on the armed bar are unchanged.

Two rules the new tap target adds:

1. **Free-time tap is off while anything else owns the screen:** `armedTask != nil`, `sheet != nil`, or `selectedBlock != nil`. While armed, a tap on a free area that is not a candidate slot does nothing, as now. While the tray is open at `.medium` (background interaction is enabled up through `.medium`), a tap on the timeline also does nothing. Reason: a second `.sheet(item:)` on the same view while one is up is not reliably presented. The cost is a silent no-op while the inbox is open, which is acceptable because the user is in inbox mode.
2. The tap layer sits **under** the candidate slots and the block chips so their own gestures win.

## 3. Fill day / Place all N

- **Where it lives now:** unchanged, in the inbox tray (`InboxTray.bottomArea`). It is the full width bottom button `Place all 4 for today`, shown when the tray has tasks and is not at the armed detent. Disabled with `Nothing fits in the time you have left.` when nothing fits. Its Undo banner is shown in the tray, as built.
- **When it is shown:** only inside the inbox. Today shows no Place all control.
- **Why not surface it on Today:** it would put the inbox back on the main screen, and it would muddy the one-week test (the owner would be using inbox contents without opening the inbox). Recommendation in Q4.
- **Leftover gaps:** unchanged semantics. It fills the gaps still free after the user's own blocks, first fit, never overlapping a fixed event (`DayPlanner.fillDay`, `DaySchedule.firstFit`).
- No copy changes. `PlanCopy.placeAllTitle` and `placeAllReason` keep their strings, so their tests stay as they are.

## 4. Past and future days

| Day | Tap free time | Add a block button | Add my Workday | Everything else |
|---|---|---|---|---|
| Today | works, never before now | works | works | unchanged |
| Future (tomorrow, any later day) | works anywhere in the planning window | works, first fit from the start of the window | works | unchanged |
| Past | **does nothing** | **replaced** by `Back to today` | **hidden** | existing blocks can still be opened, moved and deleted |

"Past" means the selected day is before today (`selectedDate < startOfDay(now)`). Today the app lets you plan into yesterday (section 0). That is not a use case for "focus on the current day", and the first-fit rules assume forward planning.

On a past day the bar shows one line, `supporting`: `This day has passed.`, and one prominent button, `Back to today` (calls the same action as the header's `Today` button). Layout does not jump: it is one button in the same bar.

Opening the app always lands on today (`selectedDate = Date()`, already true). The header chevrons and `Today` pill are untouched. Nothing else changes for other days; "today first" here means the primary controls are tuned for today and tolerate future days, not that other days get new features.

## 5. Copy (every new or changed string)

No "Stamp", no em dashes. Curly quotes are `“ ”`. Times use `.formatted(date: .omitted, time: .shortened)`.

| Where | String |
|---|---|
| Bar, primary | `Add a block` (symbol `plus`) |
| Bar, template (unchanged) | `Add my Workday` / `Set up a template` |
| Bar, full day, today | `No free time left today.` + text button `Try tomorrow` |
| Bar, full day, other day | `No free time on Thursday.` / `No free time tomorrow.` (no button) |
| Bar, past day | `This day has passed.` + button `Back to today` |
| Toolbar inbox, hint | `Opens your saved tasks` |
| Toolbar inbox, labels | `Inbox, empty` / `Inbox, 1 task` / `Inbox, 4 tasks` / `Inbox, more than 99 tasks` |
| Sheet title | `New block` |
| Sheet buttons | `Cancel` / `Add block at 2:30 PM` |
| Sheet, title placeholder | `What will you do?` |
| Sheet, button hint when disabled | `Type a title first` |
| Sheet, fit note | `Only 45m free here.` |
| Sheet, after a suggestion is shortened | `Shortened to 45m to fit the free time.` |
| Sheet, time taken meanwhile, later fit exists | `That time is no longer free. The next free time is 3:00 PM.` (button then reads `Add block at 3:00 PM`) |
| Sheet, time taken meanwhile, none left | `That time is no longer free, and nothing else fits today.` (button disabled, `No free time`) |
| Sheet, calendar refused the write | `Couldn’t save the block to your calendar. Nothing was added. Try again.` |
| Banner, success, today | `Added “Gym” at 2:30 PM` |
| Banner, success, other day | `Added “Gym” for Thursday at 2:30 PM` |
| Banner warning, tapped a gap under 15 minutes | `That gap is under 15 minutes. Tap a longer one.` |
| Banner warning, tapped time that has passed | `That time has passed. Tap a later time.` |
| Banner warning, tapped outside planning hours | `That is outside your planning hours. You can change them in Settings.` |
| Empty day card, with template, body | `Add your Workday for a ready-made day, then tap any free time to add more.` (was `...then drop anything else into the gaps.`) |
| Empty day card, no template, extra line under the body | `Or tap any free time to add a block.` |
| Inbox, empty body | `Things that did not fit your day wait here. Type one above to save it for later.` |
| VoiceOver, free slot | label `Free slot`, value `10:00 AM to 11:30 AM`, hint `Opens the new block form` (armed hint unchanged) |

Words used on purpose: "block", "free time", "inbox", "Workday", "planning hours" (matches the Settings section "Planning window" in spirit; the Settings picker labels are `Day starts` and `Day ends`, `SettingsView.swift:48-49`). "Free slot" stays as the VoiceOver name because it is already what armed mode says.

## 6. States

### 6.1 Bottom bar

| State | Content |
|---|---|
| Default (today or future, has room) | `Add a block` (prominent, leading) and `Add my Workday` (bordered). Both flex. Same `HStack`, stacked as a `VStack` at accessibility sizes, as now. |
| No template for the day | Second button reads `Set up a template`, as now |
| Full day (no 15 minute gap) | `Add a block` is disabled. One `supporting` line above the buttons (copy above). Today also gets the text button `Try tomorrow` (same action as the armed bar's `Tomorrow`, `shiftDay(1)`). |
| Past day | Section 4 |
| Armed | The armed bar replaces the default bar, as now |
| Plan sheet writing, banner showing | unchanged |

Spacing in the bar follows the token sweep (`design-tokens.md` section 2): 16pt side margin, 8pt gaps. Do not add new values.

### 6.2 Timeline tap

| Tap lands on | Result |
|---|---|
| Free gap of 15 minutes or more, in the planning window, not in the past | Sheet opens (section 1.2) |
| A gap shorter than 15 minutes | Warning banner `That gap is under 15 minutes. Tap a longer one.` |
| Before now, on today | Warning banner `That time has passed. Tap a later time.` |
| Outside the planning window | Warning banner `That is outside your planning hours. You can change them in Settings.` |
| A meeting (no tap gesture of its own) | Nothing. No banner, no haptic. |
| One of your own blocks | Opens the block sheet, as now |
| While armed, while any sheet is up, or on a past day | Nothing |

Warnings follow the existing banner rules: warning symbol, `inkPrimary` text, 7 second life, sticky under VoiceOver, no Undo.

**Undo risk (architect).** Any new banner replaces the pending one, and a banner drops a pending Undo (`ui-spec-issue-3.md:180`). So a mis-tap warning shown after Fill day would remove Fill day's Undo. The engineer must not show the no-free-time warning or the added banner while an Undo banner is pending, or must keep that Undo alive. Pick one in the build and pin it with a test.

### 6.3 New block sheet

| State | What shows |
|---|---|
| Default | Title focused, empty. Add disabled. Length `30m` selected (or the longest fitting preset). |
| Typing | Add enabled once the trimmed title is not empty. Suggestion chips appear after the existing 250 ms debounce. |
| Constrained | Some length chips disabled, fit note shown. A disabled chip has no hint about the reason in VoiceOver beyond `Not enough free time`. |
| Writing | Add disabled until the call returns (it is synchronous, so this is momentary). No spinner. |
| Error | Inline `Couldn’t save the block to your calendar. Nothing was added. Try again.` Text and choices kept. Add re-enabled. |
| Stale (a meeting arrived) | Inline conflict line and updated button, or the disabled "no free time" variant. Nothing written. |
| Success | Sheet dismisses, banner as in section 5. |
| Cancel or swipe down | Nothing written, nothing saved. A typed title is discarded without a prompt. |

### 6.4 Whole day

| State | What shows |
|---|---|
| **Empty day** (no meetings, no blocks) | The existing empty-day card, with the two changed lines above. The bar's `Add a block` is the primary. The card still offers the Workday, because on a blank day with a template that is the biggest single step. Taps on the timeline outside the card still open the sheet. |
| **Meetings only** | No card. Summary line unchanged. Free gaps are tappable. |
| **Full day** | Section 6.1 full-day bar. The summary line still reads `... · 0 min free`. |
| **No free gap but blocks exist** | Same as full day. |
| **Inbox empty** | Toolbar `tray`, no count. Tray empty state as in section 2.2. |
| **Loading** | None, as today. `contents` is synchronous. |

### 6.5 Accessibility

- **VoiceOver:** each free gap is an element (`Free slot`, range value, hint) with the activate action opening the sheet. Today the gap elements only exist while armed. Reading order: gaps are drawn before blocks in `overlays`, so VoiceOver would read every free slot first, then the blocks. A day of six gaps read ahead of the schedule is poor. **I could not test VoiceOver.** The engineer must check the order on the device and, if wrong, give gaps and blocks one time-sorted order (for instance `accessibilitySortPriority` from start time, or one sorted container). The bar button and the toolbar inbox button are plain buttons with the labels above, so VoiceOver users never need the gesture.
- **Focus:** on open, focus lands on the title field. After a successful add the banner is announced by the existing `onChange(of: banner?.id)` handler; no extra announcement.
- **Dynamic Type:** the sheet and bar scale fully (the cap at `accessibility1` is for chips only, `design-tokens.md` section 1). At accessibility sizes the bar stacks, the length chips scroll sideways with a minimum 44pt height, the category line uses the existing collapsed layout, and the Add button wraps to three lines with a 44pt minimum. The toolbar inbox button keeps its 44 x 44 target; the count is `label` role, not custom size.
- **Contrast and targets:** all colours come from `ColorRole`; the new sheet introduces none. Disabled chips use the disabled recipe (contrast exempt, `.disabled(true)` set). Tap targets 44pt: toolbar button, chips, Add button.
- **Colour is never the only signal:** the inbox state differs by symbol (`tray` vs `tray.full`) and the digits, not by tint.
- **Reduce Motion:** no new animation beyond the existing banner transition and the sheet itself.

## 7. Impact

Size key: S small (under 60 lines), M medium, L large. Estimates are mine, not measured.

| File | Change | Size |
|---|---|---|
| `Views/TodayView.swift` | Remove toolbar `+` and `addBlock()`. Add the inbox toolbar button. Rebuild `defaultBar` (Add a block, template, full-day and past-day variants). Add `newBlockRequest` state and `.sheet(item:)`. Add the tap handler and its banner warnings. Past-day rule. Extend `isBannerTimerPaused`. Update the empty-day card copy. Update the file comment at line 4-5. | L |
| `Views/TimelineCanvas.swift` | New inputs: `openGaps: [TimeRange]` and `onTapFreeTime(Date)`. A tap layer under the chips. Accessibility elements for free gaps when unarmed. | M |
| `Views/NewBlockSheet.swift` (new) | The sheet in section 1.4. | M |
| `Views/BlockComposerFields.swift` (new) | Extracted from `InboxTray`; shared. | M |
| `Views/InboxTray.swift` | Use `BlockComposerFields`. New empty body copy. Nothing else. Armed detent, Place all, banner copy untouched. | M |
| `Scheduling/DaySchedule.swift` (**architect review**) | Two pure functions: resolve a tapped time against gaps (returns a start, the room to the end of the gap, or a reason: busy, too short, passed, outside hours), and fit a wanted length to available time. | S |
| `Planning/PlanCopy.swift` (**architect review**) | Pure string functions for the new copy that takes numbers or days: no-free-time line, added-banner line, conflict line. Foundation only, like the rest of the file. | S |
| `Planning/DayPlanner.swift` (**architect review**) | The doc comment on `addBlock` names "the `+` New block button" (line 672); it will be stale. **Code change (architect):** the re-check before writing (fresh `busy`, overlap means nothing is written) lives here, not in the view, following the `.written`/`.stale` outcome precedent at `DayPlanner.swift:210-213`. No new `BlockWriting` method. | S |
| `Scheduling/DaySchedule.swift`: `plannableWindow` | **Architect:** the past-day rule is a pure `DaySchedule.plannableWindow(...)` with tests, replacing `TodayView.swift:77-80`. It feeds `planInputs` (`TodayView.swift:763`), so stamp, Fill day and Place all also respect it: a past day plans nothing. | S |
| `Catalog/` last-used function | One pure function over `blockHistory` samples, section 1.5. Foundation only. | S |
| `Calendar/` | **No change.** `EKEvent` stays where it is. The sheet reads the day through `calendars.contents(for:...)`, which `TodayView.reload()` already uses. | none |
| `Models/`, SwiftData | **No change.** No new setting, so no backup field (CLAUDE.md gap 6 stays closed). | none |
| `docs/adr/007-*.md` | **Addendum, not a new ADR.** ADR 007:126 and ADR 006:108 still cite the `+` button and will go stale; fix both when the `+` is removed. | S |

**Tests that change or are new** (Swift Testing, dates built with `Calendar.current`):

- `BlockeyTests/DayScheduleTests.swift`: new cases for tap resolution (mid-gap, snap then clamp near the end of a gap, tap inside a meeting, gap under 15 minutes, before now, outside the window, snap 5/10/15/30) and for fitting a length.
- `BlockeyTests/PlanCopyTests.swift`: new strings. The existing Place all and inbox note assertions (lines 66-77) stay valid because those strings do not change.
- `BlockeyTests/StreakStoreTests.swift:214`: `addBlock` through the planner still passes; the test name mentions "the New block button", rename for accuracy.
- A new test that a start from the first-fit rule never overlaps a fixed event, including the case where no gap exists (replaces what the old fallback got wrong).
- No view tests exist (no UI test target; `Glob *UITests*` found none), so the views are verified by the simulator run and the owner's phone.
- `TitleSuggestionsTests` pin `DefaultTitles.newBlock` ("New block"). The constant stays (templates still use it), so those tests do not change.

**Things the engineer must not break** (from `ui-spec-issue-3.md`, all in code and untouched by this spec): the Plan sheet and its Skip preview, the Undo banner and its timing, Place all N and its reason line, the first-launch Workday card (`starterCard`), the starter card's gating on `armedTask == nil`.

**Demo and screenshots:** `scripts/demo.sh` flags (`wantsInbox`, `wantsComposerNew`, etc.) keep working because the inbox still exists. Existing screenshots of the bottom bar will no longer match. Do not "fix" emoji from a simulator screenshot.

## 8. Owner decisions (answered 2026-11-14)

1. **Sheet height:** full (`.large`). Try half height on the phone if it feels heavy.
2. **Toolbar `+`:** removed. This also removes its stray-block and overlap bugs.
3. **Past days:** read-only for adding. Existing blocks stay editable.
4. **Place-all shortcut on Today:** no. Fill day stays inside the inbox.
5. **Remember last category and length:** not auto-filled, but offered as a suggestion chip. See 1.5. This overrides the designer's recommendation of no.
6. **Judging "never opens the inbox":** the badge and the owner's own memory, for about a week. No counter, no analytics.

## 9. What I could not verify

- **Nothing was seen on a screen.** I did not run the simulator or look at a screenshot, and I cannot see a device. All layout is reasoned from code and the token document.
- **The simulator cannot render emoji at all** (`CLAUDE.md`). Category and suggestion glyphs fall back to symbols there. Anything about how a chip looks with its emoji needs the owner's phone.
- **Whether a new tap layer under the chips fights the scroll view or the chips' gestures.** SwiftUI hit-testing order here is not something I can confirm by reading. The chip gestures are `onTapGesture` and a long-press-then-drag; a tap layer on the grid should lose to them, but the engineer must try it with the scroll, a long press on a block and a tap on a meeting.
- **The sheet detent with the keyboard up, the pinned button riding above the keyboard, and VoiceOver reading order** (section 6.5). All unverified.
- **What the 112pt armed tray actually shows.** The tray's composer alone looks taller than 112pt, so I could not tell from code what is visible at that detent. I changed nothing about it.
- **Contrast.** No new colour pair is introduced, so no new measurement. The ones I rely on are in `design-tokens.md` section 5, which are hand-computed with an unrun script (see its section 9).
- **The estimates in section 7** are guesses from reading, not measured.

## 10. Architect review (2026-11-14)

Verdict: the layering is sound. `DaySchedule.swift` and `PlanCopy.swift` import only Foundation, so the proposed pure functions break no rule, and `addBlock` already writes a block with no source task (`DayPlanner.swift:675-683`). Fixed events still win: `busy` includes them (`Block.swift:135`), and snap-then-clamp matches `TimelineCanvas.swift:193-196`. Four fixes were folded into this spec:

1. The re-check before writing belongs in `DayPlanner`, not the view (section 7).
2. "Last used" derives from calendar history (section 1.5).
3. The past-day rule is a pure `DaySchedule.plannableWindow`, and it also governs stamp, Fill day and Place all (section 7).
4. A new warning or banner must not drop a pending Undo (section 6).

Not verified: nothing was built or run, and gesture behaviour is unverified.

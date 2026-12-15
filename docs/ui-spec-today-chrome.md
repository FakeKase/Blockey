# UI spec: Today chrome, banner and empty states (E6, issue #16)

Status: designer deliverable for sprint 2 story E6. Input to `frontend-engineer`, then `qa-engineer`. No app code is changed by this document.

Written 2026-12-15 against branch `sprint-2` (HEAD `abbb805`). Sources: `CLAUDE.md`, `docs/sprint-2-plan.md` (E6, E8), `docs/design-tokens.md`, `docs/ui-spec-today-first.md` section 6, `docs/ui-spec-issue-3.md` section 6, `docs/ui-spec-chip-anatomy.md`, and the code in `Views/TodayView.swift`, `Views/PlanBannerView.swift`, `Views/InboxTray.swift`, `Views/TodayFirstRules.swift`, `Views/DesignSystem/`, `Planning/DayPlanner.swift`. Screenshots read: `e3-light-default`, `e3-light-ax3`, `qa-e3-empty`, `e7-inbox-ax3` (scratchpad).

Line numbers drift fast in `TodayView.swift`, so this spec cites symbols. Every claim below was checked against the code; where it could not be, it says so.

## 0. Decisions in one screen

1. **Nothing merges into the day header.** The navigation bar stays (More and the inbox live in it, and the streak sits in a slot that is empty otherwise). Height comes back from the accessibility layout and a header size cap instead (section 1.4).
2. **Toolbar hierarchy**: inbox is the one stateful control, More is the constant overflow at the trailing edge, the streak is a read-only status at the leading edge and the quietest of the three.
3. **Day header, default sizes**: layout unchanged (chevron, title and summary, optional Today button, chevron). Chevron hit frames go flush to the screen edge so the glyph's visible edge lands on the 16pt margin. Header hairline becomes the `hairline` token.
4. **Day header, accessibility sizes**: title row with both chevrons trailing, summary on its own full-width row below with no truncation, Today button on a third row. The header and the toolbar are capped at `accessibility1`, like the canvas.
5. **One 16pt margin**: already applied to the header, the action area (so the banner and the armed bar) and the inbox tray footer. The work is optical (the chevron glyph) and one deliberate exception (the banner's internal 12 and 4).
6. **Colour leftovers**: banner check mark `inkPrimary` (D4, success has no colour), banner and armed-bar warning symbol `warning`, banner chevron `inkTertiary`, streak flame `inkPrimary` when active and `inkSecondary` when at risk (open question A1), streak words `inkPrimary` and `inkSecondary`. No new colour token.
7. **Floating cards get a 1pt `hairline` edge** (banner, starter card, empty-day card, armed bar), because in light mode a material card on `canvas` is nearly invisible (`qa-e3-empty.png`).
8. **A secondary button style is added** (`SecondaryButtonStyle`, `controlFill` fill, `inkPrimary` label), replacing the system `.bordered` on Today. `.bordered` today is a tinted system fill and does not follow tokens 4.4.
9. **Empty states keep every shipped string.** No copy changes. Two layout changes: the armed bar stacks its buttons in the no-fit state, and the empty-day illustration is hidden at accessibility sizes.
10. **Q7**: after "Add my Workday" writes at least one block and an inbox task exists (or was just created), the inbox opens at `.medium`, on both completion paths. Never on stale, failure, nothing written, a past day, or while armed.
11. **Undo in the tray**: stays visible because the tray renders the banner above "Place all". Because Q7 puts the tray under the thumb automatically, a tap on the message body of a banner that carries Undo must not dismiss it (E8 generalises this).

## 1. Toolbar and day header

### 1.1 What exists (verified)

- `body` is a `NavigationStack` with `navigationTitle("")`, `.inline`, the toolbar, `dayHeader` in a top `safeAreaInset` and `actionArea` in a bottom one.
- `toolbarContent`: leading, the streak label (Today only, only when `StreakCopy.badge` is non-nil); trailing, the inbox button (`InboxBadge` symbol plus count, 44 x 44 minimum); trailing, `Menu` "More" (`ellipsis.circle`).
- `dayHeader`: `HStack(spacing: Spacing.sm)` of a 44 x 44 previous-day button, a `VStack` of `titleLine` and `summaryLine`, `Spacer`, a bordered "Today" button when not today, and a 44 x 44 next-day button. Padding is `Spacing.pageMargin` horizontally and `Spacing.xxs` vertically. Then the all-day line, then a system `Divider()`, on `.bar`.
- The e3 screenshots predate E7's uniform margin. Their asymmetric chevrons (left glyph centre about 24pt from the edge, right about 33pt) were the old 4 and 12pt paddings. Now both centres sit 38pt from the screen edge.

### 1.2 Toolbar hierarchy

| Item | Role | Placement | Treatment |
|---|---|---|---|
| Inbox | The only toolbar control with state. Opens the saved tasks. | Trailing, left of More | Symbol from `InboxBadge.symbol(count:)`, count in `label` role, `inkPrimary`. Frame 44 x 44 minimum. Unchanged. |
| More | Overflow: Templates, Settings, Clear the day | Trailing, outermost | `ellipsis.circle`, system tint (accent = ink). Unchanged. Label "More". |
| Streak | Read-only status, not a button | Leading, Today only | Words in `label` role. Active: `inkPrimary` words, filled flame in `inkPrimary`. At risk: `inkSecondary` words, outline flame in `inkSecondary`. |

Rules:

- Order of weight, strongest to quietest: inbox, More, streak. The filled capsule of the system toolbar already separates the controls from the status.
- Colour is never the only signal: active versus at risk differs by `flame.fill` versus `flame` and by the words ("5-day streak" versus "Keep your 5-day streak", shipped in `StreakCopy.badge`).
- No streak item at all when there is no streak or it is broken, and no streak on other days. Unchanged.
- Dynamic Type: the toolbar content is capped at `accessibility1` (section 1.4). The existing `fixedSize` and `minimumScaleFactor(0.6)` at accessibility sizes stay as the safety net.

### 1.3 Why nothing merges into the header

The acceptance asks what merges into the header to give the timeline height back, or why nothing does. Options weighed:

| Option | Height gained | Verdict |
|---|---|---|
| Move the streak into the summary line | 0. The navigation bar stays for More and the inbox, so the row is still there. | Reject. It also undoes the owner's move of the streak to the top left (see the comment on `titleLine`). |
| Move the day title to the navigation bar's `principal` slot | About 20pt (the title line leaves the header) | Reject. The streak pill is about 164pt wide at default size in `e3-light-default.png` (up to about 210pt with longer text) and the two trailing buttons take about 120pt, which leaves about 70 to 100pt in the middle of a 393pt screen. "Wednesday" in `dayTitle` does not fit beside them, and at accessibility sizes nothing does. |
| Remove the navigation bar and build one custom row | About 50pt | Reject for E6. It means rebuilding inbox and More as custom controls (losing the system glass and Menu behaviour) and fitting five controls in one row. It is a rewrite, not an M story. Recorded as open question A2 in case the owner wants it later. |
| Put the summary on the title row at default size | About 17pt | Reject. The longest summary ("Your meetings are in. Add your Workday to fill the rest.") needs two lines in the column between the chevrons. |

Measured from `e3-light-default.png` (pre-E7 margins, so within a few points): the header is about 51pt tall at default size. From `e3-light-ax3.png`, about 110pt at accessibility3, with the toolbar row about 51pt above it, which is the "quarter of the screen" the brief mentions (about 220pt of 852pt including the status bar). These are my estimates from pixels at 3x, not instrumented.

So the height comes from the accessibility layout (1.4), not from merging.

### 1.4 Header layout

**Default sizes** (everything except `isAccessibilitySize`):

```
[ chevron.left 44x44 ] [ dayTitle / summary ] ........ [ Today ] [ chevron.right 44x44 ]
```

- Title: `dayTitle` (title3, semibold, rounded), `inkPrimary`. Summary: `supporting`, `inkSecondary`, `lineLimit(2)`.
- HStack spacing `Spacing.sm` (12). Vertical padding `Spacing.xxs` (4). Unchanged.
- **Chevron alignment (the open point from E7).** Today both chevron frames sit inside the 16pt margin, so the visible glyph edge is about 33pt from the screen edge, 17pt in from the streak pill, the all-day line and the bar buttons, which all sit at 16. A 44pt target with a narrow glyph needs the margin to apply to the glyph, not the frame. Spec:
  - The two chevron frames stay 44 x 44 with the same `contentShape`.
  - The header `HStack` has no horizontal padding on the chevron side: the previous-day frame starts at the screen's leading safe-area edge, the next-day frame ends at the trailing edge.
  - Glyph: `.font(.body.weight(.semibold))`, with `.dynamicTypeSize(...DynamicTypeSize.xxxLarge)` on the glyph so it cannot balloon (it scales to huge in `e3-light-ax3.png`). A `body` chevron is about 10pt wide (estimate), so its visible edge lands about 17pt from the screen edge, within 2pt of the margin. The builder checks this in a screenshot and may adjust the frame inset by at most 2pt. No other value is allowed.
  - The title column keeps its position relative to the chevron (12pt after the frame).
  - The all-day line keeps `pageMargin` on both sides. Unchanged.
- "Today" button (not today only): secondary style, `control` role, `controlSize(.small)`, minimum height 44. It sits left of the next-day chevron.
- Under the header, replace the system `Divider()` with a 1pt rule in `ColorRole.hairline` (`stroke.hairline`). Background stays `.bar` (D5).

**Accessibility sizes** (`typeSize.isAccessibilitySize`). Same elements, different arrangement, built with `AnyLayout` as the file already does elsewhere:

```
Row 1: [ dayTitle ] ......................... [ chevron.left ][ chevron.right ]
Row 2: summary, full width, wraps, no ellipsis
Row 3 (not today only): [ Today ] (leading)
```

- Row 1: chevrons grouped at the trailing edge, 44 x 44 each, no gap between, frames flush to the trailing edge as above. Title is leading at `pageMargin`.
- Row 2: summary at `pageMargin` both sides, `lineLimit(nil)` and `fixedSize(horizontal: false, vertical: true)`.
- Row 3: the Today button, `Spacing.xxs` below the summary.
- Row spacing `Spacing.xxs`. Vertical padding `Spacing.xxs`.
- Why the old layout truncated (probable cause, not proven): the summary already gets `lineLimit(nil)` at accessibility sizes, so the limit is not the cause. The summary sits in a `VStack` between two 44pt chevrons and a `Spacer`, in a column about 190pt wide at accessibility3, and unlike the banner message and the streak label it has no vertical `fixedSize`, so the stack is clamped before the text wraps. The full-width row removes the narrow column; the `fixedSize` removes the clamp. The builder confirms by screenshot.
- **Size cap.** The header content (title, summary, Today button, all-day line) and the toolbar content get `.dynamicTypeSize(...DynamicTypeSize.accessibility1)`. This follows the existing rule that chrome around the canvas follows the canvas cap (`design-tokens.md` section 1). The action area, the banner, the cards and every sheet still scale fully. Recorded as open question A3 because it holds back one group of accessibility users at the top of the screen.
- Targets: at accessibility1, estimated header height is 44 (row 1) + about 42 (two summary lines) + 8 = about 94pt on today, about 140pt on another day (row 3). At accessibility3 it used to be about 110pt with the summary truncated, so the gain is small in points and the real fix is that nothing is cut off. Acceptance is therefore: no ellipsis in the header at any size for the longest summary string, and the header at accessibility3 on today no taller than the e3 baseline (about 110pt).

**Out of scope, so QA does not fail E6 for it.** At accessibility3 the action area (starter card, no-free-time line, two stacked buttons) costs more height than the header and `e3-light-ax3.png` shows the starter card text clipped (the heading cut off after "Mon" and the body cut off after "with on"). That is a separate layout problem in `actionArea`; open question A4 proposes a follow-up. E6 does add `fixedSize(horizontal: false, vertical: true)` to the starter card's two texts since it is one modifier each, but does not restructure the area.

### 1.5 Header states

| State | Header | Toolbar |
|---|---|---|
| Today, default | Title "Today", summary per `summaryLine`, chevrons | Streak if any, inbox, More |
| Today, no streak | Same | No leading item (no empty capsule; device-only check, as the code comment says) |
| Another day | Title is the weekday ("Thursday"), Today button shown | No streak |
| Past day | Summary has no free-time part ("Nothing blocked" or "N blocks") | Same |
| All-day event(s) | All-day line below the header row: `calendar` symbol in `.footnote`, titles joined by " · " in `supporting`, `lineLimit(1)`, `pageMargin` sides | Same |
| Accessibility size | Section 1.4 | Capped |
| Loading, error | None. `contents` is synchronous, and calendar permission and error states are E8. | Same |

The all-day symbol currently uses `.caption2` (retired by tokens section 1: symbols take the size of the text beside them). Use `.footnote`.

## 2. One 16pt page margin

Verified in code: `dayHeader` uses `Spacing.pageMargin` horizontally; `actionArea` uses `Spacing.pageMargin` horizontally, so the banner, starter card, armed bar and the default bar inherit it; `InboxTray.bottomArea` and the composer use it too. So the margin is already one value. What is left:

| Place | Spec |
|---|---|
| Chevron glyph | Section 1.4. The visible glyph, not the frame, meets the margin. |
| Banner inner padding | Leading `Spacing.sm` (12), trailing `Spacing.xxs` (4), minimum height 44. **Not** the page margin and must not become 16: the leading 12 is the inset of the symbol inside a card, and the trailing 4 is there because the Undo or dismiss button brings its own 44pt target and padding. The banner card itself sits at 16 from the screen edge. |
| Armed bar inner padding | Horizontal `Spacing.md` (16), vertical `Spacing.sm` (12). Unchanged. |
| Starter card inner padding | `Spacing.md` all sides. Unchanged. |
| Empty-day card | Side margin `Spacing.xl` (32), inner padding `Spacing.lg` (24), max width 320. It is a floating card over the canvas, not chrome, so it keeps its own larger margin (tokens section 2: card side margin 32). |
| Action area vertical | `Spacing.xs` top and bottom, stack spacing `Spacing.xs`. Unchanged. |
| Timeline gutter | Keeps its own edge, as the tokens say. |

QA check: in a screenshot, the streak pill's left edge, the title text, the all-day line, the bar buttons' left edge and the banner's left edge are within 2pt of x = 16 (the title is the exception at default sizes, where it follows the chevron, by design).

## 3. Buttons and floating cards

### 3.1 SecondaryButtonStyle (new, `Views/DesignSystem/`)

Tokens 4.4 specify a secondary button (`controlFill` fill, `inkPrimary` label) and none exists. Today uses `.buttonStyle(.bordered)` at six sites in `TodayView` (the Today pill, "See what’s in ...", "Set up a template", "Add my Workday", Keep, Edit), plus `PlanSheet` (two) and `CategoryArchiveSheet` (one). `.bordered` draws a system tint, which with an ink accent is a faint grey that disappears on the `.bar` action area in light (`e3-light-default.png`).

Spec, mirroring `PrimaryButtonStyle` so the pair is consistent:

- Fill `ColorRole.controlFill` in a `Capsule()`, label `ColorRole.inkPrimary`.
- Padding: `Spacing.lg` horizontal and `Spacing.md` vertical at `.large`; `Spacing.md` and `Spacing.xs` otherwise (same as primary).
- Pressed: whole view at 0.8 opacity. Disabled: 0.4. These are the values `PrimaryButtonStyle` ships, not the 85 and 30 percent in `design-tokens.md` 4.4. The code and the doc disagree; keep the two buttons equal and correct the doc (open question A5).
- Contrast: `inkPrimary` on `controlFill` is a pair the tests already cover for `controlFill` rows; the builder adds it to `DesignTokenContrastTests` if absent. Hand figures (not run): light about 14.9 (same fill as `meetingFill`), dark about 10.3 (`#F5F3F0` on `#3A3A3C`).
- Exposed as `.buttonStyle(.secondary)`. Swap the six TodayView sites. The three `PlanSheet` and `CategoryArchiveSheet` sites are one-line swaps from E7's files and are included so the two screens do not disagree; if the builder prefers to keep E7's files untouched, say so in the PR (open question A6).
- Every swapped button also gets `.typeRole(.control)` where it lacks one ("See what’s in ...", "Set up a template", Keep, Edit).

### 3.2 Floating cards: hairline edge

The banner, starter card, empty-day card and armed bar are `.regularMaterial` (D5, kept). In light mode a material card on `canvas` has almost no edge (`qa-e3-empty.png`). Add a 1pt `ColorRole.hairline` stroke at the card's own radius to all four (`Radius.card` for banner, starter and armed bar; `Radius.sheet` for the empty-day card). It is decoration, so it carries no contrast target. Open question A7 asks the owner to look at it on the phone.

## 4. The banner

### 4.1 Anatomy

`PlanBannerView`, shared by Today and the inbox tray. Container: `.regularMaterial` in `RoundedRectangle(Radius.card)` (12) with the hairline edge, width fills the page margin, minimum row height 44.

| Part | Token |
|---|---|
| Symbol, success | `checkmark.circle.fill`, `.footnote`, `ColorRole.inkPrimary` (replaces `Color.green`; `design-tokens.md` D4: success has no colour, and green is also a category hue) |
| Symbol, warning | `exclamationmark.triangle.fill`, `.footnote`, `ColorRole.warning` (replaces `Color.orange`). Light `#A85200`, dark `#FFB340` |
| Message | `label` role, `ColorRole.inkPrimary` (warning words stay ink; tokens 4.3) |
| Tap-through chevron | `chevron.right`, `.footnote.weight(.semibold)`, `ColorRole.inkTertiary` (replaces `.secondary`). Non-text, so the 3:1 floor applies: `inkTertiary` on `canvas` is 3.6 light and 3.8 dark by the doc's hand figures (the material changes the backdrop, and the contrast test cannot measure a material; check on device) |
| Undo | `chipTitle` role, `inkPrimary`, 44 x 44 minimum. **Add the leading symbol `arrow.uturn.backward`** (`.footnote`, hidden from VoiceOver, label stays "Undo"). Tokens 4.4 say a text-only button needs a symbol or shape because ink no longer says "tappable". |
| Dismiss (VoiceOver only) | `xmark`, 44 x 44, `inkPrimary`, label "Dismiss". Unchanged. |
| Gaps | Symbol to message `Spacing.xs` (8); between message, Undo and dismiss `Spacing.xxs` (4). Unchanged. |

Dynamic Type: the banner is not capped. At accessibility sizes the parts stack in a `VStack(alignment: .leading, spacing: 4)` with Undo on its own line (shipped; keep). Message wraps (`fixedSize` vertical, shipped).

### 4.2 Banner kinds and states

Timers and rules are shipped and **not changed by E6** (`PlanBanner.lifetime`, `isBannerTimerPaused`).

| Kind | Symbol | Undo | Tap on body | Lives | Example copy (shipped) |
|---|---|---|---|---|---|
| Success with Undo | check, ink | yes | dismisses (see 4.3) | 6 s | `Added 5 blocks for Monday` |
| Success, plain | check, ink | no | dismisses | 2.6 s | `Added “Gym” at 2:30 PM` |
| Success after Undo | check, ink | no | dismisses | 4 s | `UndoOutcome.message` text |
| Warning with Undo and inbox action | triangle, `warning` | yes | opens the inbox (chevron shown) | 7 s | `Added 4 blocks. “Lunch” is in your inbox.` |
| Warning with Undo, no action | triangle, `warning` | yes | dismisses | 7 s | Same family with a write failure appended |
| Warning, plain (mis-tap, error) | triangle, `warning` | no | dismisses | 7 s | `That gap is under 15 minutes. Tap a longer one.` |
| Undo failed | triangle, `warning` | yes (same record) | dismisses | 7 s | `Couldn’t undo. Nothing was changed. Try again.` |
| VoiceOver on | any | any | any | until dismissed (no timer) | adds the 44pt xmark |

Other rules kept as shipped: advisory banners yield to a pending Undo (`PlanBanner.presenting`, in `TodayFirstRules.swift`, with the dropped text spoken to VoiceOver); each banner id is announced once, from `TodayView`; Today hides its own banner while the inbox is open so VoiceOver finds one Undo button (`if sheet != .inbox { bannerView }`).

### 4.3 In-tray tap on the message (Q7 safety)

In the tray the banner is `banner.withoutAction`, so the message `Button` runs `onDismiss`. A stray tap on the message therefore drops the banner and its `UndoRecord`. Q7 opens the tray automatically with the banner in it, so this becomes a likelier mistake. Spec: **for a banner that has an Undo and no action, a tap on the message body does nothing, on Today and in the tray**. A banner that carries an action (for example a partial-failure stamp whose body opens the inbox) still runs it; the order is action first, then nothing if there is an Undo, then dismiss. In the tray the action is stripped, so there the tap does nothing. (Amended 2026-12-15 after the E6 build: the original wording conflicted with section 4.2 row 4.) It leaves through the timer, the VoiceOver xmark, a replacing banner or after Undo. Banners without Undo keep tap-to-dismiss. This is one condition in `PlanBannerView.message`. E8 later makes the dismiss an explicit control for warnings with Undo (its acceptance); this change is the minimum that Q7 needs, and E8 may widen or replace it. Open question A8.

### 4.4 Seam for E8 (do not build in E6)

E8 makes warnings and failures sticky with an explicit dismiss control. E6 leaves these hooks and nothing more:

- The trailing slot after Undo is the single place for a dismiss control. Today it holds the xmark only when `voiceOverRunning`. E8 changes that condition to `voiceOverRunning || banner.isSticky`. E6 does not add `isSticky`.
- `PlanBanner.lifetime` stays the single source of timing. E8 returns "no timer" for sticky banners there.
- `isWarning` stays the only severity flag.
- Code drift for E8: `docs/sprint-2-plan.md` cites `stampBanner` at `TodayView.swift:887-892` and the failed-Undo retry at `:881-882`. After E7 they are at about 889 to 895 and 882 to 885. Find them by name, `stampBanner(_:)` and `undoBanner()`.

## 5. Empty states and Today states

All copy below is as shipped in the code. **No copy changes.** Layout changes are listed per row.

### 5.1 Empty-day card (`emptyDayCard`)

Shown when `contents.isEmpty && armedTask == nil && !isPastDay`.

| Part | Token |
|---|---|
| Container | `.regularMaterial` in `RoundedRectangle(Radius.sheet)` (16), hairline edge, padding `Spacing.lg` (24), max width 320, side margin `Spacing.xl` (32), stack spacing `Spacing.xs` |
| Illustration | `EmojiIllustration` calendar. **Hidden at accessibility sizes**, so the card fits above the bar. Emoji is a simulator blind spot (CLAUDE.md): do not judge it from a screenshot. |
| Title | `screenTitle`, `inkPrimary`, centred |
| Body | `supporting`, centred |
| Button | `.secondary` style, `control` role, `Spacing.xxs` above |

Two variants, strings as shipped:

| Variant | Title | Body | Button |
|---|---|---|---|
| Template exists for the weekday | `Nothing planned yet` | `Add your Workday for a ready-made day, then tap any free time to add more.` (name is the template's) | `See what’s in Workday` (opens Templates) |
| No template | `No template for Fridays yet` | `A template is your usual day. Set one up and every Friday takes one tap.` then `Or tap any free time to add a block.` | `Set up a template` |

States: default only (it is static). Not shown on a past day (the bar says "This day has passed." instead), when armed, or with any meeting or block. Taps on the timeline outside the card still open the new-block sheet. If the card is taller than the visible timeline at accessibility3, the builder drops the body's second line first, not the title.

### 5.2 The rest of the day states

| State | Condition | Summary line (header) | Timeline overlay | Bar |
|---|---|---|---|---|
| Empty day | No meetings, no blocks | `Nothing blocked · 8h free` | Empty-day card (5.1) | `Add a block` (primary) and `Add my Workday` or `Set up a template` (secondary) |
| Meetings only, template | Meetings, no own blocks, template for the day, not past | `Your meetings are in. Add your Workday to fill the rest.` | No card. The ruler and free gaps are the content. | As above |
| Meetings only, no template | Meetings, no blocks, no template, or past day | `Nothing blocked · 8h free` (past day: `Nothing blocked`) | No card | As above, second button reads `Set up a template` |
| Planned | At least one own block | `5 blocks · 3h free` (past day: `5 blocks`) | Timeline | As above |
| Full day | No 15 minute gap | `5 blocks · 0 min free` | Timeline | `noFreeTimeLine` above the buttons: `No free time left today.` plus text button `Try tomorrow` (today only); other days `No free time on Thursday.` without a button. `Add a block` disabled. |
| Past day | `isPastDay` | No free-time part | No card | `This day has passed.` and primary `Back to today` |
| Armed | `armedTask != nil` | unchanged | Candidate slots (E3) | Armed bar, 5.3 |
| Armed, no gap | Armed and `candidateGaps` empty | unchanged | No slots | Armed bar, no-fit variant, 5.3 |

"Try tomorrow" is a text button, so under tokens 4.4 it needs a shape or symbol: give it a trailing `chevron.right` (`.footnote`, hidden from VoiceOver), `control` role, `inkPrimary`, 44pt minimum height.

### 5.3 The armed bar

Container `.regularMaterial` in `Radius.card` with the hairline edge, padding 16 horizontal and 12 vertical.

| Variant | Icon | Title (`control`) | Detail (`supporting`) | Buttons |
|---|---|---|---|---|
| Fits | `hand.tap.fill`, `ColorRole.accent` (was `Color.accentColor`; same bytes, now a role) | `Tap a slot for “Deep work”` | `3 slots fit 60 min` (singular `1 slot fits 60 min`) | `Cancel` |
| No fit | `exclamationmark.triangle.fill`, `ColorRole.warning` (was `.orange`) | `Nowhere to put “Deep work”` | `The longest free stretch is 30 min.` | `Tomorrow`, `Cancel` |

Layout changes, same strings:

- Buttons use `.secondary` style, `control` role, `controlSize(.small)`, 44pt minimum height. They were bare text buttons, which tokens 4.4 do not allow.
- Fits variant at default size: one row (icon, text column, Cancel). The title allows `lineLimit(2)`, so it wraps before it truncates and the owner can see which task is armed (amended 2026-12-15: a user-written title is unbounded, and `lineLimit(1)` hid it at default size).
- No-fit variant, and every variant at accessibility sizes: two rows. Row 1 is icon and text column (title `lineLimit(nil)`, detail wraps). Row 2 is the buttons, trailing aligned, `Spacing.xs` apart. Reason: two 44pt capsules plus a 24pt icon leave about 115pt for `Nowhere to put “Deep work”` in a 361pt bar, so it would truncate.
- The two-row variant is the one Today-first never designed. Its states: default, and `Tomorrow` moves to the next day and **keeps** the armed task (existing behaviour of `shiftDay(1)`; do not change it).

### 5.4 Starter card

`We added a sample Workday for Mon–Fri.` (`chipTitle`, header trait), `Add it to a day with one tap. Change it any time.` (`supporting`), buttons `Keep` and `Edit` (`.secondary`, `control`, large). Container as the banner, with the hairline edge. Both texts get vertical `fixedSize`. Shown only per `showsStarterCard`. The en dash in "Mon–Fri" is shipped copy and stays.

## 6. Q7: open the inbox after "Add my Workday"

Owner decision Q7 (per `docs/sprint-2-plan.md` E6): auto-open. The detent is `.medium`, the one `openInboxFromBanner()` already uses. The "armed detent" in the epic does not apply because nothing is armed. This ends the Today-first one-week trial of "never opens the inbox by itself", as `docs/sprint-2-plan.md` E6 notes.

### 6.1 The rule

Open the inbox at `.medium` when **all** of these hold at the moment the stamp result is known:

1. The outcome is `.written(result)`. Not `.stale` (which reopens the plan sheet), not a thrown error (the `catch` shows a warning banner), not `result.dayHasPassed`.
2. `result.created.count > 0`. A stamp that wrote nothing does not open it. This includes "all rows failed to save": `created` is empty, the banner says `No blocks added.` and still carries the inbox chevron.
3. The selected day is not a past day (`!isPastDay`).
4. At least one open task exists. Evaluate as `!openTasks.isEmpty || result.toInbox > 0 || (result.cleared?.returned.isEmpty == false)`. Reason: the stamp inserts inbox tasks for rows that did not fit or failed, and a Start-over also returns cleared blocks to the inbox, while `openTasks` comes from a `@Query` that may not have refreshed yet right after `reload()`. The OR gives the right answer either way and never double counts. Note `isDone` has no writer today (CLAUDE.md gap 2), so every task is open; do not add a done filter.
5. `armedTask == nil`, and no sheet other than the one that just wrote is up.

Partial failure is still a completion: `created > 0` with `isWarning == true` opens the tray, because that is where the misses went and the banner's own action points there (open question A9).

Not triggers: "Add a block", Fill day ("Place all N"), a single place, return to inbox, Clear the day, Undo, Templates, and `Set up a template`. Only a completed "Add my Workday".

Put the decision in a pure function next to the other Today rules (`Views/TodayFirstRules.swift` holds `FreeTimeTap`, `NewBlockPlacement`, `StampFailureText`; or `Planning/` if the architect prefers, since it needs no SwiftUI), with a table test of the rows in 6.3.

### 6.2 Two completion paths

The skip-preview setting makes "Add my Workday" complete in two places. The spec must cover both, or half the users never see Q7.

| Path | Where | What the builder does |
|---|---|---|
| A. Preview skipped | `addTemplate()`, the `.written` case, after `banner = stampBanner(result)` | If the rule passes, set `inboxDetent = .medium` and `sheet = .inbox`. `sheet` is nil here. |
| B. Through the plan sheet | `PlanSheet.onWritten` sets `pendingBanner = stampBanner(result)` and `sheet = nil` | The inbox shares the `sheet` item, so it can only open after the plan sheet has dismissed. Decide in `onWritten` (the result is in hand), remember the answer in one piece of state beside `pendingBanner`, and in `showPendingBanner()`, after `present(pending)`, set `inboxDetent = .medium` and `sheet = .inbox` if it is set. Clear that state at the top of `showPendingBanner()` every time, so a swiped-down plan sheet never opens the tray later. |
| C. Demo | `demoStamp()` (simulator only) | Apply the same rule so the state can be screenshotted. Stays inside `#if DEBUG && targetEnvironment(simulator)`. |

Presenting a sheet from inside the previous sheet's `onDismiss` is allowed but has been flaky across iOS versions. QA verifies path B on the simulator and on the phone. If the tray fails to appear, the fix is to hop one run loop (`Task { @MainActor in ... }`), never a fixed delay.

### 6.3 Q7 states for QA

| Case | Open tasks at that moment | Result | Tray opens? |
|---|---|---|---|
| Normal stamp, tasks waiting | 3 | 5 blocks written | Yes, `.medium` |
| Normal stamp, empty inbox, nothing missed | 0 | 5 blocks | No |
| Stamp misses rows, empty inbox before | 0 | 4 written, 1 to inbox (`toInbox` 1) | Yes |
| Start over returns blocks to inbox | 0 before | written, `cleared.returned` 2 | Yes |
| Nothing wrote (every row failed) | 2 | `created` 0, `toInbox` 3 | No (banner `No blocks added...` keeps its inbox chevron) |
| Nothing wrote (nothing fits) | 2 | `created` 0 | No |
| Stale preview | 2 | `.stale`, plan sheet reopens | No |
| Calendar write throws | 2 | warning banner | No |
| Past day | 2 | refused (`dayHasPassed` / `StampRefusal`) | No |
| Armed task | any | the Workday button is not on screen while armed | n/a |
| Path A and path B, same data | 3 | written | Yes on both |
| Plan sheet swiped down without confirming | 3 | nothing written | No (state cleared) |

### 6.4 What the user sees when it opens

1. The stamp banner appears on Today (`Added 5 blocks for Monday`, with Undo, 6 s) and is announced once.
2. The tray rises to `.medium`. Today hides its own banner copy (`sheet != .inbox`), and the tray's bottom area shows the same banner (`withoutAction`, no chevron) **above** "Place all N for today". Undo is the banner's trailing button with the 44pt target. One Undo is on screen and one in the accessibility tree.
3. No keyboard rises: the composer takes focus only after submit (`InboxTray`, `titleFocused = true` in `addTask` only). Verify on device.
4. The timer is not paused by the inbox (existing behaviour: "the inbox does not pause it"). The Undo is reachable for the banner's own 6 seconds, in the tray or not. E6 does not change that (open question A10 asks whether it should).
5. If the user taps a task row, the tray shrinks to the armed detent and **hides the banner** (`isCompact`). A banner that expires there goes unseen. This is the existing, documented risk in `openInboxFromBanner()` and it stays accepted.
6. VoiceOver: the banner announcement and the sheet's screen-change notification can compete, so the spoken banner may be cut short. The same text is in the tray as a contained element, so nothing is lost, but QA checks this on the phone, since the simulator cannot speak. Focus lands in the tray; the "Done" button closes it.
7. Reduce Motion: no new animation; the sheet's own presentation.

No new strings. The title, composer placeholder and "Place all" copy are as shipped.

## 7. State matrix for QA (builder walks the same list)

Run each row in light, dark, default size and accessibility3. On the simulator seed with `scripts/demo.sh`; never use the real Calendar. Emoji cannot be judged on the simulator.

| # | State | Check |
|---|---|---|
| 1 | Planned day | Header, toolbar, bar on tokens; margins 16; chevron glyph edge within 2pt of 16 |
| 2 | Empty day, template | Card 5.1 copy exact; hairline edge visible in light; secondary button |
| 3 | Empty day, no template | Card copy exact, both body lines |
| 4 | Meetings only, template | No card; summary `Your meetings are in. Add your Workday to fill the rest.`; no ellipsis at accessibility3 |
| 5 | Meetings only, no template | No card; summary reads free time |
| 6 | Armed, fits | Bar copy exact; icon `accent`; `Cancel` as a 44pt secondary button |
| 7 | Armed, no gap | Warning symbol in `warning`; two-row layout; `Tomorrow` keeps the armed task |
| 8 | Full day, today | `No free time left today.` and `Try tomorrow` with chevron; `Add a block` disabled |
| 9 | Full day, other day | `No free time on Thursday.`, no button |
| 10 | Past day | `This day has passed.` and `Back to today`; no card, no starter card |
| 11 | Other day | Title is the weekday; Today button present; at accessibility sizes it is on row 3 |
| 12 | All-day event | One line, `footnote` symbol, `pageMargin` sides |
| 13 | Streak absent, active, at risk | Flame fill and words differ; no empty capsule when absent; no streak off Today |
| 14 | Inbox count 0, 1, 4, 100 | Labels `Inbox, empty` / `Inbox, 1 task` / `Inbox, 4 tasks` / `Inbox, more than 99 tasks` |
| 15 | Banner, success with Undo | Check in `inkPrimary`, Undo with symbol, 6 s, body tap does nothing |
| 16 | Banner, warning with Undo and inbox action | Triangle in `warning`, chevron `inkTertiary`, body tap opens the inbox, 7 s |
| 17 | Banner, plain warning (mis-tap) | 7 s, body tap dismisses |
| 18 | Banner, after Undo, and Undo failed with retry | 4 s; failed keeps the same record |
| 19 | Banner under VoiceOver | No timer, xmark 44pt, escape action |
| 20 | Banner at accessibility3 | Stacked, Undo on its own line, nothing clipped |
| 21 | Advisory banner while an Undo is pending | Undo banner stays (`PlanBanner.presenting`) |
| 22 | Starter card | Texts wrap at accessibility3; Keep and Edit secondary |
| 23 | Q7 rows in 6.3 | All twelve |
| 24 | Tray open over banner | One Undo visible, none on Today behind it, timer still running |
| 25 | Header at accessibility3 | No ellipsis anywhere in the header; chevrons 44pt; header on today no taller than the old baseline |

Contrast to run in `DesignTokenContrastTests`: `inkPrimary` on `controlFill` (new pair); `warning` and `inkPrimary` against light and dark `canvas` (already in the table). Material-backed banner symbols cannot be measured as a fixed pair (D5): check `warning` and `inkTertiary` on the phone in dark.

### 7.1 Regression guard

Every state in `docs/ui-spec-issue-3.md` section 6 and `docs/ui-spec-today-first.md` section 6 must behave exactly as before. The checklist:

- **Plan sheet** (issue 3, section 6): Keep; Start over; nothing fits, today and another day; empty template; stale note; write error; the zero-length footer.
- **Banner** (issue 3): success with Undo; warning with Undo and the inbox action; after an Undo, success and warning; Undo failed with retry; sticky under VoiceOver.
- **Inbox** (issue 3): Place all enabled and disabled; empty; at the armed detent. Stale case: seed a meeting while the sheet is open.
- **Bottom bar** (Today-first 6.1): default, no template, full day, past day, armed, plan sheet writing with the banner showing; stacked at accessibility sizes.
- **Timeline taps** (6.2): the whole table, including the three warning banners and "nothing, no banner, no haptic" on a meeting.
- **New block sheet** (6.3): default, typing, constrained, writing, error, stale, success, cancel.
- **Whole day** (6.4): empty, meetings only, full, no free gap but blocks, inbox empty, loading (none).
- **Accessibility** (6.5): free slots as elements, focus after add, the toolbar inbox button at 44 x 44.
- **Behaviours E6 must not change**: banner lifetimes 2.6 / 4 / 6 / 7; `isBannerTimerPaused`; one announcement per banner id; Today hides its banner while the inbox is open; `PlanBanner.presenting` protecting a pending Undo; the inbox tray's detents `[armed, .medium, .large]` and `presentationBackgroundInteraction(.enabled(upThrough: .medium))`; `Fixed events always win` (E6 touches no scheduling).

Files the builder touches: `Views/TodayView.swift`, `Views/PlanBannerView.swift`, `Views/DesignSystem/SecondaryButtonStyle.swift` (new), `Views/TodayFirstRules.swift` or `Planning/` for the pure Q7 rule, tests for the rule and the contrast pair. Optionally `PlanSheet.swift` and `CategoryArchiveSheet.swift` for the button-style swap. Size: M. The riskiest part is path B of Q7.

## 8. Open questions, with recommendations

If the owner says nothing, the recommendation stands.

| # | Question | Recommendation |
|---|---|---|
| A1 | The streak flame was orange (`Color.orange`). Keep a warm colour, or go to ink? `warning` is a semantic stretch for a celebration. | Ink: `inkPrimary` filled flame when active, `inkSecondary` outline when at risk. Chrome stays ink (D4), and fill versus outline already carries the state. If the owner wants warmth back, reuse the `warning` bytes (`#A85200` / `#FFB340`) and do not add a token. |
| A2 | Remove the navigation bar and build one custom top row, to win about 50pt? | No, not in E6. It is a rewrite of inbox and More as custom controls. Revisit only if the owner finds the top too tall after this story. |
| A3 | Cap the header and toolbar at `accessibility1` while the rest scales fully? | Yes. It matches the canvas cap and stops the header from growing without bound. The summary is never truncated. The owner may veto it, as it limits the largest sizes for the top of the screen only. |
| A4 | The action area at accessibility3 costs more height than the header. | Out of E6. File a follow-up. Cheapest relief: at accessibility sizes show the starter card only on an empty day. |
| A5 | `design-tokens.md` 4.4 says pressed 85 percent and disabled 30 percent; `PrimaryButtonStyle` ships 0.8 and 0.4 opacity. | Keep the code values for both styles and correct the doc in this story's PR. |
| A6 | Swap `.bordered` to `.secondary` in E7's `PlanSheet` and `CategoryArchiveSheet` too? | Yes, three one-line swaps, so Today and the sheets do not disagree. |
| A7 | The 1pt hairline on floating cards (banner, starter, empty-day, armed bar). | Yes. Look at it once on the phone, in light mode. If it reads as heavy, drop it for the banner only. |
| A8 | A tap on a banner body that has Undo does nothing (4.3), before E8 makes dismissal explicit. | Yes. The cost is one condition, and Q7 makes the tray appear under the thumb. |
| A9 | Q7 opens on a partial-failure stamp (`created > 0`, warning). | Yes. The misses are in the inbox and the banner already points there. |
| A10 | Pause the banner timer while the tray is open at `.medium` and the banner has Undo, so Undo does not vanish while the user reads the tray? | No change in E6 (smaller, and the acceptance says the tray already shows the banner). If the 6 s feels short on the phone, pause it then, restarting at 6 s on close. |

## 9. What I could not verify

- Nothing was run. Heights, widths and the chevron glyph width are read off 3x screenshots or estimated; the builder confirms the chevron edge and the accessibility header height by screenshot.
- The e3 screenshots predate E7's header margin change. I have no post-E7 screenshot of the header.
- The cause of the accessibility3 summary truncation is inferred from the layout code, not reproduced.
- Material-backed contrast (banner symbols, hairline edge) cannot be computed; it needs the phone, in dark mode.
- Q7 path B (presenting from `onDismiss`), VoiceOver announcement against sheet focus, and the absence of a keyboard when the tray opens are all unverified on a device.
- Emoji in the empty-day card is a simulator blind spot (CLAUDE.md).

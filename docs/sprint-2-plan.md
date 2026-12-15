# Sprint 2 plan: finish the redesign, close the product gaps

Date: 2026-12-14
Author: `product-manager` agent. Planning pass only: no app code touched, no issues filed, nothing committed or pushed.
Status: DRAFT for the owner. The owner decisions in section 2 are recorded as decided. Everything marked ASSUMPTION is a default I picked because I could not ask; each can be corrected in one line.
Main input: `docs/redesign-epic-plan.md` (2026-11-04). Every state claim below was re-checked against the source on branch `sprint-1` on 2026-12-14, not copied from a doc. File and line references are to that checkout and will drift.

Architect review, 2026-12-14: edited in place A1 (multi-day rule, gap 4 default made an owner decision), A2 item 1 and rollover, the reflow item, A3's first criterion, the grabber split across E3, E4 and E5, the manual-overlap criteria in E4 and E5, E6, an E8 citation, section 10 items 1 to 3, and open questions 5, 6 and 9 to 11. Sizing is not changed in the tables, but A1 looks like L rather than M, A3 is more than L unless it is split (risk 8), and E8 is heavy for M. Upsizing those would use up the 4.5 h of contingency, so the week-4 carry-over is the likely path, not the fallback.

## Assumptions to correct first

1. ASSUMPTION, hours: the owner's time per story is the owner's own cost (driving the agents, reading reviews, phone checks, sign-offs, merging, pushing), not agent time. I convert at S = 1 h to 1.5 h, M = 2.5 h to 3 h, L = 3.5 h to 5 h. That conversion is a guess. Section 3 says how to recalibrate after the first two stories.
2. ASSUMPTION, window: sprint 2 is 5 weeks, 14 Dec 2026 to 17 Jan 2027. Week 1 is 25 h. Weeks 2 to 5 are 10 h each, of which about 6 h is build and about 4 h is not (interviews, study, life). I spend only the 6.
3. ASSUMPTION, interviews: the 10 friend interviews (due 31 Jan) are conversations, not demos of a TestFlight build, so they run in the 4 non-build hours each week and do not wait for this sprint. If they need the build, see risk 1.
4. Issue numbers: the brief gives stories 1 to 9 of the redesign epic as #11 to #19 and the epic as #20. I cross-checked only #11 (Story 1) and #12 (Story 2) against commit messages; I could not run `gh`, so the other mappings are taken from the brief.
5. ASSUMPTION, design-token decisions D1 to D8 in `docs/design-tokens.md` section 7 were never answered by the owner. The owner's Q1 to Q3 cover the headline ones. I treat the document's recommendations as standing for D1 to D8 and ask for a veto at checkpoint CP1.
6. ASSUMPTION, agents: `backend-engineer` builds the pure layers (`Scheduling/`, `Planning/`, SwiftData), as it did for the streak work. Its agent description says "server-side", so if the owner prefers `frontend-engineer` for those, nothing else changes.

## 1. Sprint goal and definition of done

Goal: by 17 Jan 2027 Blockey looks and reads like a product (ink chrome, a timeline you can read in light and dark), and a stranger's calendar cannot trip the three known correctness holes (multi-day events, subscribed calendars, tasks that cannot be completed). The build is then fit to put in front of friends, which is the next sprint's job.

Why this goal: the wedge test on 31 Mar 2027 is 30 weekly users and unprompted use or referral. A friend who opens a generic-looking app whose day reads "fully booked" because of a subscribed holiday calendar will not come back, and nobody can ask them why.

Done means all of these are true:

1. Redesign stories E1 to E9 (section 5) are merged to `main`, and issue #20 can be closed.
2. Gap 3 (multi-day timed events), gap 4 (subscribed calendars default to busy) and gap 2 (task completion) are fixed, with the ADR for gap 2 accepted before its build started. Default if time runs out (section 7): the tail, A3 then A1, carries into week 6 and TestFlight moves later by the same amount. The redesign stories are not dropped to protect the gaps unless the owner chooses that option in one line.
3. `scripts/test.sh` is green. Any failing test is reported with its output, not skipped or loosened.
4. The owner has checked, on the phone, in light and dark: the timeline, the emoji on chips (Q5), the ink-tinted system controls (D8), a VoiceOver pass of Today, and one complete morning pass (Add my Workday, place a task, complete a task).
5. `CLAUDE.md` "Known, verified gaps" is pruned to match (gaps 2, 3 and 4 struck or moved), and `docs/redesign-epic-plan.md` is marked superseded where section 4 of this plan says it is stale.
6. No new third-party dependency, no SDK, no analytics code.

## 2. Decisions already made (recorded, not reopened)

| Decision | Recorded as |
|---|---|
| Order | Sprint 2 is redesign epic #20 first (#11 to #19), then the product gaps, all before friends get a TestFlight build. |
| Q1 | Dark mode is first-class, follows the system setting, no in-app toggle. |
| Q2 | Monochrome ink accent. |
| Q3 | SF Rounded on the day title and times only. |
| Q4 | Warnings stay until tapped. Success banners keep their timers. (Edge cases in E8.) |
| Q5 | Keep emoji on chips with the symbol fallback. The owner signs off from a phone screenshot, never a simulator one. |
| Q6 and Q8 | After the redesign: gaps 3 and 4 as one architect-led `Scheduling/` story with tests (A1). Gap 2 needs an ADR first (A2), then the build (A3). |
| Q7 | After "Add my Workday", open the inbox when tasks are waiting. |
| Q9 and Q10 | Stale. #1 phase 3 is done; the new app icon shipped in `850124f`. |
| Analytics | App Store Connect and TestFlight built-in numbers only. No SDK, no code. The zero-dependency rule stands. |
| Done marker (2026-12-14) | A placed block's "done" lives as a marker in its `blockey://` token, next to `t=`. No new store, no reconciliation pass. (Open question 10.) |
| Busy default (2026-12-14) | Every calendar counts as busy on first run, including subscribed calendars with timed events such as a class timetable. A1 makes the existing per-calendar toggle clearer and adds a "show but don't block time" state. (Open question 6.) |
| Manual overlaps (2026-12-14) | Drag, resize, detail-sheet length and VoiceOver moves may overlap a fixed event, and the block then shows an overlap marker. One rule for all four inputs; automatic placement still never overlaps. (Open question 9.) |
| Welcome slides (2026-12-14) | New story E10: 3 to 4 welcome slides for new users, ending at calendar permission. Built after E8 (#18), which it builds on. To make room, A3b (rollover, #26) moves out of sprint 2 to the next sprint. |
| Cut line (2026-12-14) | Accept the architect's resizing: A1 is L, A3 splits into A3a (mark done and Undo) and A3b (rollover). A3b is cut first. Reflow is out of sprint 2. Carry-over into week 6 is the expected path, TestFlight about 14 Feb. (Open questions 7 and 11.) |

## 3. Capacity and sizing

Owner build capacity, sprint 2:

| Week | Dates | Owner build hours |
|---|---|---|
| 1 | 14 to 20 Dec | 25 |
| 2 | 21 to 27 Dec | 6 |
| 3 | 28 Dec to 3 Jan | 6 |
| 4 | 4 to 10 Jan | 6 |
| 5 | 11 to 17 Jan | 6 |
| Total | | 49 |

Demand, in owner hours (includes the phone check and the merge for each story):

| Story | Size | Owner h |
|---|---|---|
| E1 Tokens, finish | S | 1.0 |
| E2 Category records, finish | S | 1.0 |
| E3 Timeline hierarchy | L | 5.0 |
| E6 Today chrome, banner, Q7 | M | 3.0 |
| E8 Permission, setup, errors | M | 2.5 |
| E7 Sheets and Settings | L | 4.0 |
| E5 Timeline touch and flow | M | 2.5 |
| E4 Timeline accessibility | L | 4.0 |
| E9 Task and template upkeep | L | 3.5 |
| A1 Gaps 3 and 4 | M | 3.0 |
| A2 Completion ADR | S | 1.5 |
| A3 Completion build | L | 4.0 |
| Subtotal | | 35.0 |
| Contingency, 15 percent | | 5.3 |
| Weekly re-sign (free Apple ID, about 0.25 h x 5) | | 1.3 |
| Total | | 41.6 |

Demand is 41.6 h against nominal capacity 49 h. The nominal figure overstates it, for the first caution below, so the honest comparison is the week-by-week load in section 7: planned work (36.3 h including re-sign) fits, with about 4.5 h of contingency in weeks 2 to 5 against the 5.3 h I wanted. That is thin: the estimates are mine, and a 6 h week cannot absorb a failed phone check plus a rebase.

Two cautions about the 25 h in week 1. First, the agents work between owner steps, so the chain E1, E2, E3, E6 cannot absorb 25 owner hours in 5 days; I plan about 16.75 h and treat 20 h as the ceiling. Unused week 1 hours do not carry over usefully because week 2 is only 6 h. Second, if the owner counts the 25 h as including non-build time, capacity drops and the carry-over rule in section 7 applies earlier.

Recalibration rule: after E1 and E2 merge, compare actual owner hours with the 2.0 h estimated. If actual is more than 1.5 times that, multiply the remaining 33 h by the ratio and re-draw the cut line.

## 4. Verified state of the repo (what the plan stands on)

Checked against source on 2026-12-14.

- Story 1 (#11) is mostly landed: `Blockey/Views/DesignSystem/` holds `Spacing`, `Radius`, `Stroke`, `Surface` and `Typography`, and `BlockeyTests/DesignTokenContrastTests.swift` and `DesignTokenPinTests.swift` exist. Not landed: the accent. `AccentColor.colorset` is still the custom blue (light 0.29/0.40/0.87, dark 0.45/0.56/0.96), so Q2 is not applied, and `CategoryPalette.swift:21,23` still sets `onFill` to `.black` and `.white` (design token D1).
- Story 2 (#12) is mostly landed: `CategoryStyle` and `Views/CategoryStyle+Color.swift` exist, the twelve-record palette is in `Catalog/CategoryPalette.swift`, and #1 tasks 3.7 and 3.8 landed (category picker, editor, Settings categories). Not landed: the chip anatomy spec and the `lock` mark. The old grey-blue admin tint in `BlockCategory` had no readers and was deleted in E2 (2026-12-14); admin renders Teal from the catalog.
- Story 3 (#13) is entirely open, and this is the biggest visible gap. `TimelineCanvas.swift:448-449` still paints block fill and border as the spine colour at 17 to 30 percent and 45 to 70 percent alpha. The opaque `fill` and `border` the palette was measured on are not what the timeline draws (ADR 005 amendment says the same). `Color.primary.opacity` is still used for gridlines (`:119`), the out-of-window shade (`:151`) and meetings (`:517`, `:521`). The now-line is `Color.red` (`:316-319`) with no time pill. The armed overlay uses `Color.accentColor` (`:212-215`).
- Story 4 (#14) is open: `hourHeight 64`, `gutterWidth 52` are fixed constants (`TimelineCanvas.swift:41-42`); no `ScaledMetric` in the canvas; block-level `accessibilityAction` only exists for free slots (`:199`, `:233`).
- Story 5 (#15) is partly overtaken. Tap-free-time-to-create shipped in `453fcb8` ("Today first"), so the epic's long-press-to-create is superseded. Still open: day swipe, the scroll rule (`TimelineCanvas.swift:92` scrolls on every change of `visible`), duration change in the block detail sheet (`BlockDetailSheet.swift:48` is still a stepper in steps of 5), and haptics beyond drag pickup and the free-time tap (`TimelineCanvas.swift:93`, `TodayView.swift:295`). The composer gained a Custom length chip (`1ad1a30`, `CustomLengthPicker.swift`) but the detail sheet did not.
- Story 6 (#16) premise changed. The toolbar now holds three items (streak leading at `TodayView.swift:736`, inbox and More trailing at `:749`, `:768`), not "two icons". Q7 is not built: no code opens the inbox after the Workday stamp; only a banner action `.openInbox` exists, and only when rows did not fit (`TodayView.swift:892`).
- Story 7 (#17) is open: 26 `.caption` uses in 11 files under `Blockey/Views/`; `Settings` still says "Alert at block start" (`SettingsView.swift:85`) and "Restore from a backup" (`:141`); both detail screens are still titled "Block" (`BlockDetailSheet.swift:70`, `TemplatesView.swift:209`); `TemplatesView.swift:90` still formats `%.1fh`. The inbox empty body already shipped as the Today-first copy ("Things that did not fit your day wait here...", `InboxTray.swift:162`), which differs from the epic's Story 7 copy. Shipped copy wins.
- Story 8 (#18) is entirely open: write-only access maps to denied (`CalendarService.swift:82`); warnings are a fixed 7 s timer (`PlanBannerView.swift:54`); starter templates seed in `.task` (`TodayView.swift:303`); `RootView.swift:49` still gives the old Settings path; `DaySchedule.window` (`:118`) has no clamp, and Backup restore also applies planning-window settings (`Backup.swift:217`).
- Story 9 (#19) is open: `completedAt` has no writer (`TaskItem.swift:17,53,99`, only initialisers and restore set it), and there is no "save day as template".
- Gap 3 confirmed: `CalendarService.contents` splits events on `isAllDay` only (`CalendarService.swift:199`). Gap 4 confirmed: `@AppStorage(SettingsKey.hiddenCalendarIDs) = ""` (`TodayView.swift:20`), and `contents` only skips calendars in that set (`CalendarService.swift:184-186`). Gap 2 confirmed (above). Gap 1 (no reconciliation pass) and gap 5 (no debounce on `.EKEventStoreChanged`, `CalendarService.swift:67`) are still open and out of scope here.
- Cross-cutting: the views that already use tokens are mainly `TodayView`, `NewBlockSheet` and `BlockComposerFields`, plus a use each in `CustomLengthPicker` and `SettingsView`; the rest do not. A comment in `Views/DesignSystem/Surface.swift:37` still says "Nothing in the app reads these yet", which is now false.

## 5. Stories

Merge order: E1, E2, E3, E7, E6, E8, E5, E4, E9, then A1, then A3. The sections below keep the epic's story numbers, so they are not in that order.

Agent key: `designer` specs, `frontend-engineer` builds views, `backend-engineer` builds pure layers (assumption 6), `qa-engineer` reviews, `architect` for structural. Every story follows SDLC order (design, build, test, review), ends with the standing do-and-review loop by an agent other than the author, and never touches `project.pbxproj`. Dates in tests use `Calendar.current`. Sizes: S under 2 h of agent work, M half a day, L one to two days.

### E1. Tokens, finish (issue #11) · S · owner 1.0 h · depends on: none

Why: Q2 is decided but not applied; the accent is still nearly identical to the Blue category colour, which is the point of the epic.

Acceptance
- Given `AccentColor.colorset`, when opened, then both appearances are the ink pair (`#1A1917` light, `#F5F3F0` dark) from `docs/design-tokens.md` 4.2.
- Given any category fill, when text is drawn on it, then the colour is `inkPrimary`, not `.black` or `.white` (D1); `CategoryPalette.swift:21,23`, the derive ink in `CustomCategoryColor.swift`, and their test pins are updated together.
- Given `DesignTokenContrastTests` and the palette floor tests, when the suite runs, then they pass. If a floor fails after D1, report it and keep the old constant for that file; do not weaken the test.
- Given a screen with a system Toggle, DatePicker or Menu, when viewed on the phone in light and dark, then the on-state is distinguishable from off (D8). If not, that one control gets an explicit tint and a check mark, never green.
- The stale comment at `Surface.swift:37` is corrected.

Build: `frontend-engineer`. Review: `qa-engineer`. Owner: CP1 (phone).

### E2. Category records and chip anatomy, finish (issue #12) · S · owner 1.0 h · depends on: E1

Why: the records exist; what is missing is the spec the timeline story builds from, and confirmation that admin no longer looks like a meeting.

Acceptance
- Given the six built-ins, when `designer` reports, then the report gives block-versus-meeting and category-versus-category deltaE for normal vision, deuteranopia and protanopia and names the weak pairs. Admin has a hue and is not the old grey-blue (`BlockCategory.swift:72`); if any view or test still reads that value, it is removed or the report says why it stays.
- Given chip anatomy, when the spec is read, then it states glyph size, spine, edge style and the meeting `lock` mark for each of `full`, `single` and `titleOnly` densities, and reserves a "done" treatment, so A3 adds a state to an existing anatomy rather than reworking the chip after E3 and E4.
- Given the suite, when run, then it passes.

Build: `designer` (spec), `frontend-engineer` only if admin needs a change. Review: `qa-engineer`. Architect task from the epic is dropped: ADR 005 phase 5.1 already confirmed the seam.

### E3. Timeline visual hierarchy (issue #13) · L · owner 5.0 h · depends on: E1, E2

Why: "the timeline is hard to read" is the owner's first complaint and the first thing a friend sees.

Acceptance
- Given a block, when drawn in light or dark, then it uses the opaque `fill`, `border` and a 4 pt spine from `CategoryStyle`, not spine-at-alpha (`TimelineCanvas.swift:448-449`), and no hour rule shows through it.
- Given a meeting, when drawn, then it uses `meetingFill` and a dashed `meetingEdge`, has no hue, and is visibly quieter than any block in both modes (replaces `Color.primary.opacity` at `:517`, `:521`).
- Given the timeline, when drawn, then gridlines, the out-of-window shade and the in-window surface use the `timelineIn`, `timelineOut` and `hairline` tokens; none uses `Color.primary.opacity` (replaces `:119`, `:151`). Hour labels are `inkSecondary`.
- Given the now-line, when visible, then it uses the `destructive` token and has a time pill in the gutter; the armed slot uses `accentWash` and an ink dashed edge, with "Tap to place" at 4.5:1 or better.
- Given abutting chips, when drawn, then borders do not double. The resize grabber is restyled and sits bottom-right. When it shows is not decided here: there is no canvas selection today (a tap on a block opens the detail sheet, `TodayView.swift:274,499`, which covers the timeline), so "only on a selected block" would need a new selection model. Visibility and hit area belong to E5's gesture map and E4's 44 x 44 rule, so the grabber is reworked once, not three times.
- Given a 15 minute block, when drawn at default and `accessibility1` size, then the title still fits (the `titleOnly` density) with no clipping.
- Failure cases: a block with an unknown slug still renders the stand-in style; an emoji that cannot render falls back to the symbol (`Views/Emoji.swift`) and the chip is still readable.
- Given before and after screenshots in light and dark at default and `accessibility1`, when attached, then the owner has signed off the faint light-mode window lift (D3) and the emoji from a phone screenshot (Q5). A simulator screenshot is not accepted for emoji.

Build: `frontend-engineer`. Spec: `designer`. Review: `designer` against the spec, then `qa-engineer` state matrix (empty day, meetings only, planned, armed, drag, and a timed event that starts before the day, so the A1 change later lands on a tested layout). Owner: CP2 (phone).

### E6. Today chrome, banner and empty states, including Q7 (issue #16) · M · owner 3.0 h · depends on: E1 (E3 first so screenshots are final)

Why: the Today screen is the morning pass. Today-first already moved the inbox and creation, so this story shrank from L to M: it is restyle, the toolbar hierarchy, and Q7.

Acceptance
- Given Today in the default, empty, meetings-only, armed, armed-no-gap, banner-with-Undo, banner-warning and streak states, when viewed, then header, action bar and banner use the tokens and one 16 pt page margin, and the hierarchy of streak, summary and day title survives `accessibility3`.
- Given the toolbar (streak, inbox, More), when viewed, then the designer's spec says what, if anything, is merged into the day header to give the timeline height back; if nothing, the spec says why.
- Given "Add my Workday" completes and at least one open task exists at that moment, when the banner appears, then the inbox opens at `.medium`, the detent the existing banner action already uses (`TodayView.swift:864`); the epic's "armed detent" does not apply because nothing is armed. Given zero open tasks, or the stamp wrote nothing, or it failed, or the day is in the past, then the inbox does not open. Given Undo is pending, then it stays reachable (the tray already shows the banner without its action).
- Note, not a test: auto-open ends the Today-first one-week inbox trial, because "never opens the inbox" can no longer be observed. Cost accepted by the owner's Q7 decision; see risk 4.
- Given every state in `docs/ui-spec-issue-3.md` section 6 and `docs/ui-spec-today-first.md` section 6, when regression-tested, then none behaves differently.

Build: `frontend-engineer`. Spec: `designer`. Review: `qa-engineer`. Owner: CP3 (phone, morning pass).

### E8. Permission, setup and error states (issue #18) · M · owner 2.5 h · depends on: E6

Why: a friend who denies calendar access, or grants Add Only, sees a dead app with no way to know why.

Acceptance
- Given Add Only access, when the app launches, then a distinct "can save blocks but can't see your meetings" state shows with a button that opens Settings, and `CalendarService` reports it separately from denied (today `.writeOnly` maps to `.denied`, `CalendarService.swift:82`). Copy names the Settings path the button opens, checked on the owner's iOS version, not assumed.
- Given `noCalendarAvailable`, when it happens, then an alert with Open Settings shows, not a banner.
- Given a warning or failure banner (not advisory), when 7 seconds pass, then it is still there; when the user taps its dismiss control, then it goes; when VoiceOver is on, then it is announced once.
- Given an advisory hint (the Today-first mis-tap lines such as "That gap is under 15 minutes"), when shown, then it keeps a timer. ASSUMPTION: Q4's "warnings sticky" covers failures and warnings that need action, not mis-tap hints; making hints sticky would leave a banner to clear after every stray tap. Correct this in one line if wrong.
- Given a warning that also carries Undo (partial-failure stamp results, built in `stampBanner`, `TodayView.swift:887-892`, and the failed-Undo retry banner, `:881-882`), when displayed, then Undo is reachable and dismissal is an explicit control, not a tap on the body, so a stray tap cannot silently drop the only way back. Success banners keep 2.6, 4 and 6 second timers unchanged.
- Given access granted but no calendar enabled, when Today loads, then its own empty state says so.
- Given a planning window whose end is not after its start, when set in Settings, then it is prevented or Today says "Your day ends before it starts. Check the planning window in Settings." Given a backup that restores such a window, then it is sanitised on restore (`Backup.swift:217` applies those settings).
- Given first launch, when the first frame draws, then starter templates are already seeded, so "Set up a template" never flashes (today seeding is in `.task`, `TodayView.swift:303`).
- Simulator states are produced by seeding only. Never touch the real Calendar.

Build: `frontend-engineer`, with `architect` deciding the write-only access case and where the window clamp lives, and `backend-engineer` for the pure clamp and access mapping with tests. Review: `qa-engineer`. Flag: `architect` before build.

### E10. Welcome slides for new users · M · owner 2.0 h · depends on: E8 (#18), E1

Why: a friend installing from TestFlight lands on Today with no idea what a block, the Workday or the inbox is. Owner decision 2026-12-14: welcome slides, not a guided day or contextual tips.

Acceptance (final copy and screens set by the designer spec, `docs/ui-spec-onboarding.md`)
- Given a fresh install, when the app first opens, then 3 to 4 swipeable welcome screens show before Today, and the last one leads into the calendar-permission request (the E8 screens own the denied and restricted states).
- Given an existing user who updates (stored data or settings already present), then the slides never show.
- Given someone who finishes or skips, then the slides do not show again on relaunch. A way to see them again lives in Settings.
- Light and dark, Dynamic Type up to accessibility sizes without clipping, VoiceOver reads each page and the page position, Reduce Motion respected. No emoji in the artwork (the simulator cannot render it), no third-party assets.
- The sample Workday card (`TodayView.swift:700`) and the slides do not repeat each other; the designer decides which says what.

Build: `designer` spec first, then `frontend-engineer`. Review: `qa-engineer`, `designer`. Owner: phone check of the full first run on a fresh install.

### E7. Sheets and Settings restyle (issue #17) · L · owner 4.0 h · depends on: E1, E2

Why: the app should read as one product, and these screens are where the old default look remains. The collision with #1 phase 3 that the epic warned about is gone (3.7 and 3.8 landed), so this is a restyle on top of them.

Acceptance
- Given any view under `Blockey/Views/`, when searched for `.caption`, then none remains outside the type-role definitions (26 today), and no spacing or radius value off the token scales remains (the token doc lists the stray values).
- Given the composer chips (now in `BlockComposerFields.swift` and `CategoryPicker.swift`, not `InboxTray`), when drawn, then they use fill, border and glyph with `inkPrimary` text, never a category tint as text.
- Given the inbox, plan sheet, block detail, templates, Settings, category screens, when viewed in light, dark and `accessibility3`, then every text pair is at least 4.5:1 and nothing clips.
- Given copy: "Alert at block start" becomes "Remind me about blocks"; "Restore from a backup" becomes "Replace tasks & templates..."; the block detail screens are titled with the block's own title (the template row editor with the row's title); `15.0h` becomes `15h` (`TemplatesView.swift:90`). The inbox empty body stays as shipped. Restore still confirms with counts before deleting.
- Category screens get a mapping only (roles and spacing), no restyle.

Build: `frontend-engineer`. Spec: `designer`. Review: `qa-engineer` (all sheets, three sizes, restore and plan-sheet behaviour unchanged). Owner: CP4 (phone, quick pass).

### E5. Timeline touch and flow (issue #15) · M · owner 2.5 h · depends on: E3

Why: small plan changes should cost one or two gestures. Long-press-to-create is dropped because tap-free-time shipped.

Acceptance
- Given the timeline, when the user swipes horizontally, then the day changes without fighting vertical scroll, block drag, or the tap-free-time layer. Swiping onto a past day shows the past-day bar; a DST day does not break the day.
- Given the timeline, when `visible` changes (the hour rolls over), then it does not scroll; it scrolls to now only on appear and on date change (`TimelineCanvas.swift:92` today scrolls on every change).
- Given the block detail sheet, when a block's length is changed from 30 to 90 minutes, then it takes at most two taps (reuse the composer's length chips and Custom picker). The stepper (`BlockDetailSheet.swift:48`) may stay beside them.
- Given place, Add my Workday, Place all and drag snap, when they happen, then a haptic fires via `.sensoryFeedback`; no custom generator. Given Reduce Motion is on, then any animation this story adds (day swipe, scroll to now) is replaced by a cross-fade or none. (Reduce Motion does not govern haptics, so it is tested on the animations.)
- Given the gesture map, when the designer delivers it, then it also fixes when the resize grabber shows and its hit area (moved here from E3).
- Failure cases: a swipe that starts on a block does not change day; a changed length that would overlap a meeting follows the owner's manual-overlap policy (open question 9) and is never clipped silently. Today drag move and resize write with no busy check (`TimelineCanvas.swift:337-388`, `TodayView.swift:502-504`) and so does the detail sheet (`TodayView.swift:277-279`); "fixed events always win" is a rule for automatic placement, so refusing only in this sheet would make the sheet stricter than drag.

- Added from the E3 design review (2026-12-14): the resize grabber never overlaps chip text. Today it sits about 1.5 pt under the trailing time of a `single` chip at default size and strikes through it at accessibility1.

Build: `frontend-engineer`. Spec: `designer` (gesture map first). Review: `qa-engineer` (gesture conflict matrix, DST day, VoiceOver alternative for day change). Flag: `architect` only if duration preset logic needs a `Scheduling/` function; if it does, it goes there with tests first.

### E4. Timeline accessibility and Dynamic Type (issue #14) · L · owner 4.0 h · depends on: E3

Why: Thai students on small or large-text phones are plausible users, and VoiceOver users cannot use the timeline today.

Acceptance
- Given Dynamic Type up to `accessibility5`, when the timeline shows, then `hourHeight` and `gutterWidth` scale (`@ScaledMetric`), the hour label does not truncate, and no meeting is hidden. The cap of canvas text at `accessibility1` is written in a code comment and in the token doc.
- Given `hourHeight` now scales, when E3's 15 minute `titleOnly` check is re-run at default and `accessibility1`, then it still passes.
- Given VoiceOver on a block, when the actions rotor is opened, then it offers move 15 minutes earlier or later and longer or shorter, each speaking the result. A move that would overlap a meeting follows the one manual-overlap policy the owner picks (open question 9), the same as drag; if that policy refuses, the reason is spoken.
- Given labels, when read, then they match "Standup, meeting, 9:30 to 10 AM, not movable" and "Deep work block, 2 to 3 PM", using the category title so custom names read correctly.
- Given the resize handle, when measured, then its hit area is at least 44 x 44 without covering short blocks; blocks shorter than 30 minutes have no resize gesture.
- Given VoiceOver reading order, when walked, then free slots and blocks read in time order, not all gaps first (the Today-first spec flagged this as unchecked).
- Given the owner's phone, when a VoiceOver walkthrough of header, a meeting, a block, a free slot, the inbox and the plan sheet is done, then it is recorded as passing, or the failures are filed.

- Added from the E3 design review (2026-12-14): remove the interim `titleOnly` cap at the `large` text size (`ChipDensity.maxTypeSize`), so 15-minute titles, the meeting lock and the glyph scale for accessibility sizes. Make `hourHeight`, `minimumBlockHeight`, the glyph slot and the density thresholds scaled metrics, with thresholds derived from line heights measured at the current size. Gutter hour labels do not truncate ("9 P / M" at accessibility1 today). Evidence: `e3-light-ax1.png` shows the 30-minute and 60-minute chips clipped, with the glyph overlapping the title.

- Added from the E6 design review (2026-12-15): at accessibility sizes the now-time pill must not be clipped by the header. It overflows the fixed 52 pt gutter and sits half under the header rule when the scroll anchor puts the now-line at the very top. Anchor the now-line about 24 pt below the top and give the content a top margin of half the pill height. Gutter width scales with type. Evidence: `e6-default-ax3.png`.

Build: `frontend-engineer`. Spec: `designer`. Review: `qa-engineer` (Dynamic Type matrix to AX5). Owner: CP5 (phone VoiceOver, cannot be delegated).

### E9. Task and template upkeep (issue #19) · L · owner 3.5 h · depends on: E7

Why: retyping a task or rebuilding a good day by hand is the daily friction after the first week.

Acceptance
- Given a task row, when its duration is tapped or the row is long-pressed, then an editor opens for title, length and category; saving changes the task, cancelling changes nothing.
- Given a day with blocks, when "Save today as a template" is chosen, then a template is created from the day's own Blockey blocks only, in start order, named by the owner; meetings are excluded; an empty day disables the item; overlapping blocks are kept in order and the result is explained, not silently reshaped; a name that already exists asks before replacing, and the replace is undoable or confirmed.
- Given the planner layer, when the template is created, then it goes through `Planning/` and `BlockWriting` (ADR 007), with `EKEvent` staying inside `Calendar/`.
- Marking a task done is out of this story (see A2, A3).

Build: `frontend-engineer`, with `backend-engineer` for template-from-day in `Planning/` or `Scheduling/` with tests. Spec: `designer`. Review: `qa-engineer`. Flag: `architect` confirms the layer placement before build.

### A1. Gaps 3 and 4: what counts as busy · L (resized from M by architect review; hours not yet re-estimated) · owner 3.0 h (about 1.0 h design in week 1, 2.0 h build) · depends on: E9 in merge order (the owner decided gaps follow the redesign); the architect design can start in week 1

Why: both gaps make a day look wrongly booked, and a friend's phone has far more subscribed calendars than the owner's. This is the most likely first-run failure for a new user.

Acceptance
- Given a timed event that starts before the day and ends after it, when the day loads, then it does not by itself make the whole day unavailable. Rule (architect review, 2026-12-14; replaces the earlier "24 hours or longer is a banner" assumption): the decision is made per day, by coverage, not by the event's total length. If the event covers the whole of that calendar day (start of day to start of next day, from `Calendar`, never 86,400 seconds, so a 23 or 25 hour DST day works), it is shown as a banner on that day and consumes no time. Otherwise it is busy for the part that falls on that day. Example: a flight from 14:00 that lasts 26 hours is busy 14:00 to 24:00 on day one, a banner on no day, and busy 00:00 to 16:00 on day two; a conference from Monday 09:00 to Wednesday 17:00 is busy on Monday and Wednesday and a banner on Tuesday. Why not the 24 hour rule: it would turn the flight's first evening into free time, so stamping and fill-day could land on it, which breaks "fixed events always win". Clipping to the day already happens (`DaySchedule.gaps` clamps busy to the window, `DaySchedule.swift:43`), so the only new behaviour is the fully covered day. Given an event that clips to a few hours, then those hours are busy and a block is never placed on them.
- Given an event marked Free (EventKit `availability == .free`), the architect decides whether it counts as busy. Today it does. To confirm in the A1 design; not assumed here.
- Given a first run on a phone with subscribed calendars, when the day loads, then they follow the default the owner picks (open question 6; this is an owner decision, not a default this plan sets). Why it needs a decision: birthday and holiday events are usually all-day, and all-day events are already kept out of busy (`CalendarService.swift:199`), so the default mainly bites on subscribed calendars with timed events. A university timetable feed is the obvious one for a Thai student, and defaulting it to not busy lets automatic placement stamp over lectures. To confirm on a real phone: which calendar types carry timed events.
- The per-calendar toggles already exist (`SettingsView.swift:96-111`); this story makes them reflect the new default, it does not build them. Note that "off" today hides the calendar's events from the timeline entirely (`CalendarService.swift:184-186`), while the footer says "Turn one off and its events stop blocking out time". The architect decides whether "not busy" means hidden or shown but not busy, and the copy is made true either way.
- Given a calendar the user explicitly turned on, then it stays on across relaunch, and across backup and restore on the same phone. `calendarIdentifier` is not portable across devices, so a restore onto a different phone is not required to carry these choices.
- Given an owner whose `hiddenCalendarIDs` is already stored, when this ships, then their existing choices are not changed. The architect decides how "never set" differs from "set to empty", since both are `""` today (`TodayView.swift:20`).
- Given any calendar that is not hidden, when an event on it overlaps a slot, then automatic placement (stamp, fill-day, Place all) never overlaps it. Fixed events always win.
- Given a restored Backup v2 that carries `hiddenCalendarIDs` (`Backup.swift:66,217`), when restored, then the semantics match the new default and an older backup restores without error.
- Tests live in `Scheduling/` as pure functions over time ranges (clip, whole-day coverage, the first and last day of a multi-day event, midnight crossing, DST day of 23 and 25 hours, zero-length, recurring), built with `Calendar.current`. Note that this Mac's `Calendar.current` is Buddhist, so tests must not assume a Gregorian year.

Layering note for `architect`: the rule is pure and belongs in `Scheduling/`, but the facts it needs (calendar type, event span) only exist in EventKit, so `Calendar/CalendarService.contents` must call it, and the "never set versus empty" storage may need a Backup bump (ADR 005).

Build: `backend-engineer` (pure rule, tests) and `frontend-engineer` (Settings toggles). Review: `qa-engineer`. Flag: `architect` before build, and to lead.

### A2. Task completion ADR · S · owner 1.5 h · depends on: none (docs only, may be drafted in week 1)

Why: `completedAt` has no writer, so there is no completion, rollover or reflow. CLAUDE.md names this as the likeliest reason the app gets abandoned. The ADR must settle the product questions before anyone builds.

The ADR must decide, each with a recommended default:
1. Where "done" lives. `TaskItem.completedAt` cannot be the whole answer: `place()` deletes the `TaskItem` (`DayPlanner.swift:718`) and `returnToInbox` mints a new one with a new id (`DayPlanner.swift:768-772`), so for any placed work there is no task to mark. `completedAt` can only cover ticking off an inbox task that was never placed. For blocks the ADR picks one of: (a) a done marker in the block's token beside `t=` (unknown query items already round-trip verbatim, `BlockToken.swift:88,107`, and the token survived iCloud per the ADR 002 addendum; lost if the user edits the URL, which is ADR 002's accepted degradation); (b) keep the task alive after placement, which needs gap 1's reconciliation pass and a `BlockMeta`-like record that does not exist; (c) insert a done `TaskItem` snapshot when a block is completed. The architect recommends one; option (a) needs no reconciliation pass.
2. What the calendar shows for a done block (unchanged, title prefix, a note), given the user can edit it in Calendar.app and ADR 001 says nothing may assume the token survives.
3. Rollover: what happens to an undone task whose block has passed (returns to the inbox, stays, asks). Note that any automatic rollover is a pass over past days' events, the same shape as the missing reconciliation pass, and that `returnToInbox` deletes the event, which would also erase the history that title suggestions (ADR 006) and the streak seed read.
3a. Reflow: CLAUDE.md gap 2 names "completion, rollover, or reflow". The ADR includes reflow or scopes it out explicitly.
4. The interaction with gap 1: `place()` deletes the `TaskItem`, so deleting a block in Calendar.app loses the task; completion has to work with no reconciliation pass, or the ADR says the pass is built first.
5. What Backup v2 and Undo carry (`UndoRecord.completedAt` already exists, `DayPlanner.swift:58`).
6. What the streak counts (today it counts adding blocks).

Acceptance: the ADR is written in `docs/adr/008-*.md`, the architect has reviewed it, and the owner has answered items 1 to 3 (they are product choices). Build does not start without it.

Build: `architect` writes. Review: `qa-engineer` for testability, owner for items 1 to 3. Flag: this is the structural story; architect first.

### A3. Task completion build · L · owner 4.0 h · depends on: A2 accepted, E7 (task rows are restyled first so the two do not collide). It does not depend on E9; the task editor and completion touch the same rows, so if both are in flight the later one rebases.

Acceptance (final form set by A2; these hold whatever it decides)
- Given an inbox task, when the user marks it done, then `completedAt` is set and the open-task count and inbox badge drop.
- Given a placed block, when the user marks it done, then the done state is stored where A2 item 1 decided (there is no `TaskItem` behind a placed block, `DayPlanner.swift:718`), the block reads as done on the timeline and to VoiceOver, and the day summary stays correct.
- Given a done task, when Undo is available, then it reverses the completion.
- Given the owner deletes the block in Calendar.app, then the behaviour is exactly what A2 specified, and a test pins it.
- Given a restore from a Backup v1 or v2, when it contains done tasks, then they restore without error (`Backup.swift:110` currently drops done tasks on export; the ADR decides whether that stays).
- Rollover follows A2 and is tested with a day boundary and a DST day.

Build: `backend-engineer` (planner, model, tests) then `frontend-engineer` (row and block affordance). Review: `qa-engineer`. Owner: CP6 (phone, one full morning pass).

## 6. Owner-only checkpoints (the bottleneck)

Each is something only the owner can do. Batch them; each wait stalls the chain.

| # | When | What the owner does | Unblocks |
|---|---|---|---|
| CP1 | After E1 | Phone: system controls in ink (D8), veto or accept D1 to D8, in light and dark. Merge E1, E2. | E3 |
| CP2 | After E3 | Phone: timeline in light and dark, emoji sign-off (Q5), faint light window lift (D3). Merge. | E5, E4 |
| CP3 | After E6 | Phone: one morning pass including the inbox opening after Add my Workday. Merge. | E8 |
| CP4 | After E7 | Phone: quick pass of sheets and Settings. Merge. | E9, A3 |
| CP5 | After E4 | Phone: VoiceOver walkthrough, Dynamic Type at a large size. | Sprint close |
| CP6 | After A3 | Phone: complete a task end to end. Answer A2 items 1 to 3 before A3 starts. | Sprint close |
| Every Monday | Weekly | Re-sign the build (free Apple ID, 7 days), `git push` and merge approvals. Check the profile date first if the app will not launch (command in CLAUDE.md). | Everything |

The merge order is the decided order: E1, E2, E3, E7, E6, E8, E5, E4, E9, then A1, then A3. Phone checkpoints are tied to stories, not weeks.

## 7. Week plan and what happens if time runs out

Owner hours per week, summed from the section 3 figures (a story that spans weeks is split):

| Week | Planned work | Planned h | Ceiling |
|---|---|---|---|
| 1 (14 to 20 Dec) | E1 1.0, E2 1.0, E3 5.0, E7 4.0, E6 3.0, A2 1.5, A1 design 1.0, re-sign 0.25 | 16.75 | 25 nominal, about 20 realistic |
| 2 (21 to 27 Dec) | E8 2.5, E5 2.5, re-sign 0.25 | 5.25 | 6 |
| 3 (28 Dec to 3 Jan) | E4 4.0, E9 first 1.75, re-sign 0.25 | 6.0 | 6 |
| 4 (4 to 10 Jan) | E9 rest 1.75, A1 build 2.0, A3 first 2.0, re-sign 0.25 | 6.0 | 6 |
| 5 (11 to 17 Jan) | A3 rest 2.0, re-sign 0.25 | 2.25 | 6 |
| Total | | 36.25 | |

Check: 16.75 + 5.25 + 6.0 + 6.0 + 2.25 = 36.25, which equals the 35.0 subtotal plus 1.25 re-sign (5 x 0.25). Contingency available inside the ceilings in weeks 2 to 5 is 0.75 + 0 + 0 + 3.75 = 4.5 h against the 5.3 h I wanted. Weeks 3 and 4 are full. Week 1 is deliberately loaded with the work that has the fewest dependencies (E7 depends only on E1 and E2 and touches different files from E3; E6 follows E3 the same week) and with the two documents (A2, the A1 design), because week 1 is the only week with spare hours.

Stretch: if the agent chain allows, start E8 in week 1 (about 2.5 h more, 19.25 h total). That moves 2.5 h of load out of week 2, and raises contingency to about 7 h. Do not plan on it.

The A1 design and the A2 ADR are the only work that runs ahead of the decided order. They are documents, collide with nothing, and A2 needs owner decisions that are cheapest in the 25 h week. All A1 and A3 code merges after the redesign, as decided.

Default if time runs out (check at the end of week 4): the decided order is kept. The tail carries over, A3 first and then A1, into week 6 (18 to 24 Jan), and TestFlight moves later by that amount. Redesign stories are not dropped to protect the gaps.

Option B (protect the gaps by slipping E9, E4, E5) was declined by the owner on 2026-12-14. The redesign stories are not cut; A3b (rollover) was then moved to the next sprint on 2026-12-14 to make room for E10 (welcome slides); the tail carries into week 6.

Implied dates. On the default plan, sprint 2 ends 17 Jan, or 24 Jan with a one-week carry-over. TestFlight readiness (next sprint, section 10) then has about 2 weeks before 31 Jan on 12 build hours, and Beta App Review adds waiting time I cannot size. Friends therefore get a build around 7 Feb at best and about 14 Feb after a carry-over, leaving roughly 7 or 6 weeks of use before the 31 Mar gate (30 weekly users, plus unprompted use or referral). That is about 4 new weekly users a week from the moment friends have the build, which is the number to keep in view.

## 8. Risks

1. The two deadlines collide. Sprint 2 ends 17 Jan; the 31 Jan interviews and the TestFlight sprint share the final 2 weeks, about 12 build hours. A friend build before 31 Jan is unlikely, and the 31 Mar gate then leaves about 6 to 7 weeks of use (dates in section 7). Mitigation: assumption 3, interviews do not wait for the build. If the owner wants friends on a build sooner, that is a scope decision for the owner: the smallest set worth showing is E1, E3, E6, E8 and A1, and it would split the "all before TestFlight" decision.
2. Owner hours are the bottleneck and my conversion is a guess. Mitigation: the recalibration rule in section 3 after E1 and E2.
3. The weekly re-sign costs the owner time and can silently stop the app (ADR 004). Mitigation: the in-app calendar reminder exists; the owner re-signs on a fixed day.
4. Q7 auto-open and the Today-first inbox trial conflict: once the inbox opens itself, the owner can no longer learn whether they would have opened it. The owner chose Q7; the cost is recorded in E6 so it is not a surprise.
5. Gesture conflicts: swipe-for-day, long-press-to-move, tap-free-time and scroll share one canvas. E5 starts with a gesture map; unverified until tried on a device.
6. Emoji cannot be judged in the simulator (CLAUDE.md). E3 and E7 sign-off needs the owner's phone, and a screenshot from the simulator must never be used to "fix" emoji.
7. Docs over-promise. Every story's builder diffs the cited doc against source before building on it; this plan's section 4 shows how many redesign-plan claims had already moved.
8. Gap 2 is large and touches two stores. If A2 finds that completion needs the gap 1 reconciliation pass first, A3 grows past L and slips out of this sprint. A2 states the size honestly before A3 is committed. Architect review: marking a block done does not need the pass if "done" rides in the token (A2 item 1, option a); automatic rollover does need a pass over past days. Recommended split: A3a mark done and Undo (inbox task and block), A3b rollover, with A3b the first thing cut.
9. Gaps 1 and 5 stay open in this sprint. With friends' larger calendars, the missing debounce (`CalendarService.swift:67`) may make the app slow. Not fixed here; watch for it in friend testing.
10. Free-account signing cannot produce a build a friend can install without the owner's Mac. That is the reason TestFlight is next, not a risk to this sprint.

## 9. Explicitly out of scope for sprint 2

- Any analytics SDK, any code that counts opens or users. App Store Connect and TestFlight numbers only.
- Thai and English localisation, StoreKit and Pro (Pro is due 30 Apr 2027).
- Gap 1 (reconciliation pass) and gap 5 (event-store debounce), beyond the notes above.
- A light and dark toggle, custom accent colours, gradients, illustration.
- Deleting the inbox (a later, separate decision with an ADR, per the Today-first spec).
- Long-press-to-create on the timeline (superseded by tap-free-time).
- Any EventKit operation against the real Mac Calendar. Seed the simulator only.
- Filing issues, changing the board, committing or pushing (owner's call).

## 10. Next sprint (TestFlight readiness), not in scope

Everything here is for a later sprint. Each item states what I verified in code and what still needs checking.

1. Gate the sideload-only re-sign reminder off for TestFlight. Verified: `SigningReminder` writes an all-day "Re-sign Blockey" calendar event with an alarm and notes that tell the reader to open `Blockey.xcodeproj` and press Run (`Scheduling/SigningReminder.swift:18,91-99`); `TodayView.scheduleSigningReminder` calls it whenever `ProvisioningProfile.expirationDate` is non-nil (`TodayView.swift:983-988`); ADR 004 says it only runs for profiles expiring within 30 days and "switches itself off the day the $99 is paid". Not verified: whether a TestFlight or App Store build contains `embedded.mobileprovision` at all. If it does not, the reminder is already inert; if it does and the date is a year out, the 30 day horizon makes it inert. Both rely on Apple's packaging behaviour I could not test. The reminder writes into a stranger's real calendar and tells them to use Xcode, so gate it explicitly (build setting or compile flag) rather than rely on that, and add a test. Architect review: ADR 004's "switches itself off" only holds when a long-lived profile is present. If a build has no `embedded.mobileprovision`, `TodayView.swift:984` returns before `ensureSigningReminder` runs, so its cleanup branch (`CalendarService.swift:546-553`) never removes a reminder already written. Friends never sideload, so this is the owner's own calendar: the gate must also delete the pending reminder once, or the owner deletes it by hand.
2. Move signing to the paid team. Today the team is `X2Q6Y3TM49` in both app configs (`project.pbxproj:262,294`) with automatic signing, bundle ID `com.kase.blockey`, version 0.1. The paid team's ID is unknown until the owner accepts the App Store Connect agreements, so it is deliberately not guessed here. ADR 003 records that a changed bundle ID loses SwiftData (tasks, templates, settings). A changed team is likely to do the same even with the same bundle ID: the app's application identifier is the team ID plus the bundle ID, and iOS is expected to refuse to install a build from another team over the sideloaded one, which forces a delete (to confirm on the phone). So the owner exports a Backup v2 before the first paid-team or TestFlight install, whatever happens to the bundle ID, and restores it after.
3. Check the external-testing requirements against Apple's current rules. From a search on 2026-12-14, not confirmed against the live pages: external testers need a first-build Beta App Review, a beta app description and a feedback email ([Invite external testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers)); a privacy policy URL is listed as required for all apps ([App privacy reference](https://developer.apple.com/help/app-store-connect/reference/app-privacy)), and I could not confirm whether it gates TestFlight external review specifically. No privacy manifest exists in the repo (`**/*.xcprivacy` finds none), and the app reads and writes `UserDefaults` through `@AppStorage`; whether App Store Connect rejects or only warns about an undeclared required-reason API is stated differently by different sources ([Apple: describing use of required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api.md)), so the owner or `devops-engineer` must check. Architect review: Apple's own 2024 notice makes rejection certain only for newly added third-party SDKs and says the requirement "will expand to include the entire app binary" ([Apple developer news](https://developer.apple.com/news/?id=pvszzano)); developers report ITMS-91053 emails for app-own `UserDefaults` use. Either way the fix is one plist with no dependency, so add `PrivacyInfo.xcprivacy` declaring `NSPrivacyAccessedAPICategoryUserDefaults` (reason CA92.1, to confirm against Apple's list) as a required item rather than a check. No file-timestamp, disk-space or uptime API is used in `Blockey/` today (grep, 2026-12-14). Also to confirm: internal testers (App Store Connect users on the team) skip Beta App Review, which may suit 10 friends. `finance-legal` should draft the privacy policy: Blockey reads the user's whole calendar, which is sensitive, even though nothing leaves the device.
4. Gap 1 and SwiftData durability (ADR 003) for other people's data. `place()` deletes the `TaskItem`, so a friend who deletes a block in Calendar.app loses the task. ADR 003 says deleting the app loses tasks and templates, with no iCloud fallback (CloudKit needs a paid account, which will exist by then, so that decision can be reopened). Both are tolerable for the owner and not for a stranger, and A2 may already force the reconciliation pass.
5. Thai and English, and StoreKit, are deferred. Pro is due 30 Apr 2027. Anything in sprint 2 that adds user-facing copy should go through one place (the existing `PlanCopy` and similar) so localising later is mechanical; that is a note, not a story.

## 11. Open questions (with defaults)

| # | Question | Default if the owner says nothing |
|---|---|---|
| 1 | Do the 10 interviews need the build? | No (assumption 3). |
| 2 | Q7 detent: `.medium` or `.height(112)`? | `.medium`; "tasks wait" means at least one open task at the moment the stamp finishes. |
| 3 | Q4 scope: do mis-tap hints go sticky too? | No, failures and actionable warnings only. Dismissal is an explicit control, so a stray tap cannot drop Undo. |
| 4 | Design tokens D1 to D8 | Recommendations stand; veto at CP1. |
| 5 | A1: when is a multi-day timed event not busy? | Settled by architect review: per day, by coverage. A day the event fully covers shows it as a banner; any other day counts the part that falls on it as busy. Not by total length. |
| 6 | A1: which calendars default to not busy? | Decided 2026-12-14: everything busy by default; see section 2. |
| 9 | Manual overlap policy: may a manual edit (drag, resize, detail-sheet length, VoiceOver action) overlap a meeting? | Decided 2026-12-14: allow, with an overlap marker; see section 2. |
| 10 | Gap 2: where "done" lives for a placed block | Decided 2026-12-14: option (a), a marker in the token; see section 2. |
| 11 | Gap 2: is reflow in sprint 2? | Decided 2026-12-14: out. |
| 7 | Cut order if the week 4 check fails | Decided 2026-12-14: A3b (rollover) first. Redesign stories are not cut; the tail carries into week 6. |
| 8 | Which agent builds pure-layer code? | `backend-engineer` (assumption 6). |

## 12. Handoff: build order tagged by agent

1. `designer`: E2 report and chip anatomy, E3 timeline spec, E6 Today spec (week 1, in parallel with 2 and 3).
2. `frontend-engineer`: E1 accent and onFill change; `qa-engineer` reviews. (CP1)
3. `frontend-engineer`: E3; `designer` then `qa-engineer` review. (CP2)
4. `architect` (REVIEW BEFORE BUILD): A2 ADR draft (owner answers items 1 to 3), the A1 rule and storage design, the E8 write-only access case and window clamp location, the layer placement for E9 template-from-day.
5. `frontend-engineer`: E7; `qa-engineer` reviews. (CP4)
6. `frontend-engineer`: E6; `qa-engineer` reviews. (CP3)
7. `backend-engineer` and `frontend-engineer`: E8; `qa-engineer` reviews.
8. `frontend-engineer`: E5; `qa-engineer` reviews.
9. `frontend-engineer`: E4; `qa-engineer` reviews. (CP5)
10. `frontend-engineer`, `backend-engineer`: E9; `qa-engineer` reviews.
11. `backend-engineer` and `frontend-engineer`: A1; `qa-engineer` reviews.
12. `backend-engineer` then `frontend-engineer`: A3 after A2 is accepted and E7 is merged; `qa-engineer` reviews. (CP6)
13. `architect`: final pass diffing ADRs and `CLAUDE.md` gaps against source, since this repo's docs have over-promised twice.

Needs `architect` review before implementation starts: A1 (layering across `Scheduling/` and `Calendar/`, storage and Backup impact), A2 (whole ADR), E8 (access case and window clamp), E9 (template-from-day layer), and E5 only if it adds a `Scheduling/` function.

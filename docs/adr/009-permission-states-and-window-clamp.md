# ADR 009: Permission states, setup errors, sticky warnings and the planning window clamp

Status: proposed
Date: 2026-12-15
Story: E8 (issue #18). Feeds E10 (welcome slides, `docs/ui-spec-onboarding.md`).

Every mechanism below was grepped on `sprint-2` at d180396. Paths are under `Blockey/` unless they
start with `BlockeyTests/`, `docs/` or `Blockey.xcodeproj/`. Line numbers drift; re-grep by symbol.

## Context

A friend who denies calendar access, or picks Add Only, sees a dead app with no reason. E8 fixes
that and four smaller setup and error states. The constraint is **correctness in front of the
first ten TestFlight users**: every state must say what is wrong and how to fix it, and nothing may
write data the app cannot later find again.

### What the code does now

- `CalendarService.Access` has four cases: `undetermined, granted, denied, restricted`
  (`Calendar/CalendarService.swift:15-19`). `refreshAccessStatus()` maps `.writeOnly` to `.denied`
  (`:82`). Every read and write is guarded by `access.isGranted` (`:178`, `:220`, `:250`, `:284`,
  `:298`, `:349`, `:416`, `:443`, `:454`, `:512`).
- `RootView` switches on `calendars.access` (`Views/RootView.swift:10-19`): `.granted` shows
  `TodayView`, `.undetermined` shows `PermissionPrompt(.asking)`, `.denied` and `.restricted` share
  `PermissionPrompt(.blocked)` with Open Settings (`:66-73`, `UIApplication.openSettingsURLString`).
  Access is re-read on `scenePhase == .active` (`:21-24`).
- The app only declares `NSCalendarsFullAccessUsageDescription` (`project.pbxproj:267,299`) and only
  calls `requestFullAccessToEvents()` (`CalendarService.swift:89`). Deployment target is iOS 18.0.
- A token on an event outside the Blockey calendar is ignored and the event reads as `.fixed`
  (`Calendar/Block.swift:73-76`).
- `Failure.noCalendarAvailable` is thrown only by `ensureBlockeyCalendar()` (`CalendarService.swift:119`).
  It is **swallowed or rewritten on three of its paths**: the stamp loop turns it into a row failure
  (`Planning/DayPlanner.swift:568-581`), `NewBlockSheet` turns it into `.saveFailed`
  (`Views/NewBlockSheet.swift:288-291`), and the signing reminder uses `try?`
  (`Views/TodayView.swift:1122`). Only `perform`, `place`, `returnToInbox` and `clearDay` show its
  text, as a 7 second warning banner (`TodayView.swift:941`, `:1096`, `:1106`, `:1131`).
- `contents(for:)` returns an empty `DayContents` when access is missing or no calendar is visible
  (`CalendarService.swift:178`, `:187`). An empty day and "no calendars at all" look identical.
- `PlanBanner.lifetime` (`Views/PlanBannerView.swift:53-58`) gives warnings 7 s, Undo 6 s,
  after-Undo 4 s, the rest 2.6 s. The xmark shows only under VoiceOver (`:119-128`). A body tap on a
  banner with Undo does nothing (`:145-150`). Announcement is once per banner id
  (`TodayView.swift:363-365`). The timer task is `TodayView.swift:366-371`.
- Advisory banners already exist: `PlanBanner.tapHint` is `isWarning: true, isAdvisory: true` and
  `PlanBanner.added` is advisory (`Views/TodayFirstRules.swift:12-20`). `keepingUndo` makes an
  advisory banner yield **only to a banner carrying Undo** (`PlanBannerView.swift:43-46`).
- Planning window: `DaySchedule.window(for:startMinute:endMinute:)` (`Scheduling/DaySchedule.swift:117-124`)
  builds a `TimeRange`, whose init clamps `end` up to `start` (`Scheduling/TimeRange.swift:12-16`).
  So an inverted window silently becomes an **empty** window: no gaps, every tap rejected as
  `outsideHours`, no explanation. Settings has two unconstrained `DatePicker`s
  (`Views/SettingsView.swift:48-49`, binding at `:293-300`), so "Day ends 00:00" stores 0.
- **Restore already sanitises the window.** `BlockeyBackup.validated()` keeps the pair only when
  both are in `0...1440` and `start < end`, and ignores a lone half (`Models/Backup.swift:208-215`),
  pinned by `BlockeyTests/BackupV2Tests.swift:331-354`. The plan's `Backup.swift:217` now points at
  the hidden-calendars line. That acceptance item is already met.
- Starter templates are seeded in `TodayView`'s `.task` (`TodayView.swift:318`), so only after
  access is granted and only after the first frame. `StarterData.seedIfNeeded` sets the flag, then
  inserts, and relies on autosave (`Models/StarterData.swift:11-43`). It has no test. The container
  is created by the `.modelContainer(for:)` modifier (`BlockeyApp.swift:15-22`). Tests run hosted in
  the app (`project.pbxproj:334`), so `BlockeyApp.init` runs during `scripts/test.sh`.

### What write-only access means (Apple's documentation, not tested here)

From "Accessing the event store" (EventKit docs, fetched 2026-12-15): write-only access "lets your
app create new events but doesn't let it read any events or other calendar information, including
events your app created". "A request for a list of calendars returns a single virtual calendar,
that doesn't represent any real calendar in the event store. Requests for events on the virtual
calendar return no results. When your app creates an event, EventKit saves it to a calendar that's
chosen by the person using your app."

Applied to this code:

- `blockeyCalendar()` can never find the Blockey calendar, by id or by title. `ensureBlockeyCalendar()`
  would try `saveCalendar` against a virtual source; what that does is unknown.
- A block written anyway lands in the user's default calendar. `contents`, `existingTokenIDs`,
  `applyUndo`, `event(for:)`, `deleteAllBlocks` and `blockHistory` all go blind. `existingTokenIDs`
  failing reads as "none" (ADR 007 :168), so Undo would reinsert and duplicate.
- Worst, after a later upgrade to Full Access every such block sits outside the Blockey calendar and
  reads as `.fixed` (`Block.swift:73-76`): the user's own blocks become immovable meetings that eat
  gaps. That breaks ADR 001's "a block is an EKEvent in the Blockey calendar" for good, for those
  events, with no way to tell them apart.

ADR 001 (lines 103-105) already rules out a degraded local-only mode.

## Decision 1: write-only access is a blocked state with its own screen

### Options

- **A. Add-only mode.** Let the app write blocks blind. Buys a semi-working app. Costs everything in
  the list above, including silent conversion of blocks into fixed events after an upgrade.
- **B. Blocked state, distinct copy (chosen).** No writes, a screen that names the fix. Costs: a
  user with Add Only cannot plan at all until they change it.
- **C. Keep mapping to `.denied`.** Zero cost. Leaves the wrong instruction on screen (the denied
  copy tells someone who already allowed something to "turn it on").

### Decision

1. `CalendarService.Access` gains `case writeOnly`. `isGranted` stays `self == .granted`, so every
   existing guard keeps refusing reads and writes with no change. The enum carries no EventKit
   type, so views may switch on it.
2. The mapping moves into a static, testable function in `Calendar/` (EventKit stays there):
   ```swift
   extension CalendarService.Access {
       static func from(_ status: EKAuthorizationStatus) -> Self
   }
   ```
   `.fullAccess -> .granted`, `.writeOnly -> .writeOnly`, `.denied -> .denied`,
   `.restricted -> .restricted`, `.notDetermined` and anything else `-> .undetermined` (including
   the deprecated `.authorized`, which an iOS 18 build should never see). `refreshAccessStatus()`
   becomes one line over it.
3. Which screen shows is a pure, Foundation-only decision in `Views/` (the `TodayFirstRules.swift`
   pattern), so it is tested without SwiftUI:
   ```swift
   enum RootScreen: Equatable {
       case today, asking, blocked(BlockedReason)
       enum BlockedReason: Equatable { case denied, restricted, writeOnly }
       static func screen(for access: CalendarService.Access) -> RootScreen
   }
   ```
   `RootView` switches on `RootScreen.screen(for: calendars.access)`. E10 later adds `.welcome`
   and a `hasSeenWelcome` input to this one function (Decision 5).
4. Copy lives in a Foundation-only `PermissionCopy` enum in `Planning/` beside `PlanCopy`, so a
   translation pass has one file. Per reason:
   - `denied`: access is off; button **Open Settings**.
   - `writeOnly`: Blockey has Add Only access, so it cannot see your meetings **or the blocks it
     saved**, and cannot plan; button **Open Settings**. The plan's wording ("can save blocks but
     can't see your meetings") is not adopted, because under this decision Blockey does not save
     blocks. Owner question 1.
   - `restricted`: access is limited on this iPhone (for example by Screen Time or a managed
     profile) and whoever manages it can change it. **No Open Settings button**: the user cannot
     change it there, so the button would be a dead end.
5. Settings button behaviour: `UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString))`,
   which opens Blockey's own page in Settings. The copy names only the steps **after** the landing
   page ("then Calendars, then Full Access"), so it does not depend on where iOS files the app
   list. Return is handled by the existing `scenePhase == .active` refresh. Exact row and option
   names are a device check (D2), per the plan's acceptance.
6. Hedge for the upgrade path: when `refreshAccessStatus()` moves `access` from `.writeOnly` (or
   `.denied`) to `.granted`, call `store.reset()` and bump `revision`, so a store that cached the
   virtual calendar re-reads. Cheap, no pending changes exist at that moment. Whether it is needed
   is device check D3.
7. `requestAccess()` is not called from the write-only screen. Whether iOS re-prompts an app that is
   already write-only is unknown (D1); Settings works either way.

The signing reminder (`ensureSigningReminder`, guarded by `isGranted`) is not written under write-only.
Only the owner's free-account build uses it. Accepted.

## Decision 2: the planning window clamp

### Options

- **A. Prevent in Settings only** (`DatePicker` ranges or auto-pushing the other value). Two
  interdependent pickers trap the user (cannot move the window later without moving the end first),
  and auto-pushing edits a value they did not touch. Also does nothing for values already stored.
- **B. Pure validity check, surfaced in Settings and on Today (chosen).**
- **C. Silently clamp to a minimum window.** Hides a real misconfiguration and invents hours.

### Decision

1. A pure function in `Scheduling/DaySchedule.swift`, beside `window(for:)`:
   ```swift
   enum WindowProblem: Equatable, Sendable { case endNotAfterStart, outOfRange }
   /// Nil when 0 <= start < end <= 1440. The one rule for a valid planning window.
   static func windowProblem(startMinute: Int, endMinute: Int) -> WindowProblem?
   ```
   It returns validity, not a corrected window: Today must say what is wrong. `window(for:)` is
   unchanged and keeps returning an empty range for an inverted pair (`TimeRange` clamp), so every
   planning path already refuses safely.
2. `Backup.validated()` replaces its inline check (`Backup.swift:211-212`) with
   `DaySchedule.windowProblem(...) == nil`, so the rule exists once. Behaviour is identical;
   `BackupV2Tests:331-354` must stay green unchanged.
3. Settings: no picker constraints. When `windowProblem` is non-nil, the Planning window footer
   switches to the warning copy. Proposed (owner question 2): a "Day ends" of 00:00 is stored as 1440
   (midnight), which `timeOfDay` already supports (`DaySchedule.swift:112-114`) and the getter
   displays as 00:00. A window that crosses midnight (22:00 to 02:00) stays invalid in sprint 2.
4. Today: a persistent inline state, not a banner (it is a condition, not the result of an action):
   "Your day ends before it starts. Check the planning window in Settings." Placement is the
   designer's call. The free-time tap hint (`outsideHours`) may still fire under it; accepted.

Tests (Swift Testing, dates from `Calendar.current`):
- `windowProblem`: 420/1320 nil; 600/600 `.endNotAfterStart`; 900/600 `.endNotAfterStart`;
  0/1440 nil; -1/600 and 420/1441 `.outOfRange`.
- `window(for:)` with 900/600 is empty and `gaps(...)` over it is `[]` (pins the safe degradation).
- `window(for:)` with 420/1440 on a spring-forward and a fall-back day ends at the next midnight.
- If owner question 2 is accepted: the Settings binding's minute mapping is extracted as a pure
  `SettingsWindow.storedEndMinute(hour:minute:)` (0:00 -> 1440) and tested.
- Backup: the existing tests, unchanged.

## Decision 3: sticky warnings

1. `PlanBanner` gets `var isSticky: Bool { isWarning && !isAdvisory }`.
2. `lifetime` becomes `TimeInterval?`: nil when sticky, otherwise today's 6 / 4 / 2.6 (the 7 s
   warning value only remains for advisory warnings, which keep a timer). It stays the single
   source of timing. The timer task (`TodayView.swift:366-371`) returns early on nil.
3. `PlanBannerView`: the trailing xmark shows when `voiceOverRunning || banner.isSticky`, labelled
   "Dismiss" (the seam named in `docs/ui-spec-today-chrome.md` 4.4). `bodyTap` becomes: `.action`
   if there is an action; `.nothing` if `undo != nil || isSticky`; else `.dismiss`. So no sticky
   banner is dropped by a stray tap.
4. `keepingUndo` widens: an advisory banner yields when `current.undo != nil || current.isSticky`.
   Without this, a mis-tap hint replaces an unread failure that carries no Undo. The VoiceOver
   speak-the-dropped-text behaviour (`TodayView.swift:985-991`) already covers the yield.
5. VoiceOver: unchanged mechanism, once per banner id. A sticky banner does not re-announce when the
   inbox tray shows its copy.
6. What is sticky. Every warning that reports failed or lost work:
   - error text from `perform`, `place`, `returnToInbox`, `clearDay` (`show(..., warning: true)`);
   - "Day cleared, N lost / could not be returned" (`DayPlanner.swift:145-147`);
   - stamp results with rows lost or failed (`:209`), with their Undo;
   - Fill day "Placed N, but M couldn't be saved" (`:263`);
   - Undo outcomes with `isWarning` (`:396-400`), and the failed-Undo retry banner (`TodayView.swift:1015`).

   Not sticky (advisory): `tapHint`, `added`, and two planner warnings that report no loss and need
   no action, "Nothing fits in the time you have left" (`DayPlanner.swift:266-269`) and the
   day-has-passed refusal (`:182`). For those two, `PlanMessage` gains `var isAdvisory = false`,
   set true at those two sites. Banners are built from a `PlanMessage` at four separate places in
   `TodayView`, and **each must pass `isAdvisory` through** or the flag is silently dropped and those
   lines turn sticky: `fillDay` (`:1083`, carries "Nothing fits"), `stampBanner` (`:1021-1027`,
   carries day-has-passed), `show`/`showPlan` (`:945`, `:1110`), and `undoBanner` (`:1011`).
   Owner question 3.

Success banners keep 2.6, 4 and 6 seconds.

## Decision 4: setup errors and seeding

### `noCalendarAvailable` alert

1. `CalendarService` gains `private(set) var setupProblem: SetupProblem?` with
   `enum SetupProblem: Equatable { case noCalendarAvailable }`. `ensureBlockeyCalendar()` sets it
   immediately before throwing, and clears it on success. A `func acknowledgeSetupProblem()` clears it.
2. `TodayView` presents an alert bound to `calendars.setupProblem != nil`, with **Open Settings** and
   **OK** (both acknowledge). This catches every path, including the three that swallow the error,
   without changing `DayPlanner` or `NewBlockSheet`. Those keep their own inline result (the row
   goes to the inbox; the sheet says it could not save), which stays correct.
3. While another sheet is up the alert waits for it to close (SwiftUI cannot stack it over a sheet).
   Accepted: the sheet's own message covers the moment.
4. The current error text is kept as the alert message; it is accurate.

### "Access granted but no calendar" empty state

1. `CalendarService` gains a read that is not `contents`:
   ```swift
   enum CalendarAvailability: Equatable { case ready, noCalendars, allHidden }
   func availability(ignoring hidden: Set<String>) -> CalendarAvailability
   ```
   It counts `selectableCalendars()` (every event calendar except Blockey's own, so a Blockey calendar
   that exists does not mask the state). Zero is `.noCalendars` (fix is in iOS Settings);
   non-zero but every one hidden in Blockey's Settings is `.allHidden` (fix is Blockey's Settings).
   The counting rule is a pure static over `(calendarIDs, hidden)` so it is tested without EventKit.
2. A fresh install with no Blockey calendar yet is `.ready`. Never key this state on the Blockey
   calendar.
3. `TodayView` reads it in `reload()` into `@State` and shows its own empty state above the timeline.
   The timeline still works: blocks can be added. If the first write creates the Blockey calendar in
   a local source, `.noCalendars` stays true (Blockey's calendar is excluded), which is honest: there
   are still no meetings to plan around.

### Starter templates before the first frame

Options: (a) explicit `ModelContainer` in `BlockeyApp.init`, seed, then hand it to the scene
(chosen); (b) the modifier's `onSetup` callback, whose timing relative to the first frame is not
documented; (c) keep `.task` and hide the template button until the query lands, a cosmetic patch.

1. `BlockeyApp.init` builds the container with **the default configuration and the exact same six
   model types** as today, calls `StarterData.seedIfNeeded(context: container.mainContext)`, then
   `try? container.mainContext.save()`, and the scene uses `.modelContainer(container)`.
   **Landmine:** any non-default `ModelConfiguration` (name, URL, group) points at a new empty
   store, and every existing user would appear to lose their tasks and templates. Same types, no
   configuration argument.
2. No `try!`. If the container cannot be created, the scene shows a plain error view ("Blockey
   couldn't open its saved data") instead of `RootView`. Nothing is deleted. Owner question 5.
3. `StarterData.seedIfNeeded` takes `defaults: UserDefaults = .standard` so it is tested on an
   in-memory container. The `TodayView` `.task` call (`:318`) is removed; `DemoScenario.apply` runs
   later in the same `.task`, so its order relative to seeding is unchanged.
4. Seeding now happens for every fresh install before access is answered, so
   `hasSeededStarterTemplates` is true on a fresh install. `docs/ui-spec-onboarding.md` section 5
   already forbids it as the "existing user" signal. E10 must keep that test.
5. Tests are app-hosted, so `scripts/test.sh` will seed the simulator's default store once. Harmless
   (simulator only, flag-guarded), noted so nobody is surprised.

## Decision 5: E8 and E10 ownership

- **E8 owns** the `RootView` switch and `RootScreen`, `Access.writeOnly`, the three blocked screens,
  their copy and buttons, and the restyled `PermissionPrompt(.asking)`, which stays as the fallback
  (`ui-spec-onboarding.md` flow step 6).
- **E10 owns** only the `.undetermined` branch: `WelcomeView`, `hasSeenWelcome`, and slide 4 calling
  `calendars.requestAccess()`. It adds `.welcome` to `RootScreen` and a `hasSeenWelcome` parameter to
  `RootScreen.screen`. After the system alert, whatever access results routes through E8's screens
  with no E10 code. E10 builds on E8's `RootView`, as the plan orders.

## Consequences

- Easy: every access state has one screen and one tested mapping; a new state is one case.
- Easy: "why is my day empty" now has three distinct answers (no access, no calendars, window
  inverted) instead of one silent empty timeline.
- Hard: Add Only users get nothing until they change Settings. That is the price of never writing a
  block Blockey cannot find again.
- Hard: sticky banners stay until dismissed; a burst of failures leaves the latest one up, and only
  one banner exists at a time, so an earlier sticky warning is replaced by a later real action's
  banner. Accepted, as today.
- Cannot undo: once seeding runs in `init`, every install that launches this build has the starter
  templates, whatever it does next. (Deleting them is the user's normal path.)
- Escape hatches: write-only can be revisited later by an EventKitUI-based add flow (no access
  needed), without touching the token model. The clamp is one function; supporting overnight
  windows later means widening `windowProblem` and `window(for:)` together. Seeding can move back
  into `.task` by deleting three lines in `init`.

## Device checks (cannot be verified on the simulator or against the real Mac Calendar)

Never run EventKit against the real Mac Calendar. These need the owner's iPhone.

- D1. With status `.writeOnly`, does `requestFullAccessToEvents()` show an upgrade prompt? (Informs a
  possible later "Allow Full Access" button; E8 does not depend on it.)
- D2. The exact path and option names `openSettingsURLString` lands on under the owner's iOS
  version, and whether an app that declares only the full-access usage key offers "Add Events Only"
  at all. If it never does, the write-only screen is a safety net, which is still correct.
- D3. After changing Add Only to Full Access in Settings and returning, does the app see real
  calendars (is it relaunched, or is `store.reset()` needed)?
- D4. Whether a phone with every calendar account off still has a local source that
  `ensureBlockeyCalendar()` can use (that is, how often `noCalendarAvailable` really fires).

Simulator states come from seeding and launch arguments only: denied via `simctl privacy revoke`;
write-only, restricted, `noCalendars` and `setupProblem` via a `DemoScenario` override compiled under
`#if DEBUG && targetEnvironment(simulator)`, which sets the observed value without touching any store.
The access override must live **inside `refreshAccessStatus()`**, taking precedence over
`Access.from(EKEventStore.authorizationStatus(for:))`: `RootView` re-runs that function on every
`scenePhase == .active`, so a one-shot assignment at launch would be overwritten on the first
foreground.

## Build order

1. `backend-engineer`: `Access.writeOnly` and `Access.from(_:)` with tests for every status;
   `RootScreen.screen(for:)` with tests. Can start now.
2. `backend-engineer`: `DaySchedule.windowProblem` with the tests above; `Backup.validated()` calls
   it; `BackupV2Tests` unchanged and green.
3. `backend-engineer`: `PlanBanner.isSticky`, `lifetime: TimeInterval?`, widened `keepingUndo`,
   `PlanMessage.isAdvisory` at the two sites, with tests (each sticky source listed in Decision 3,
   each advisory one, the yield to a sticky banner without Undo). Existing tests touched on purpose,
   not weakened: `TodayFirstViewRulesTests.advisoryShowsOtherwise` (`:75-81`) stays green (its
   "plain" banner is not sticky) but its name no longer states the whole rule, so rename it and add
   the sticky case beside it; `PlanCopyTests:100` compares two `lifetime`s and still compiles as
   `TimeInterval?`. `RootView.swift:17` (`case .denied, .restricted`) is the only exhaustive switch
   on `Access`; adding `.writeOnly` in step 1 breaks it, so step 1 adds `.writeOnly` to that same
   `case` line (today's blocked screen) to keep the build green until step 5 replaces the switch.
4. `backend-engineer`: `SetupProblem` set and cleared in `ensureBlockeyCalendar`, the pure
   availability rule with tests, `StarterData.seedIfNeeded(defaults:)` with an in-memory test.
5. `frontend-engineer`: `RootView` on `RootScreen`, the restyled prompt and three blocked screens
   with `PermissionCopy`, the `scenePhase` reset hedge. `designer` signs off copy.
6. `frontend-engineer`: banner xmark and body tap, timer early return, `isAdvisory` passed through
   at the four `TodayView` banner sites named in Decision 3; noCalendar alert;
   availability and window empty states on Today; Settings footer warning (and the 00:00 mapping if
   question 2 is accepted).
7. `frontend-engineer`: explicit container in `BlockeyApp.init`, error view, remove the `.task` seed.
   Verify on a fresh simulator install that the first frame already has "Add my Workday".
8. `frontend-engineer`: `DemoScenario` overrides for the simulator states; screenshots.
9. `qa-engineer` reviews; owner runs D1 to D4 on the phone at the E8 checkpoint.

## Open questions for the owner

1. Write-only copy. The plan says "can save blocks but can't see your meetings". Under this ADR
   Blockey saves nothing with Add Only. **Recommend** copy that says it can see neither your meetings
   nor your blocks, and asks for Full Access.
2. Midnight. **Recommend** "Day ends 00:00" means midnight (stored 1440), and windows that cross
   midnight stay unsupported this sprint, with the inverted-window message explaining it.
3. "Nothing fits in the time you have left" and "This day has passed" are warnings today.
   **Recommend** they keep a timer (advisory), since nothing was lost and nothing needs doing.
4. Empty state when every calendar is hidden in Blockey's own Settings. **Recommend** yes, as the
   `.allHidden` case: same function, one extra line of copy, and it explains an otherwise silent
   empty day.
5. If the data store cannot be opened at launch. **Recommend** a plain error screen rather than a
   crash; nothing is deleted either way.

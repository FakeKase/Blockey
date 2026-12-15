# UI spec: welcome slides (E10, issue #27)

Date: 2026-12-14
Author: `designer` agent (spec only, no code changed)
Status: draft for owner review. Build goes to `frontend-engineer` after E8 (#18) and E1 (#11, landed) per `docs/sprint-2-plan.md` E10.
Builds on: `docs/design-tokens.md` (roles, spacing, radii, state recipes), `docs/ui-spec-today-first.md` (the bar's real words), `Views/DesignSystem/PrimaryButtonStyle.swift`.

Owner decisions (2026-12-14): 3 to 4 swipeable welcome screens before Today, ending at the calendar-permission request. Not a guided day, not contextual tips. English now, short and translatable later (Thai university students on TestFlight): no puns, no idioms.

## 0. What the code does today (verified 2026-12-14)

| Claim | Evidence |
|---|---|
| First launch has no explanation. `RootView` switches on `calendars.access`: `.undetermined` shows `PermissionPrompt(.asking)` ("Blockey plans around your real day", body, a `Continue` button that calls `requestAccess()`); `.denied` and `.restricted` show `PermissionPrompt(.blocked)` with Open Settings. | `RootView.swift:10-19, 28-78` |
| `CalendarService.access` is resolved synchronously in `init()`, so the first frame of `RootView` already knows whether permission is decided. | `CalendarService.swift:64-65` |
| `.writeOnly` still maps to `.denied`. E8 has not landed (the old `PermissionPrompt` still uses `.title2`, `.callout` and a fixed 52 pt symbol tinted with the Deep category spine). | `CalendarService.swift:82`, `RootView.swift:40-50` |
| Template seeding happens in `TodayView`'s `.task`, so only after access is granted. E8 moves it before the first frame. Do not use it as the "existing user" signal (section 5). | `TodayView.swift:303-304`, sprint plan E8 |
| The sample Workday card shows when `hasSeededTemplates && !hasSeenStarterNote && armedTask == nil && !isPastDay` and a template named "Workday" exists. It says `We added a sample Workday for Mon–Fri.` / `Add it to a day with one tap. Change it any time.` with `Keep` and `Edit`. The sprint plan cites line 700; the card is at 698 and the gate at 200. | `TodayView.swift:198-203, 698-726` |
| `hasSeenStarterTemplatesNote`, `hasSeededStarterTemplates` and `hasSeededStreakHistory` are deliberately not in the backup. | `Backup.swift:54-61`, `BlockeyApp.swift:35-44` |
| The system alert text (Info.plist `NSCalendarsFullAccessUsageDescription`) is: `Blockey reads your meetings so it can plan around them, and writes your time blocks to a Blockey calendar.` | `project.pbxproj:267,299` |
| Settings has no About or Help section. Last sections: "Blocks are saved to", then Backup. | `SettingsView.swift:123-152` |
| `scripts/run.sh` and `scripts/demo.sh` uninstall, install, then `simctl privacy grant calendar` before launch. A simulator screenshot therefore never reaches a first-run state today. | `scripts/run.sh:9-12`, `scripts/demo.sh:8-11` |
| Reduce Motion is read with `@Environment(\.accessibilityReduceMotion)` in `TodayView` and the composer. No view animates unconditionally. | grep |

## 1. Flow

1. Fresh install, calendar access undetermined, welcome not yet seen: `RootView` shows `WelcomeView` instead of `PermissionPrompt(.asking)`.
2. Slides 1 to 3: swipe left, or tap `Continue`. `Skip` (top trailing) jumps to slide 4. There is no Back button; swiping right goes back.
3. Slide 4: the button `Allow calendar access` sets `hasSeenWelcome = true` and calls `calendars.requestAccess()`. The system alert appears over the slide.
4. Allow: `access` becomes `.granted`, `RootView` swaps to `TodayView`. No custom transition.
5. Don't Allow: `access` becomes `.denied`, `RootView` swaps to the E8 blocked screen. E8 owns that screen, its copy and its Open Settings button. Nothing in this spec changes it.
6. App killed while the system alert is up: next launch has the flag set and access still undetermined, so `PermissionPrompt(.asking)` (E8's version) shows. It is the fallback, and the slides do not repeat.
7. App killed on slides 1 to 3: next launch starts again at slide 1 (the flag is only set on step 3).

Fewest taps for a new user: 4 (`Continue` three times, then `Allow calendar access`), or 2 with `Skip`. Skip never bypasses the permission step because without access there is no Today (`RootView` gates on it), and the last slide is where the permission is explained.

`PermissionPrompt(.asking)` is no longer the first-run screen but stays as the fallback above. E8 should restyle it, not delete it.

## 2. Slides

Four pages. Every headline is at most 5 words, every body is one sentence of at most 70 characters in English (Thai runs longer, so each body has room for 3 lines). Product words match the app: "block", "meetings", "template", "calendar". No inbox (the Today-first spec moved it behind a toolbar icon; a new user does not need it yet). No emoji anywhere.

| # | Goal | Headline | Body | Button |
|---|---|---|---|---|
| 1 | Define a block | `Plan your day in blocks` | `A block is time you set aside for one task.` | `Continue` |
| 2 | Fixed events win | `Meetings stay fixed` | `Blockey finds the free time around them.` | `Continue` |
| 3 | Templates | `Reuse a day you like` | `A template is a saved set of blocks. Add it to any day.` | `Continue` |
| 4 | Ask for access | `Connect your calendar` | `Blockey reads your meetings and saves your blocks to its own calendar.` | `Allow calendar access` |

Notes on the copy:

- Slide 4 body is a shorter paraphrase of the system alert text above. It must not promise anything the alert does not (no privacy claims, no "never shared"; none is verified). If the Info.plist string changes, re-read this body.
- Slide 4 button repeats the verb of what happens next. While the request is pending the label is `Requesting…` and the button is disabled (same behaviour as today's `Continue`).
- Slide 3 does not name "Add my Workday" or the sample. See section 6.
- One sentence per slide, by owner decision. No second "how to" line.

All strings live in one Foundation-only `WelcomeCopy` enum (like `PlanCopy`), so a translation pass has one file to touch. A test pins: no em dash, each body at most 70 characters, each headline at most 5 words.

## 3. Layout and components

Uses the existing system only. No new type role, no new colour, no new spacing value.

Page structure (one full-screen view, `canvas` background):

```
[ Skip ]                                  top bar, 44 pt min, trailing, pageMargin
        artwork   (flexible height)       decorative
        Headline  (stateTitle, centred)
        Body      (paragraph, centred)
        o o o o   page indicator
[      Continue      ]                    PrimaryButtonStyle, .controlSize(.large), full width
```

| Element | Spec |
|---|---|
| Pages | `TabView` with `.tabViewStyle(.page(indexDisplayMode: .never))`, `selection` bound to an `Int`. Each page content sits in a `ScrollView` so nothing clips at large text sizes. |
| Headline | `TypeRole.stateTitle` (`.title3` semibold, not rounded), `inkPrimary`, centred, `.accessibilityAddTraits(.isHeader)`. |
| Body | `TypeRole.paragraph` (`.subheadline`, `inkSecondary`), centred. Max line width about 320 pt so lines stay short on wide phones. |
| Spacing | `pageMargin` 16 on the sides. Artwork to headline 24. Headline to body 8. Body to dots 24. Dots to button 24. Bottom: 16 above the home indicator. Scale values only (4/8/12/16/24/32). |
| Primary button | `.buttonStyle(.primary)` and `.controlSize(.large)`, full width, pinned with `safeAreaInset(edge: .bottom)` so it never scrolls away at large sizes. Capsule, as the style draws it. Label role is whatever the style gives (do not restyle). |
| Skip | Plain text button, `control` role, `inkPrimary`, minimum 44 x 44, top trailing. Visible on slides 1 to 3. On slide 4 it is hidden but keeps its space (`opacity(0)`, `accessibilityHidden(true)`, `allowsHitTesting(false)`) so the layout does not jump. No chevron: a plain trailing "Skip" is the platform convention, and it is a deliberate exception to the "text-only button needs a shape" note in the token doc (4.4), because its position and word carry the meaning. |
| Page indicator | Our own row of dots, not the system one. The system dots are tinted white and grey and are unreliable on the warm `canvas`. Dot 8 pt, 8 pt gap. Current page: filled `inkPrimary`. Others: `inkTertiary` ring, 1.5 pt (`stroke.emphasis`), no fill. Filled versus ring, so state is never colour alone. `inkTertiary` on `canvas` is 3.6 light and 3.8 dark (design-tokens section 5, non-text, target 3). The row is one VoiceOver element (section 8). |
| Back | None. Swipe right. One fewer control. |

### 3.1 Artwork

Decorative, so `accessibilityHidden(true)`: the headline and body carry every meaning. Built from SwiftUI shapes and SF Symbols only. No bitmap, no emoji, no third-party asset, no animation.

One shared building block, `MiniTimeline`: a card (`raised` fill, 1 pt `hairline` stroke, `radius.card` 12) about 240 wide, containing 3 horizontal `hairline` hour rules and `MiniChip`s positioned by minute. A `MiniChip` mirrors the real chip recipe from `TimelineCanvas`: `radius.chip` 8, fill `style.fill`, 1 pt `style.border`, a 4 pt `style.spine` bar on the leading edge. Styles come from `catalog.style(slug)` (the measured palette in `CategoryCatalogProvider`, which already wraps `RootView`), not from `BlockCategory.tint`, whose Deep Work blue is the old accent. Chips carry no text: tiny text does not translate and would add contrast pairs nobody measured. They carry no emoji.

| Slide | Artwork | Real colours used |
|---|---|---|
| 1 | One `MiniTimeline` with three blocks of different lengths stacked in time order, with small gaps between them. | `deep`, `admin`, `rest` (the three categories of the sample Workday, so the user meets the same colours on Today) |
| 2 | The same `MiniTimeline` with one meeting chip in the middle: `meetingFill`, dashed 1 pt `meetingEdge` (the app's meeting look, no spine), plus two blocks and one free gap above and below. The gap is the armed-slot recipe: `accentWash` fill, dashed `stroke.emphasis` `accent` edge, a centred `plus` symbol in `inkPrimary`. | `deep`, `personal`, meeting tokens |
| 3 | Three small rows in a card (each a spine plus a rounded bar, no text), then an `arrow.down` symbol in `inkTertiary`, then a `MiniTimeline` holding the same three colours as chips. Reads as "set of blocks goes onto a day". | `deep`, `admin`, `rest` |
| 4 | `calendar.day.timeline.left` (the symbol the current prompt already uses) in `inkPrimary` at a scaled size (`@ScaledMetric`, base 56), centred on a `controlFill` circle about 128 across. | none |

Light and dark: every colour resolves through `ColorRole` or the catalog's dynamic styles, so no view branches on the colour scheme. Text pairs used (headline and body on `canvas`) are already measured in design-tokens section 5. The artwork contains no text, so it adds no pair. A chip's fill against the `raised` card is the same fill-on-surface case the palette doc measured for the timeline; this spec does not recompute it. Dark uses `raised` `#2C2C2E` rather than `canvas` `#1C1C1E`, a surface a little lighter than the one the palette was measured on, which only raises fill contrast; unverified by script, check on the phone.

Dynamic Type: artwork height is a `@ScaledMetric` capped to 240 pt. At accessibility sizes (`dynamicTypeSize.isAccessibilitySize`) the artwork is not drawn: it is decorative and the room goes to the text.

## 4. States

| State | What shows |
|---|---|
| Default, slides 1 to 3 | Skip visible, button `Continue`, dots with the current one filled. |
| Slide 4, default | Skip hidden (space kept), button `Allow calendar access`. |
| Slide 4, requesting | Button label `Requesting…`, disabled (accent at 40 percent, as `PrimaryButtonStyle` draws it). Swipe back stays possible. |
| Slide 4, system alert up | Nothing changes behind it. |
| Granted | `RootView` shows Today. |
| Denied, restricted, or write-only | E8's screen. Not designed here. |
| Loading, empty, error | Not applicable. Nothing is fetched, nothing can fail on these pages. `requestAccess()` failure is already stored in `calendars.lastError` and ends in a `.denied` or `.undetermined` state; if it stays `.undetermined`, the button re-enables and the user can tap again. |
| Replay (section 7) | Three pages, last button `Done`, no permission call. |

## 5. Show once, and existing users

### 5.1 The rule

One new key: `SettingsKey.hasSeenWelcome = "hasSeenWelcome"` (`@AppStorage`, default false). One pure function, `WelcomePolicy.shouldShow(hasSeenWelcome: Bool, access: CalendarService.Access) -> Bool`, returning `!hasSeenWelcome && access == .undetermined`. `RootView` calls it. `RootView` then picks `WelcomeView`, `PermissionPrompt(.asking)`, `TodayView`, or the blocked screen.

The flag is written when the user taps the last button (step 3 of the flow). Skip does not write it, because Skip lands on slide 4.

### 5.2 Why the signal is the authorization status, and not the seeding flag

Every person who ever used Blockey on a given install has answered the calendar prompt, because without an answer `RootView` shows nothing else. So "access is no longer undetermined" is true for every existing user who updates, with no migration and no dependence on what E8 does to seeding.

The tempting alternative, `hasSeededStarterTemplates`, is wrong: today it is set in `TodayView`'s `.task` (after grant), but E8 is specified to seed before the first frame, which would set it for every fresh install too and hide the slides from everyone. If a builder adds it as an `OR`, it fails open: new users never see the slides and no test catches it unless one pins "fresh defaults, seeding flag already true, access undetermined, show". Do not use it. Pin that exact case in the tests anyway.

### 5.3 Edge cases

| Case | Result | Why |
|---|---|---|
| Existing TestFlight or sideloaded user updates | No slides | Access is granted or denied already. |
| Existing user who installed but never answered the prompt | Slides show once | Correct: they have not seen the app yet. |
| Delete and reinstall | Slides show | Deleting resets both `UserDefaults` and the calendar permission. The starter card shows again too. |
| Weekly re-sign (free account, reinstall over the top) | No slides | Defaults and permission survive an over-the-top install. |
| Restore from backup | No effect | Restore is in Settings, so the slides are long gone. Do not add the flag to `BlockeyBackup.Settings`: it is a one-time flag, same reasoning as `Backup.swift:54-61`. A restore cannot change `access`. |
| Blockey calendar already in iCloud (new phone, same Apple ID) | Slides show | Correct, new install. It cannot be used as a signal anyway: reading it needs the permission that has not been asked for. |
| iOS "Reset Location & Privacy" on a phone that finished the slides | No slides, `PermissionPrompt(.asking)` | Flag is set. Rare, and the fallback screen still asks. |
| Same reset on a pre-update user who never saw the slides | Slides show once | Harmless. |
| `.writeOnly` (Add Only) granted before the update | No slides | Not undetermined. E8 handles the state. |

### 5.4 Simulator and testing

All existing scripts grant calendar access before launch, so with this rule the slides never show in a script screenshot. Add a launch argument `-blockeyWelcome`, handled in `DemoScenario` and compiled only under `#if DEBUG && targetEnvironment(simulator)`, which makes `RootView` show `WelcomeView` regardless of the flag and the access status. The last button then runs the normal path (setting the flag and calling `requestAccess()`, which returns at once when access is already granted). `run.sh` and `demo.sh` pass it through when `BLOCKEY_WELCOME` is set. A real undetermined state in the simulator needs `xcrun simctl privacy "$SIM_NAME" reset calendar "$BUNDLE_ID"`, a simulator command that never touches the Mac's Calendar.

## 6. How it relates to the sample Workday card

The slides teach concepts. The card is a concrete offer on the Today screen. They do not share nouns.

| | Slides | Starter card (`TodayView.swift:698`) |
|---|---|---|
| Says | What a block is, that meetings stay fixed, what a template is. | `We added a sample Workday for Mon–Fri.` and how to use it. |
| Names | "block", "meetings", "template" | "sample Workday", "Mon–Fri", `Keep`, `Edit` |
| Never says | "Workday", weekdays, "sample", "Add my Workday", "inbox" | what a template is |
| When | Once, before Today, only for new installs | On Today, until answered, only while the Workday template exists |

Resulting first-run order: slide 3 ("A template is a saved set of blocks") then Today, where the card says a template named Workday exists and the bar offers `Add my Workday`. The slide never promises the Workday, so a user who edited or deleted starter data is not contradicted. If the card copy changes, slide 3 needs no change.

The card's gating is unchanged: it still depends on seeding and `hasSeenStarterNote`, not on the welcome flag. A replay of the slides does not bring the card back.

## 7. Replay from Settings

A new section near the bottom of `SettingsView`, after "Blocks are saved to" and before Backup:

```
Section {
    Button  "Show the welcome slides"     (label with systemImage "questionmark.circle")
} header: { Text("Help") }
```

No footer. Tapping presents `WelcomeView(mode: .replay)` as a `.fullScreenCover` over Settings. Replay differs from first run in two ways: three pages only (no permission slide, since access is already decided), and the last button reads `Done` and dismisses the cover. `Skip` on replay closes it directly instead of jumping. Replay never writes or clears `hasSeenWelcome`. The dots then read `Page 1 of 3`.

## 8. Accessibility

- **VoiceOver, per page.** Each page is one container: headline (header trait) then body, in that order. The container carries `accessibilityValue("Page 2 of 4")`, so the position is read after the text. Artwork is hidden.
- **Dots.** The custom row is one element: label `Page 2 of 4`, adjustable, increment goes to the next page and decrement to the previous one, so a VoiceOver user can page without the swipe gesture. Because the system indicator is hidden (`.never`), the system "page x of y" is not provided and we must supply it. Unverified: I could not run VoiceOver. The engineer must confirm on a device that the position is announced once, not twice (once from the page value, once from the dots), and drop one if it is.
- **Skip:** label `Skip`, hint `Goes to the last page`. Hidden from VoiceOver on slide 4.
- **Continue:** label `Continue`, hint `Shows the next page`. **Allow calendar access:** hint `Opens the calendar permission request`.
- **Focus:** when the page changes, VoiceOver focus goes to that page's headline (`@AccessibilityFocusState`). Without it, focus stays on the button and the new page is not read.
- **Dynamic Type:** everything scales to the largest accessibility size. Each page's content is in a `ScrollView`; the primary button and the dots are outside it, so they never move off screen. The button label wraps to as many lines as it needs, 44 pt minimum. Artwork is dropped at accessibility sizes (section 3.1). The canvas cap in the token doc applies to the timeline only, not here.
- **Reduce Motion:** the only motion is the page swipe (user driven, so allowed) and the programmatic page changes from `Continue` and `Skip`. When Reduce Motion is on those changes set the selection with no animation; otherwise `.easeInOut(duration: 0.25)`. No other animation exists, so nothing else needs gating.
- **Contrast and targets:** all pairs are existing `ColorRole` pairs. Skip, dots (as an element) and the button are at least 44 pt. State is never colour alone (ring versus filled dot).
- **Bold Text / Increase Contrast:** no custom handling; the roles are system text styles.

## 9. Impact (M)

| File | Change |
|---|---|
| `Blockey/BlockeyApp.swift` | Add `SettingsKey.hasSeenWelcome` with a comment that it is a one-time flag, not backed up. |
| `Blockey/Models/WelcomePolicy.swift` (new, Foundation only) | `shouldShow`, and `WelcomeCopy` strings. Architect to confirm the folder; it is not `Scheduling/`. |
| `Blockey/Views/Welcome/WelcomeView.swift`, `WelcomeArtwork.swift` (new) | The pager, controls, dots, `MiniTimeline`, `MiniChip`. Auto-included by the synchronised folder group; do not edit `project.pbxproj`. |
| `Blockey/Views/RootView.swift` | One new branch in the `.undetermined` case. E8 is rewriting this file, so build E10 on top of E8, as the plan orders. |
| `Blockey/Views/SettingsView.swift` | The Help section and cover. |
| `Blockey/Models/DemoScenario.swift`, `scripts/run.sh`, `scripts/demo.sh` | `-blockeyWelcome` and `BLOCKEY_WELCOME` (section 5.4). |
| `Calendar/`, `Scheduling/`, `Planning/`, SwiftData, backup | No change. No `EKEvent` outside `Calendar/`. |

Tests (Swift Testing): `WelcomePolicy` truth table (fresh and undetermined shows; flag set hides; granted, denied, restricted all hide; the seeding-flag-true-but-undetermined case shows); `WelcomeCopy` limits and no em dash. No view tests exist, so the views are checked by simulator run with `-blockeyWelcome` and then by the owner on a fresh install.

## 10. What I could not verify

- Nothing was seen on a screen. Layout, the artwork's proportions and the dots are reasoned from code and the token doc.
- VoiceOver page announcement and the custom adjustable dots (section 8).
- Whether `ScrollView` inside a page-style `TabView` fights the horizontal swipe. Expected to be fine (different axes); try it at an accessibility size.
- The simulator cannot render emoji, so none are used; the artwork is therefore the same on the phone and in the simulator.
- Contrast of chip fills on the `raised` card in dark (section 3.1).
- iOS behaviour after "Reset Location & Privacy" is from knowledge, not tested.
- E8's final shape. This spec assumes `RootView` still switches on `calendars.access` and E8 owns the denied, restricted and write-only screens.

## 11. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | `Skip` jumps to slide 4, or leaves the slides? | Jump to slide 4. Skip cannot bypass the permission, and a user who skips still meets one explanation of why access is needed. The cost is that Skip does not end the slides in one tap. |
| Q2 | Four slides or three? If three, drop which? | Four. Slide 3 (templates) is where a TestFlight friend is most lost on Today. If you want three, cut slide 3 and let the starter card carry templates; do not merge slide 2 into slide 1, because "meetings stay fixed" is the product's headline rule. |
| Q3 | Existing user detection: authorization status alone? | Yes (section 5.2). One consequence to accept: someone who installed earlier and never answered the prompt sees the slides. |
| Q4 | Headline size. `stateTitle` is 20 pt (`.title3`). Enough for a hero line? | Keep it. A new bigger role would break the "no new roles" rule of the token doc. Judge on the phone. If too small, the fix is one role for the whole app, not a local size. |
| Q5 | Replay: three pages with `Done`, or all four? | Three. The fourth page asks for something already decided. |
| Q6 | Slide 4 button: `Allow calendar access` or `Continue`? | `Allow calendar access`. It says what happens, and the system alert follows immediately. `Continue` would repeat today's label, which hides the next step. |
| Q7 | Custom dots or the system page indicator? | Custom. The system dots are not styleable to the ink palette and cannot be given our VoiceOver value. Check the announcement on the device. |
| Q8 | Drop the artwork at accessibility sizes? | Yes. It is decorative; the text needs the room. |
| Q9 | Show the slides on the owner's own phone after the update? | No: access is already granted, so they never show. Use Settings, Help, `Show the welcome slides`, to review the build on your phone. |

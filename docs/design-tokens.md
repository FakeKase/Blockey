# Design tokens and scales

Status: designer deliverable for redesign Story 1 (#11). Input to `Views/DesignSystem/` (frontend-engineer task) and to the contrast test (qa-engineer task). No app code is changed by this document.

Written 2026-11-14 against branch `sprint-1`. Sources: `docs/redesign-epic-plan.md` (story 1, section 2), `docs/design-review.md` (S6, S7, M9, M10, section 5), `docs/category-palette.md` (category records, not redone here), and a grep of `Blockey/Views/` for every `.padding(`, `spacing:`, `cornerRadius`, `RoundedRectangle`, `.font(`, `Color(`, `.opacity(` and `.background(`.

Owner answers: none given, so the epic recommendations stand. Q1: dark mode is first-class and follows the system setting. Q2: the chrome accent is ink (near-black light, near-white dark). Q3: rounded design for the day title and for times only; everything else is standard SF.

## 0. Decisions in one screen

- **Canvas and meeting fill are published unchanged** from `docs/category-palette.md` section 1 (`#FAF8F5` / `#1C1C1E`, `#EEECE9` / `#2A2A2C`). Every category measurement therefore still holds. `ColorSurfaces.assumedPendingStory1` is now the published declaration `ColorSurfaces.published`, with the same bytes.
- **Two zones inside the timeline, chosen so the palette's measured surface is always the worst case.** In light, the planning window is lifted to white and the outside stays canvas. In dark, the planning window is the canvas and the outside is dimmed darker. Blocks never sit on anything harder to read than what the palette was measured against.
- **Ink is the accent.** Accent = `inkPrimary`. Button label on it = `onAccent` (= canvas). The current `AccentColor` asset is not "default SwiftUI blue" but a custom blue (light 0.29/0.40/0.87, about `#4A66DE`) that is within a few bytes of the Blue category spine `#4664DC`. So accent and a category colour are almost the same colour today; ink removes that.
- **Text on a category fill is ink**, so `onFill` changes from `#000000` / `#FFFFFF` to `inkPrimary` (open decision D1; measured below).
- **Thirteen type roles** (section 1) replace ten text styles in use; after mapping, text uses six styles (plus `.title2` for glyphs). Times and the day title are rounded; nothing else is.
- **Spacing 4 / 8 / 12 / 16 / 24 / 32, one 16pt page margin. Radii 8 / 12 / 16 / capsule** (this departs from the epic's 10 / 14, see D2).
- **Tie-break rule for the mapping tables: round a tie up.** Never shrink a tap target or a gap to land on the scale.
- **Story 1's build adds tokens and changes no view** (epic task list). The mapping tables below are what Stories 3, 6, 7 and 8 apply in the files each owns; section 8 gives the owner of each file.

## 1. Type roles

All roles are SF text styles, so Dynamic Type works with no extra code. No role uses a fixed point size. Weights are the weight added on top of the style's default.

| Role | Text style | Weight | Design | Other | Use |
|---|---|---|---|---|---|
| `dayTitle` | `.title3` | semibold | **rounded** | none | Day title on Today |
| `stateTitle` | `.title3` | semibold | default | none | Full-screen state titles (permission, empty app) |
| `screenTitle` | `.headline` | default (semibold) | default | none | Sheet headings, empty-state titles, large button labels |
| `rowTitle` | `.body` | regular | default | none | List and inbox rows, form rows, permission body |
| `chipTitle` | `.subheadline` | semibold | default | none | Timeline chip titles for blocks **and** meetings; compact card headings; the banner Undo word |
| `chipTitleCompact` | `.caption2` | semibold | default | none | Chip title at `titleOnly` density only (see note) |
| `control` | `.subheadline` | medium | default | none | Bar and card button labels, bordered buttons |
| `paragraph` | `.subheadline` | regular | default | secondary ink | Instruction and explanation sentences of one line or more |
| `label` | `.footnote` | medium | default | none | Pills, chips, banner message, streak, status lines |
| `supporting` | `.footnote` | regular | default | secondary ink | Subtitles, meta lines, summary, empty-state body, hints |
| `time` | `.footnote` | regular | **rounded** | `monospacedDigit` | Time and duration strings in rows and sheets |
| `micro` | `.caption2` | regular | **rounded** | `monospacedDigit` | Hour gutter and the time line inside a chip |
| `glyph` | `.title2` | regular | default | none | Emoji and symbol used as an icon, never as text |

Rules:

- `.caption` is retired. Every `.caption` becomes `supporting` or `label` (13pt, up from 12pt).
- `.callout`, `.title`, `.title3` (as a glyph) and `.title2` (as text) leave the vocabulary. After mapping, text uses `.title3`, `.headline`, `.body`, `.subheadline`, `.footnote`, `.caption2`: six styles, down from ten.
- A weight difference alone never separates two roles in the same container. `control` (medium) and `chipTitle` (semibold) never sit in the same row.
- Canvas text and the geometry that holds it (hour height, gutter, chip minimum, now pill) stay capped at `.dynamicTypeSize(...DynamicTypeSize.accessibility1)`. That is a recorded decision (E4, owner-confirmed): a dense time canvas cannot grow without hiding meetings, and every other screen scales fully. The cap is applied once, on the `TimelineCanvas(...)` call in `TodayView` (before the empty-day overlay), so the canvas's own scaled metrics read the capped size; it is not per role and not per chip.
- `chipTitleCompact` exists because `titleOnly` density is a 20pt-minimum chip (`minimumBlockHeight`, `TimelineCanvas.swift:37`) and a 15pt `chipTitle` plus 4pt of vertical padding will not fit. Today that density uses `.caption2` (`:423`, `:494`). Story 3 owns whether `ChipDensity` thresholds move; this table does not decide it.
- Rounded plus tabular figures (`.fontDesign(.rounded)` with `.monospacedDigit()`) has not been rendered by anyone. Check on the device before sign-off (D6).
- Thai text: SF Rounded has no Thai glyphs, so a Thai weekday in `dayTitle` falls back silently to the system Thai face. That is acceptable, and the owner's device is the only place to see it.

### Where each role is used today

Lines are `Blockey/Views/` and are current as of 2026-11-14. "From" is what the code uses now.

| Role | Sites | From |
|---|---|---|
| `dayTitle` | `TodayView.swift:318` | `.headline` |
| `stateTitle` | `RootView.swift:44` | `.title2.weight(.semibold)` |
| `screenTitle` | `TodayView.swift:470,480`; `PlanSheet.swift:256,262,292`; `InboxTray.swift:83,445`; `CategoryArchiveSheet.swift:34,100` | `.headline` |
| `rowTitle` | `CategoriesListView.swift:134`; `CategoryPicker.swift:160`; `PlanSheet.swift:176`; `InboxTray.swift:408`; `CategoryArchiveSheet.swift:78`; `RootView.swift:50` | `.body`; the last is `.callout` |
| `chipTitle` | `TimelineCanvas.swift:428` (block), `:499` (meeting); `PlanBannerView.swift:85`; `TodayView.swift:594` | `.footnote.semibold`; `.caption.medium`; `.subheadline.semibold` x2 |
| `chipTitleCompact` | `TimelineCanvas.swift:423` (block), `:494` (meeting) | `.caption2.semibold`; `.caption2.medium` |
| `control` | `TodayView.swift:385,523,538,541,560,573`; `PlanSheet.swift:281`; `TemplatesView.swift:36` | `.subheadline.medium`; the last is `.subheadline` |
| `paragraph` | `PlanSheet.swift:130`; `CategoryArchiveSheet.swift:41` | `.subheadline` |
| `label` | `PlanBannerView.swift:120`; `PlanSheet.swift:233,246`; `InboxTray.swift:246,269,296,345,386`; `TodayView.swift:340` | `.footnote.medium`; the last three are `.caption.medium` |
| `supporting` | `CategoriesListView.swift:136`; `CategoryPicker.swift:164`; `PlanSheet.swift:150,204,258,264,277,288`; `TodayView.swift:472,482,597`; `InboxTray.swift:90`; `CategoryColorSection.swift:27,155`; `CategoryEditor.swift:150`; and the `.caption` sites `PlanSheet.swift:178`, `SettingsView.swift:145`, `TemplatesView.swift:51,149`, `CategoryEmojiSection.swift:96`, `CategoryColorSection.swift:149`, `PlanBannerView.swift:116,127`, `TodayView.swift:377,429,528`, `InboxTray.swift:420,425,447` | `.footnote`; `.caption` |
| `time` | `PlanSheet.swift:177`; `InboxTray.swift:411` (duration); the duration/time pieces of `TemplatesView.swift:51,149` | `.subheadline`; `.caption` |
| `micro` | `TimelineCanvas.swift:107` (gutter), `:436` (block time), `:508` (meeting time) | `.caption2` + `monospacedDigit` |
| `glyph` | `CategoryEmojiSection.swift:55,84,86`; `InboxTray.swift:130`; `RootView.swift:40` is a 52pt `.system(size:)` and must become a scaled metric | `.title`, `.title2`, `.title3`, `.title2`, `.system(size: 52, weight: .light)` |

Exceptions kept as they are: `SettingsView.swift:279` (`.caption.monospaced()`) becomes `supporting` with monospaced design, because it shows a technical string. `Emoji.swift:91,94` size the glyph fallback from the caller's size and stay. Symbol-only `.font(.caption2)` / `.font(.footnote)` on SF Symbols (`TodayView.swift:427`, `InboxTray.swift:244,292`, `CategoriesListView.swift:139`, `CategoryColorSection.swift:74`) take the size of the text they sit beside; they are not roles.

Observation that contradicts the docs: `design-review.md` S6 and the epic say eight text styles are in use. The code now uses ten (`.title`, `.title2`, `.title3`, `.headline`, `.callout`, `.body`, `.subheadline`, `.footnote`, `.caption`, `.caption2`); the category editor added `.title` and `.title3`.

## 2. Spacing

Scale: **4, 8, 12, 16, 24, 32.** Applies to padding, stack spacing and gaps between siblings. One page margin of **16** for the day header, action bar, banner and every sheet. The timeline gutter keeps its own edge (a ruler may), and chips keep their 4pt inset from the gutter.

Not spacing, and therefore not on the scale: tap targets (44), glyph slots (24), the 1pt inset that stops a stroke clipping inside a scroll view (`InboxTray.swift:181,202,329`), the 150pt scroll runway (`TimelineCanvas.swift:83`), and the canvas metrics `hourHeight 64`, `gutterWidth 52`, `minimumBlockHeight 20`, which Story 4 turns into scaled metrics.

### Stray values found, and where they go

| Found | Where (examples) | Becomes |
|---|---|---|
| 1 | VStack spacing between a title and its time line: `TodayView.swift:321,374,521`; `TimelineCanvas.swift:413,484` | **0**. Text leading already separates the lines. This is the one non-scale value allowed, only as "none". |
| 2 | Text stacks: `CategoriesListView.swift:133`; `CategoryPicker.swift:158`; `PlanSheet.swift:175`; `InboxTray.swift:406`; `TemplatesView.swift:48,146`. Also `TodayView.swift:399,467,477,487`; `TimelineCanvas` titleOnly vertical padding | **4** |
| 3, 5 | `TimelineCanvas.swift:173` (top 5); `:386` (spacing 5); `InboxTray.swift:410` (spacing 5) | **4** |
| 6 | Chip and pill internals: `TimelineCanvas.swift:395,458` (horizontal 6); `InboxTray.swift:187,192,235,272,298,328,387` (spacing and vertical 6); `CategoryColorSection.swift:152` | **8** (tie, up). A pill with 8 vertical padding is 33pt tall, closer to the 44 target than 29. |
| 7 | `PlanBannerView.swift:114`; `TodayView.swift:465` | **8** |
| 9 | `PlanBannerView.swift:132` (vertical 9; the row is already `minHeight: 44`) | **8** |
| 10 | `PlanSheet.swift:170,254,301`; `InboxTray.swift:96,104,138,271,298,350,387,402`; `TemplatesView.swift:143`; `TodayView.swift:518,552,553,592,599` | **12** (tie, up) |
| 11 | `TodayView.swift:544` (vertical 11) | **12** |
| 14 | `TodayView.swift:543` (horizontal 14), `:616` (padding 14) | **16** (tie, up) |
| 18 | Not spacing: `InboxTray.swift:250` is a radius (section 3) | none |
| 20 | `TodayView.swift:490` (empty card padding); `RootView.swift:38` (VStack spacing) | **24** (tie, up) |
| 28 | `TodayView.swift:493` (card side margin) | **32** (tie, up). On a 393pt screen this leaves a 329pt card. |
| 32 | `PlanSheet.swift:269`; `RootView.swift:76`; `InboxTray.swift:452` | **32** (on scale) |
| Page margin, header | `TodayView.swift:397` (leading 4) and `:398` (trailing 12) | **16** both sides. The 4pt leading value looks like compensation for the 44pt chevron button's empty margin (the glyph is much narrower than its frame). Keep the 44 target; the glyph will sit further in than 16, which is acceptable for a button. Story 6 decides whether the header keeps the chevrons or gains a swipe. |
| Page margin, bar | `TodayView.swift:510` (horizontal 12) | **16** |
| Page margin, all-day | `TodayView.swift:434` | 16 (already) |
| Bar vertical | `TodayView.swift:511,512` (8 / 6) | **8 / 8** |
| Sheet footers | `PlanSheet.swift:300-302` (16 / 10 / 8); `InboxTray.swift:95-97` (16 / 10 / 8) | **16 / 12 / 8** |

Result: the values in use today are 1, 2, 3, 5, 6, 7, 9, 10, 11, 14, 18, 20, 28 outside the scale and 4, 8, 12, 16, 32 on it. After the sweep, none are outside.

## 3. Radii, strokes and sizes

| Token | Value | Use |
|---|---|---|
| `radius.spine` | 2 | The category spine (half its 4pt width) |
| `radius.chip` | **8** | Timeline chips (block and meeting), armed-slot overlay, picker swatch tiles, previews |
| `radius.card` | **12** | Cards, composer field, banner, preview well, emoji well |
| `radius.sheet` | **16** | Largest floating surface (empty-day card) |
| capsule | `Capsule()` | Pills, chips in the inbox, any control whose radius would exceed half its height |

| Found | Where | Becomes |
|---|---|---|
| 8 | `TimelineCanvas.swift:162,165,397,398,399,465,469,473`; `CategoryPicker.swift:23,24`; `CategoryColorSection.swift:164,165` | `chip` (unchanged) |
| 10 | `InboxTray.swift:139` | `card` (12) |
| 11 | `PlanBannerView.swift:104` | `card` (12) |
| 12 | `CategoryColorSection.swift:167`; `CategoryEmojiSection.swift:61,63` | `card` (unchanged) |
| 14 | `TodayView.swift:545,617` | `card` (12) |
| 16 | `TodayView.swift:492` | `sheet` (unchanged) |
| 18 | `InboxTray.swift:250` | capsule. At footnote size plus 8pt vertical padding the box is about 33pt tall, so radius 18 already renders as a capsule. |

Strokes: `stroke.hairline` 1pt (borders, hour rules, dividers); `stroke.emphasis` 1.5pt (now-line, dashed wells, `TimelineCanvas.swift:269`, `CategoryEmojiSection.swift:63`); `stroke.selection` 2pt (selected swatch and emoji rings; `CategoryColorSection.swift:78` uses 3 and `CategoryEmojiSection.swift:91` uses 2, so one of them moves to 2). Category spine width 4pt (3pt today, `TimelineCanvas.swift:389,454`, `CategoryColorSection.swift:151`; the epic specifies 4).

Other: minimum tap target **44 x 44** (`minTap`). Drag lift shadow stays black at 18 percent, radius 8, y 4 (`TimelineCanvas.swift:241`); it is the only shadow in the app and no token adds another.

Contradiction with the docs: `design-review.md` S7 says the radii in use are 8, 10 and 14 plus capsule. The code has 2, 8, 10, 11, 12, 14, 16, 18 and capsule. The epic's "10 chip and card, 14 sheet-level card" does not match the code either: chips are 8 today.

## 4. Colour

All values are `#RRGGBB` sRGB, light then dark. Define each as one dynamic colour (asset catalog or `UIColor` trait pair), never as an alpha over `Color.primary`. `Color.primary.opacity(...)` is what put meetings in front of blocks in dark mode (M10); it is banned for surfaces and rules.

### 4.1 Surfaces

| Token | Light | Dark | Role |
|---|---|---|---|
| `canvas` | `#FAF8F5` | `#1C1C1E` | Page background: Today, sheets, Settings. The surface `category-palette.md` measured against. |
| `timelineIn` | `#FFFFFF` | `#1C1C1E` | Planning-window band on the timeline. Light is lifted, dark equals canvas. |
| `timelineOut` | `#FAF8F5` | `#111112` | Outside the planning window. Light equals canvas, dark is canvas under about 40 percent black. |
| `raised` | `#FFFFFF` | `#2C2C2E` | Cards, grouped rows, anything that sits on `canvas` and reads as an object |
| `controlFill` | `#EEECE9` | `#3A3A3C` | Recessed neutral for fields, unselected pills, the emoji well. Light matches `meetingFill` on purpose. Dark is one step above `raised`: at `#2C2C2E` it equalled `raised` and secondary buttons vanished on cards and the action bar (found while building the Figma file, 2026-11-14). |
| `hairline` | `#DFDCD8` | `#3F3F41` | Hour rules, dividers, card edges |
| `meetingFill` | `#EEECE9` | `#2A2A2C` | Fixed-event chip fill (unchanged from the palette doc) |
| `meetingEdge` | `#B9B5B0` | `#5A5A5C` | Dashed 1pt edge of a meeting; also the dashed edge of neutral wells |

Floating things over the timeline (banner, armed bar, empty-day card) are `.regularMaterial` today (`PlanBannerView.swift:104`, `TodayView.swift:492,545,617`). Keep the material for these (D5). The `raised` token is for static surfaces. The bar and header stay `.bar`.

### 4.2 Ink

| Token | Light | Dark | Role |
|---|---|---|---|
| `inkPrimary` | `#1A1917` | `#F5F3F0` | Titles, body, icons. Also `accent`. |
| `inkSecondary` | `#4D4A47` | `#A8A5A0` | Hour labels, meeting text, summary, hints, secondary lines |
| `onFillSecondary` | `#4D4A47` | `#C9C6C1` | Secondary text **on a category fill** (chip time line). Separate in dark only, because the lightest dark fill is much lighter than the canvas. |
| `inkTertiary` | `#86827E` | `#7A7773` | Non-text only: chevrons, drag affordances, disabled glyphs. Never carries a word. |
| `accent` | = `inkPrimary` | = `inkPrimary` | Buttons, selection, tint, `AccentColor` asset |
| `onAccent` | `#FAF8F5` | `#1C1C1E` | Label or glyph on an accent or destructive fill (= canvas) |
| `accentWash` | accent at 8 percent | accent at 12 percent | Armed-slot fill, selected-row fill |

Category `onFill` = `inkPrimary` (D1). `AccentColor.colorset` is set to the two `inkPrimary` values; the asset needs both appearances.

### 4.3 Signal

| Token | Light | Dark | Role |
|---|---|---|---|
| `destructive` | `#B3261E` | `#FF6B61` | Destructive buttons, errors (symbol and text), and the now-line |
| `warning` | `#A85200` | `#FFB340` | Warning symbol. Words next to it stay `inkPrimary`. |

Success has no colour. The banner check mark takes `inkPrimary` (D4). `Color.green` at `PlanBannerView.swift:117` is also the Green category's hue.

Usage rules: a category tint is never text (S4). `destructive` and `warning` colour a symbol, a fill or a short error line; they do not colour paragraphs. The now-line is `destructive` and carries a time pill in the gutter (Story 3).

### 4.4 State recipes (so a story does not invent them)

| State | Recipe |
|---|---|
| Primary button, default | Fill `accent`, label `onAccent`, `control` role, `radius.card` or capsule |
| Pressed | Whole button at 80 percent opacity (shipped in `PrimaryButtonStyle` and `SecondaryButtonStyle`) |
| Disabled | Whole button at 40 percent opacity, same roles; contrast is exempt, and the control has `.disabled(true)` for VoiceOver |
| Secondary button | Fill `controlFill`, label `inkPrimary` |
| Text-only button | `inkPrimary`, `control` weight, with a chevron or symbol. Colour no longer says "tappable", so the shape must. |
| Destructive button | Fill `destructive`, label `onAccent` |
| Selected | `stroke.selection` ring in `accent`, plus a check mark. Colour is never the only channel. |
| Armed slot | `accentWash` fill, dashed `stroke.emphasis` edge in `accent`, label `inkPrimary` |
| Focus / keyboard | System focus ring; no custom colour |

## 5. Contrast measurements

**Method.** WCAG 2 relative luminance and ratio, the same formulas as `category-palette.md` section 3.1. **Every figure was computed by hand: this session had no shell.** Tolerance is about plus or minus 0.05 on a ratio; a figure within 0.05 of its floor is a tie. A script that recomputes every line is at `/private/tmp/claude-501/-Users-kase-Blockey/077ba913-cf44-4183-8f20-a40358359c15/scratchpad/token_contrast.py` (standard library only). **It has not been run.** If it disagrees with a number here, the script is right. It lives in the scratchpad, not the repo; I propose that qa-engineer lift it into the contrast test (Story 1 qa task), keyed to the same token table.

Targets are from the epic section 2 table, plus the sheet-text floor of 4.5 from Story 7.

| Pair | Light | Dark | Target | Result |
|---|---|---|---|---|
| `inkPrimary` on `canvas` | 16.6 | 15.3 | aim 7 | pass |
| `inkPrimary` on `timelineIn` | 17.6 | 15.3 | aim 7 | pass |
| `inkPrimary` on `raised` | 17.6 | 12.6 | aim 7 | pass |
| `inkPrimary` on `meetingFill` | 14.9 | 12.9 | 4.5 | pass |
| `inkPrimary` on the worst category fill (Violet light, Gold dark) | 10.6 | 7.3 | 4.5, aim 7 | pass; dark is thin against the aim (margin 0.3) |
| `inkSecondary` on `canvas` (hour labels) | 8.3 | 6.9 | 4.5 | pass |
| `inkSecondary` on `timelineIn` | 8.8 | 6.9 | 4.5 | pass |
| `inkSecondary` on `timelineOut` | 8.3 | 7.7 | 4.5 | pass |
| `inkSecondary` on `raised` | 8.8 | 5.7 | 4.5 | pass |
| `inkSecondary` on `meetingFill` | 7.5 | 5.8 | 4.5 | pass |
| `onFillSecondary` on the worst category fill (Violet light, Gold dark) | 5.3 | 4.75 | 4.5 | pass; dark margin 0.25 |
| `inkTertiary` on `canvas` (non-text) | 3.6 | 3.8 | 3 | pass |
| `inkTertiary` on `raised` (non-text) | 3.8 | 3.1 | 3 | pass; dark margin 0.1, a tie |
| `hairline` on `canvas` (hour rule) | 1.29 | 1.62 | 1.2 light, 1.5 dark | pass |
| `hairline` on `timelineIn` | 1.37 | 1.62 | same | pass |
| `hairline` on `timelineOut` | 1.29 | 1.80 | same | pass |
| `hairline` on `raised` | 1.37 | 1.33 | none (decoration) | n/a |
| `meetingEdge` on `canvas` | 1.92 | 2.47 | quieter than 3 (blocks' border is 3.17+) | by design |
| `meetingEdge` on `meetingFill` | 1.73 | 2.08 | same | by design |
| `onAccent` on `accent` (button label) | 16.6 | 15.3 | 4.5 | pass |
| `onAccent` on `destructive` (button label) | 6.2 | 6.1 | 4.5 | pass |
| `destructive` on `canvas` (text) | 6.2 | 6.1 | 4.5 | pass |
| `destructive` on `raised` | 6.5 | 5.0 | 4.5 | pass |
| now-line (`destructive`) on `timelineIn` | 6.5 | 6.1 | 3 | pass |
| now-line on `timelineOut` | 6.2 | 6.8 | 3 | pass |
| `warning` on `canvas` | 5.1 | 9.5 | 4.5 | pass |
| `warning` on `raised` | 5.4 | 7.8 | 4.5 | pass |
| `inkPrimary` on `accentWash` over `timelineIn` ("Tap to place") | 15.0 | 10.9 | 4.5 | pass. Today it is 3.44 light and 4.08 dark (`design-review.md` section 5). |

**Misses: none.** Thin margins to recheck by script first: dark `onFillSecondary` on Gold (4.75 against 4.5), dark `inkTertiary` on `raised` (3.1 against 3.0), dark `inkPrimary` on Gold fill (7.3 against an aim of 7).

### 5.1 Surface steps (no hard target; checked for being visible)

| Step | Light | Dark |
|---|---|---|
| `timelineIn` against `timelineOut` | 1.06 | 1.11 |
| `raised` against `canvas` | 1.06 | 1.22 |
| `meetingFill` against `timelineIn` | 1.18 | n/a (same as canvas) |

The light window lift (1.06) is intentionally faint. It is the weakest thing in this document as a visual cue and needs the owner's eye on the device (D3). If it is too faint, do not darken `timelineOut` in light: a few percent of black there pulls Mint's light fill below the 1.3 floor against that zone (about 1.24 at 4 percent, by hand). Add a 1pt `hairline` at the window edges instead.

### 5.2 Why the zones are safe for the category palette

The palette floors were measured on `canvas`. A block can sit on `timelineIn` or `timelineOut`. The zone choice makes the other zone easier, not harder, for every floor:

- Light: `timelineOut` is the measured canvas; `timelineIn` is white, which raises every fill-to-surface ratio (Mint 1.35 to 1.43) and every spine and border ratio.
- Dark: `timelineIn` is the measured canvas; `timelineOut` is darker, which raises every ratio (Mint fill 1.83 to 2.03). The palette's tightest dark margin, border on canvas at 3.48 (Blue), only improves.

This was reasoned from luminance order and spot-computed for the weakest fill, not recomputed for all 12 swatches; the script does all of them.

### 5.3 Effect of changing `onFill` to ink (D1)

The palette doc measured the title ink as pure `#000000` / `#FFFFFF`. With `inkPrimary`:

| | Palette doc | With ink |
|---|---|---|
| Worst light `onFill`:fill (Violet) | 12.7 | 10.6 |
| Worst dark `onFill`:fill (Gold) | 8.1 | 7.3 |

Both stay above 4.5 and the 7 aim. Code touched if D1 is accepted: `CategoryPalette.swift:21,23` (`.black`, `.white`), the derive ink at `CustomCategoryColor.swift:58-69`, and the pins at `CustomCategoryColorTests.swift:23` and `CategoryPaletteTests.swift:37-40`.

## 6. Hand-off to frontend-engineer (Story 1 build)

- New folder `Blockey/Views/DesignSystem/`, auto-included. Files: `Spacing.swift` (the six values plus `pageMargin = 16`, `minTap = 44`), `Radius.swift`, `Stroke.swift`, `Surface.swift` (colours as dynamic `UIColor` pairs through the existing `SRGB.uiColor`), `Typography.swift` (the 13 roles as `ViewModifier`s or `Font` statics; times add `.fontDesign(.rounded)` and `monospacedDigit()`).
- `SRGB` and the tokens' hex values live in one place. The qa test reads the same table.
- `ColorSurfaces.assumedPendingStory1` was renamed to `ColorSurfaces.published` (`Catalog/ColorSurfaces.swift`) with the same canvas and meeting fill bytes. `ColorRole.canvas` and `ColorRole.meetingFill` (`Views/DesignSystem/Surface.swift`) are built from `ColorSurfaces`, not re-typed (Views may read Catalog, never the reverse), so there is one copy of those four bytes. Architect to confirm the dependency direction (epic task list).
- `AccentColor.colorset` gets the two `inkPrimary` values.
- No view changes. The app will look the same after this story; the visible changes arrive with the story that owns each file.

## 7. Open decisions for the owner

If the owner says nothing, the recommendation stands.

| # | Decision | Recommendation |
|---|---|---|
| D1 | Should text on a category fill be `inkPrimary` instead of pure black and white? Costs two constants, the derive ink and three test pins, and lowers the worst title ratio from 12.7 to 10.6 (light) and 8.1 to 7.3 (dark). | Yes. One text colour family, no stray pure black on a warm canvas. |
| D2 | Radii: the epic says 10 and 14. This document uses 8, 12, 16. | 8 / 12 / 16. Chips are 8 in the code today, so no restyle; 8 is under half the 20pt minimum chip height, so a 10 would turn the shortest chip into a pill; and the scale then stays on the same 4pt grid as spacing. |
| D3 | The epic's "slightly lifted" in-window surface: one `canvasLifted` token. This document splits it into `timelineIn` and `timelineOut` per mode so the palette's measured canvas stays the worst case. In light the lift is faint (1.06). | Keep the split. Look at the faint light lift on the device; if it disappears, add a 1pt `hairline` at the window edges rather than darkening `timelineOut`. |
| D4 | Banner success mark colour. Today `Color.green` (not enough contrast on white for a 3:1 symbol, and the same hue as the Green category). | `inkPrimary`. The check mark shape and the words say "done"; chrome stays ink. |
| D5 | Floating cards over the timeline: keep `.regularMaterial` or make them opaque `raised`. Material contrast depends on what is behind it and cannot be measured as a fixed pair. | Keep material for the banner, armed bar and empty-day card (they float over content); use `raised` for everything static. Text on them stays `inkPrimary`, the best case for any material. |
| D6 | Rounded design with tabular figures, and `.caption` growing from 12pt to 13pt in about twenty places (summary line, row meta, streak) which may wrap earlier. Nobody has seen either. | Accept both, and check once on the device at default and AX3 sizes before Story 6 closes. |
| D7 | The owner's dark canvas changes from the system's pure black (`systemBackground` is `#000000` in dark; no view paints its own canvas today) to charcoal `#1C1C1E`. On an OLED phone this is a visible lift. | Accept; it is the epic's "deep charcoal canvas", and it is the surface the whole palette was measured on. Pure black would break the 12 swatch measurements. |
| D8 | Ink accent also tints system controls (Toggle on-state, DatePicker selection, Menu, text selection). If a system Toggle takes the ink, the on-state is near-black or near-white. | Let it. Verify on the device; if it reads as "off", set that one control's tint to `inkPrimary` explicitly with the check mark label, never green. |

## 8. Who applies what

| File group | Applies | Story |
|---|---|---|
| `TodayView`, `PlanBannerView` | Spacing, radii, `dayTitle`, `control`, `label`, `supporting`, page margin | 6 |
| `TimelineCanvas` | Zones, ink, `hairline`, `meetingEdge`, `chipTitle`, `micro`, spine 4, chip radius, `destructive` now-line, `accentWash` | 3 |
| `InboxTray`, `PlanSheet`, `BlockDetailSheet`, `TemplatesView`, `SettingsView`, `CategoryArchiveSheet` | `controlFill`, type roles, spacing, `accent` | 7 |
| `RootView` | `stateTitle`, `rowTitle`, scaled glyph | 8 |
| `Category*` views | Same roles and spacing; owned by #1 phase 3 tasks 3.7 and 3.8. Mapping only, no restyle, to avoid the collision the epic warns about. | 7 / #1 |

## 9. What I could not do

- **Issues #11 and #20 were not read.** This session had no shell (so no `gh`). The brief and epic Story 1 were used instead. If #20 asks for something not covered here, it is not in this document.
- **Nothing was run by a machine.** All figures are hand arithmetic; see section 5 for the tolerance and the unrun script.
- **Nothing was seen on a screen.** The simulator cannot draw emoji and I looked at no screenshot. The faint light window lift, rounded tabular figures, ink-tinted system controls and the dark charcoal canvas are all judgements for the owner's device.
- **Dark-mode colour blindness and the category palette** are untouched; see `category-palette.md` section 6.
- A stray copy of the script was written to `/private/tmp/claude-501/-Users-kase/Blockey/077ba913-cf44-4183-8f20-a40358359c15/scratchpad/token_contrast.py` by a path typo; it has the earlier hairline values and should be ignored (outside the repo, harmless).

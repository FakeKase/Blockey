# Chip anatomy, category separation and the reserved "done" state

Status: designer deliverable for sprint 2 story E2 (#12). Input to E3 (#13, timeline hierarchy) and A3a (#25, done state). No app code is changed by this document.

Written 2026-12-14 against branch `sprint-2` after E1. Sources read: `docs/sprint-2-plan.md` (E2, E3), `docs/design-tokens.md`, `docs/category-palette.md`, `docs/redesign-epic-plan.md` (Story 2), `Catalog/CategoryPalette.swift`, `Catalog/ColorSurfaces.swift`, `Views/DesignSystem/Surface.swift`, `Models/BlockCategory.swift`, `Views/TimelineCanvas.swift` (chips, `:393-563`).

Vocabulary used throughout, because two things share a name:

- **Block**: a Blockey `EKEvent`, movable. Its category may be any of the six, including the category called *Meeting* (an Orange block).
- **Fixed meeting**: an event from another calendar, not movable. Drawn by `FixedEventChip`, neutral, no category.

"Block versus meeting" in this document always means block versus fixed meeting.

## 0. Decisions in one screen

- A block chip has four marks that a fixed meeting does not: a 4 pt solid **spine** in the category colour, a **solid** 1 pt border, a **category glyph**, and a **semibold ink** title. A fixed meeting has none of them and instead has a **dashed** neutral edge, a **lock** mark and a **secondary-ink** title. Fill colour is the weakest of these channels, on purpose (section 3 shows why).
- The glyph slot is one slot with three possible contents: category glyph, `lock` (meeting) and `done` check (reserved). A3a adds a case, not a layout.
- Done keeps fill, border and spine untouched. It swaps the glyph for a check and sets the title in secondary ink with a strikethrough. It does not fade the fill, because a faded fill drifts toward `meetingFill`.
- All text on a category fill is `inkPrimary` or `onFillSecondary`, per E1. No new colour token is introduced.
- Two corrections to the docs found while writing (section 6): the `titleOnly` vertical padding on the spacing scale would clip the 20 pt chip, and a category-tinted fallback symbol fails 3:1 on its own fill.
- Weak colour-vision pairs: Deep work and Rest (Blue and Violet) are the worst, then Meeting and Personal (Orange and Green) and Admin and Health (Teal and Pink) under protanopia. Section 4.

## 1. The three densities

`ChipDensity(height:)` picks the layout from the height the block's duration earns (`TimelineCanvas.swift:401-416`). Today: `full` at 44 pt and up, `single` at 26 pt and up, else `titleOnly`. `hourHeight` is 64, so a 15 minute block is 16 pt (clamped to `minimumBlockHeight` 20), 30 minutes is 32 pt, 45 minutes is 48 pt.

### 1.1 Threshold change, recommended to E3

The token table makes `chipTitle` a `.subheadline` (15 pt, line height about 20 pt) in `full` and `single`. Today `single` uses `.footnote` (13 pt, about 18 pt). With a 4 pt top and bottom inset, a 15 pt title needs about 28 pt, not 26. So:

| Density | Height | Today | Recommended |
|---|---|---|---|
| `full` | title line + time line + insets = 20 + 13 + 8 = 41 | 44 up | **44 up** (unchanged) |
| `single` | 20 + 8 = 28 | 26 up | **28 up** |
| `titleOnly` | `.caption2` line 13 + 2 + 2 = 17 | under 26 | **under 28**, never under 20 |

**Measured, E3 (2026-12-14), supersedes the table above.** `UIFont` measures `.subheadline` at 20.9 pt and `.caption2` at 16.1 pt, not the approximate 20 and 13 used above. Each chip is drawn one hairline shorter than the time it earns (so abutting borders do not double), and density is chosen against that drawn height. Built thresholds: `full` at **47** pt and up, `single` at **30** and up, else `titleOnly`. `titleOnly` vertical inset is **1** pt, not 2: the shortest chip draws 19 pt and holds a 16.1 pt line with 0.9 pt to spare. `ChipLineHeightTests` pins the measured heights. In blocks: 15 minutes is `titleOnly`, 30 and longer are `single`, 45 and longer are `full`. Until E4 scales the timeline, `titleOnly` chips are capped at the `large` text size, so 15-minute titles fit at accessibility sizes but do not grow.

At default size that means 25 minutes and shorter are `titleOnly` (26.7 pt), and 28 minutes and longer are `single`. Line heights are the system's approximate values, not measured; E3 should confirm in the simulator at default and `accessibility1`. How the thresholds scale with Dynamic Type belongs to E4 (the plan says `hourHeight` becomes a scaled metric); this spec only fixes the order of the three layouts and what each contains.

### 1.2 Shared geometry (block and fixed meeting)

| Property | Value | Token |
|---|---|---|
| Corner radius | 8 | `radius.chip` |
| Horizontal inset | 8 | spacing scale (was 6) |
| Vertical inset, `full` and `single` | 4 | spacing scale |
| Vertical inset, `titleOnly` | **1** (measured in E3; was 2) | the one stated exception, see 6.1 |
| Gap between spine, glyph slot and text | 4 | spacing scale (was 5 and 6) |
| Title to time line (`full`) | 0 | the allowed "none" from the token doc |
| Clip | clip to the rounded rectangle | unchanged |
| Dynamic Type | capped at `accessibility1` on the canvas container | unchanged |

### 1.3 Block chip

| Property | `full` | `single` | `titleOnly` |
|---|---|---|---|
| Glyph (emoji or symbol) size | `.subheadline`, 15 pt | `.subheadline`, 15 pt | `.caption2`, 11 pt |
| Glyph slot | 20 x 20, aligned to the title's first line | 20 x 20, centred | 16 x 16, centred |
| Spine | 4 pt wide, radius 2, full chip height minus the vertical inset, leading | same | same |
| Fill | `fill` (opaque), see table 1.5 | same | same |
| Edge | `border`, 1 pt solid, inside the shape | same | same |
| Title | `chipTitle` (`.subheadline` semibold), `inkPrimary`, up to 2 lines | `chipTitle`, 1 line | `chipTitleCompact` (`.caption2` semibold), `inkPrimary`, 1 line |
| Time | `micro` (`.caption2` rounded, monospaced digits), `onFillSecondary`, below the title | `micro`, `onFillSecondary`, trailing, never truncated, `layoutPriority(1)` | none |
| Resize grabber | E3 and E5 decide; not part of the anatomy | same | same |

The glyph slot has a fixed width so that titles line up between chips whether a chip shows an emoji or a symbol (emoji and symbols have different advances).

The symbol fallback (emoji unavailable, `Emoji.isSupported` false) is drawn in **`inkPrimary`**, not the spine tint, on a chip. Reason in 6.2. Outside a chip, on `canvas`, the spine tint is still allowed because the spine meets 3:1 there (`category-palette.md` section 3.2 and 3.3).

Emoji are never judged from a simulator screenshot (CLAUDE.md). The phone is the only place `full`, `single` and `titleOnly` glyphs can be signed off, at CP2.

### 1.4 Fixed meeting chip

| Property | `full` | `single` | `titleOnly` |
|---|---|---|---|
| Mark | `lock.fill`, `.caption2` (11 pt) in `full` and `single`, `.caption2` in `titleOnly`, `inkSecondary` | same | same |
| Mark slot | 20 x 20 (the same slot a block's glyph uses), centred on the title's first line in `full` | 20 x 20 | 16 x 16 |
| Spine | **none** (see 1.6) | none | none |
| Fill | `meetingFill` (opaque) | same | same |
| Edge | `meetingEdge`, 1 pt, dashed `[3, 3]`, inside the shape | same | same |
| Title | `chipTitle`, `inkSecondary`, up to 2 lines | `chipTitle`, `inkSecondary`, 1 line | `chipTitleCompact`, `inkSecondary`, 1 line |
| Time | `micro`, `inkSecondary` | `micro`, `inkSecondary`, trailing | none |
| Hue | none anywhere | | |

Weight is not a difference between block and meeting titles (the token doc: weight alone never separates two roles). The difference is ink colour (`inkPrimary` versus `inkSecondary`), plus the marks in 1.6.

Today's `FixedEventChip` draws its time at `.tertiary` (`TimelineCanvas.swift:561`). `inkTertiary` never carries a word (design-tokens section 4.2), so E3 changes it to `inkSecondary`. Contrast in 5.2.

### 1.5 Block colours, built-ins, light and dark

From `CategoryPalette.swift:28-33`, read from the source, not the doc. `onFill` is `inkPrimary` (`#1A1917` light, `#F5F3F0` dark) for all of them; the secondary line is `onFillSecondary` (`#4D4A47` light, `#C9C6C1` dark).

| Category | Slot and swatch | Light spine, fill, border | Dark spine, fill, border |
|---|---|---|---|
| Deep work | 0 Blue | `#4664DC`, `#C8D2FA`, `#5A78E6` | `#82A0FA`, `#284682`, `#506EBE` |
| Meeting (category) | 1 Orange | `#D26428`, `#FAC8A0`, `#D26E32` | `#FAA06E`, `#6E3C1E`, `#B46E46` |
| Admin | 2 Teal | `#1E8C96`, `#A0DCE6`, `#3296A0` | `#5AC8D2`, `#145064`, `#328CA0` |
| Personal | 3 Green | `#3C965A`, `#AADCAA`, `#469664` | `#6ED28C`, `#1E5A32`, `#46965A` |
| Health | 4 Pink | `#D25082`, `#FABED2`, `#DC648C` | `#FA8CB4`, `#82325A`, `#BE5A82` |
| Rest | 5 Violet | `#826EB4`, `#DCBEF0`, `#9682BE` | `#BEAAFA`, `#5A3C82`, `#8C6EBE` |
| Fixed meeting | none | spine none, fill `#EEECE9`, edge `#B9B5B0` | spine none, fill `#2A2A2C`, edge `#5A5A5C` |

Slot order was confirmed in `CategoryPaletteTests.swift:19-21`. Admin is Teal.

Surfaces the chips sit on: `timelineIn` `#FFFFFF` light, `#1C1C1E` dark; `timelineOut` `#FAF8F5` light, `#111112` dark (design-tokens 4.1).

### 1.6 How a fixed meeting differs from a block

| Channel | Block | Fixed meeting | Survives colour-blind and greyscale viewing? |
|---|---|---|---|
| Spine | 4 pt solid, category colour | none | yes (shape) |
| Edge | solid | dashed | yes (shape) |
| Mark in the glyph slot | category glyph | `lock.fill` | yes (shape) |
| Title ink | `inkPrimary` | `inkSecondary` | yes (luminance: 10.6 and up versus 5.8 and up) |
| Fill | category hue, L* 81 to 86 light, 28 to 36 dark | neutral | partly (see 3) |
| Movability | long-press drags, grabber resizes | neither | n/a |
| VoiceOver | "title, category" | "title, meeting, not movable" (unchanged, `:527`) | yes |

The spine is dropped from the meeting because E3 says a meeting "has no hue", and a grey spine is the one mark that read as "block" in a pair of overlapping chips. Today's `.secondary` at 50 percent (`:504`) goes.

## 2. State matrix for a chip

| State | Block | Fixed meeting |
|---|---|---|
| Default | as 1.3 | as 1.4 |
| Dragging (move or resize) | same colours; the existing lift shadow (black 18 percent, radius 8, y 4) | not draggable |
| Unknown slug | the stand-in style from the catalog; same anatomy | n/a |
| Emoji unavailable | symbol in `inkPrimary` in the glyph slot | n/a (lock is a symbol already) |
| Done (reserved, A3a) | section 7 | n/a, a fixed meeting is never done |
| Disabled | none; a block is either editable or it is a fixed meeting | n/a |

There is no loading or error state on a chip. A block that fails to save is the banner's job (E6).

## 3. Block versus fixed meeting, fill only

Method and caveats are in section 4. Values are ΔE76 between the block `fill` and `meetingFill` (`#EEECE9` light, `#2A2A2C` dark). Normal vision is copied from `category-palette.md` section 3.2 and 3.3 (the "fill ΔE to meeting" column), and my own recomputation agreed within 0.2 for the four light swatches I redid (Blue 24.4, Orange 29.6, Teal 23.0, Green 33.2). Floor from `ColorFloors.fillFromMeetingDeltaE`: 15.

| Category | Light normal | Light deuteranopia | Light protanopia | Dark normal | Dark deuteranopia | Dark protanopia |
|---|---|---|---|---|---|---|
| Deep work (Blue) | 24.6 | 24.5 | 23.6 | 39.7 | 39.4 | 37.9 |
| Meeting (Orange) | 29.5 | 28.1 | 26.0 | 37.1 | 34.2 | 28.3 |
| Admin (Teal) | 23.0 | 18.0 | **12.2** | 24.2 | 21.9 | 21.0 |
| Personal (Green) | 33.0 | 19.6 | 23.5 | 39.0 | 22.8 | 29.4 |
| Health (Pink) | 26.8 | **9.3** | **14.7** | 42.0 | 18.7 | 17.9 |
| Rest (Violet) | 32.4 | 24.6 | 28.0 | 46.2 | 36.3 | 38.7 |

Under normal vision every pair clears 15 with room (lowest 23.0). Three light-mode cells fall under 15 for red-green deficiency: Health under deuteranopia (9.3, which is almost purely a lightness difference, L* 84.2 against 93.5), Admin under protanopia (12.2) and Health under protanopia (14.7). Dark mode is clean (lowest 17.9).

Recommendation: accept, and do not retune the palette for it. For those viewers the block is still told from a meeting by the spine, the solid edge, the glyph versus the lock and the ink weight (table 1.6); the fill is the fifth of five channels. The palette document reached the same conclusion for the same reason (its section 6 and the recorded owner answer that the owner has no colour-vision deficiency).

## 4. Category versus category, the six built-ins

### 4.1 Method, and what is not verified

- **Formula: CIE76 ΔE (Euclidean in CIELAB, D65), not CIEDE2000.** The repo's `CategoryColorMath.deltaE76` and every floor in `ColorFloors` (10 between categories, 15 against a meeting, 8 against canvas) are ΔE76, so a number here is comparable with the floors, the tests and every earlier document. CIEDE2000 is also much harder to do by hand and I did not compute it. The throwaway script at `/private/tmp/claude-501/s/577763237294/scratchpad/e2_deltae.py` computes both and self-checks its CIEDE2000 against Sharma's published test data, so whoever runs it can add the second formula.
- **Simulation: Machado, Oliveira and Fernandes (2009), severity 1.0**, deuteranopia and protanopia matrices, applied to **linear** sRGB (before gamma), then XYZ and CIELAB with the same coefficients as `CategoryColorMath.lab` (0.4124 / 0.3576 / 0.1805 and so on). The matrices are written from memory of the paper and not checked against a source; the previous document says the same of its copy.
- **Compared surface: the opaque `fill`.** It is the largest area of a chip. Spines were not simulated.
- **Light and dark are both covered.** The previous document simulated light fills only.
- **Verified by machine, 2026-12-14.** The figures here were first done by hand, then checked by running the script (`python3 -I e2_deltae.py`, CIEDE2000 self-check against Sharma's data passed). Every light and dark fill pair, and every block-versus-meeting cell quoted in this document, agrees with the script's ΔE76 to within 0.1. The script also confirms the reason the done state does not fade its fill: mixing a fill 40 to 60 percent toward canvas moves it toward `meetingFill` (light Deep work falls from ΔE2000 17.3 to 8.1 at 60 percent).
- Floors for colour-blind viewing: the epic's "best effort 6", backed by the glyph. "Weak" below means under 6, "marginal" 6 to under 10.

### 4.2 Light, fills, ΔE76

Normal vision is from `category-palette.md` section 3.4.

| Pair | Normal | Deuteranopia | Protanopia |
|---|---|---|---|
| Deep work and Meeting (Blue, Orange) | 48.1 | 49.5 | 45.2 |
| Deep work and Admin (Blue, Teal) | 23.6 | 8.2 | 12.5 |
| Deep work and Personal (Blue, Green) | 50.4 | 38.8 | 43.9 |
| Deep work and Health (Blue, Pink) | 27.5 | 21.9 | 15.7 |
| Deep work and Rest (Blue, Violet) | 15.4 | **3.1** | **5.7** |
| Meeting and Admin (Orange, Teal) | 47.7 | 41.5 | 33.2 |
| Meeting and Personal (Orange, Green) | 38.9 | 11.2 | **3.1** |
| Meeting and Health (Orange, Pink) | 30.9 | 27.7 | 30.4 |
| Meeting and Rest (Orange, Violet) | 48.2 | 48.4 | 47.9 |
| Admin and Personal (Teal, Green) | 31.8 | 30.6 | 31.5 |
| Admin and Health (Teal, Pink) | 42.3 | 13.8 | **6.0** |
| Admin and Rest (Teal, Violet) | 37.8 | 7.0 | 16.0 |
| Personal and Health (Green, Pink) | 54.5 | 17.0 | 29.2 |
| Personal and Rest (Green, Violet) | 60.8 | 37.5 | 46.6 |
| Health and Rest (Pink, Violet) | 19.8 | 20.8 | 17.5 |

### 4.3 Dark, fills, ΔE76

Normal vision is from `category-palette.md` section 3.4 (dark).

| Pair | Normal | Deuteranopia | Protanopia |
|---|---|---|---|
| Deep work and Meeting (Blue, Orange) | 65.4 | 68.5 | 60.9 |
| Deep work and Admin (Blue, Teal) | 29.4 | 20.4 | 21.3 |
| Deep work and Personal (Blue, Green) | 67.5 | 54.8 | 57.9 |
| Deep work and Health (Blue, Pink) | 42.1 | 37.5 | 22.1 |
| Deep work and Rest (Blue, Violet) | 18.9 | **5.8** | **1.5** |
| Meeting and Admin (Orange, Teal) | 54.0 | 48.2 | 39.6 |
| Meeting and Personal (Orange, Green) | 49.7 | 13.8 | 7.7 |
| Meeting and Health (Orange, Pink) | 39.4 | 31.8 | 38.9 |
| Meeting and Rest (Orange, Violet) | 63.2 | 63.4 | 62.0 |
| Admin and Personal (Teal, Green) | 39.2 | 34.5 | 36.6 |
| Admin and Health (Teal, Pink) | 51.2 | 17.6 | **3.7** |
| Admin and Rest (Teal, Violet) | 43.8 | 15.5 | 22.6 |
| Personal and Health (Green, Pink) | 72.3 | 18.1 | 36.4 |
| Personal and Rest (Green, Violet) | 78.4 | 49.7 | 59.2 |
| Health and Rest (Pink, Violet) | 30.0 | 32.1 | 23.3 |

### 4.4 The weak pairs

Under normal vision nothing is weak: the lowest of the 30 pairs is Deep work and Rest in light mode at 15.4, five above the floor of 10. Everything below is red-green deficiency only.

| Pair | Light deut / prot | Dark deut / prot | Verdict |
|---|---|---|---|
| **Deep work and Rest (Blue, Violet)** | 3.1 / 5.7 | 5.8 / **1.5** | Worst pair. Weak in both modes, both deficiencies. Indistinguishable by fill under protanopia in dark. |
| **Meeting and Personal (Orange, Green)** | 11.2 / **3.1** | 13.8 / 7.7 | Weak under protanopia in light, marginal in dark. |
| **Admin and Health (Teal, Pink)** | 13.8 / **6.0** | 17.6 / **3.7** | Weak under protanopia in dark, on the line in light. |
| Deep work and Admin (Blue, Teal) | 8.2 / 12.5 | 20.4 / 21.3 | Marginal under deuteranopia, light only. |
| Admin and Rest (Teal, Violet) | 7.0 / 16.0 | 15.5 / 22.6 | Marginal under deuteranopia, light only. |

Every other pair is 10 or more in every cell.

What carries these pairs apart is the glyph: brain versus cup (`brain.head.profile`, `cup.and.saucer.fill`), people versus house (`person.2.fill`, `house.fill`), tray versus runner (`tray.full.fill`, `figure.run`). The silhouettes differ strongly. That is why the symbol fallback must be drawn at full ink contrast and not the spine tint (6.2), and why the glyph slot must never be dropped at a density that has room for it. At `titleOnly` the glyph is 11 pt; for a 15 minute block of a weak pair a colour-blind viewer relies on the glyph and the title.

Recommendation: do not retune the six built-in colours. The palette document reached the same view and the owner has no colour-vision deficiency on record. If it ever matters, the cheapest move is changing Rest (Violet) toward a warmer hue, since Blue and Violet is the worst pair. That is a palette change and needs a re-measure, so it is out of scope here.

## 5. Contrast of the chip text

Ratios are WCAG 2. Hand arithmetic, plus or minus 0.05.

### 5.1 On a block fill

| Text | Light | Dark | Floor |
|---|---|---|---|
| `inkPrimary` on the six built-in fills | 10.6 (Violet, worst) to about 11.8 | 7.4 (Green, Pink worst) to about 8.3 | 4.5 |
| `onFillSecondary` on the six built-in fills | 5.3 (Violet, worst) to 5.9 | 4.8 (Green, Pink worst) to 5.4 | 4.5 |

The light worst case is the token document's own figure; I re-derived the secondary line for all six in both modes. Dark `onFillSecondary` on Green (4.81) and Pink (4.83) has only 0.3 of margin. The two palette-only fills Gold and Lime are not built-ins and are covered by the token document and the palette tests.

### 5.2 On a fixed meeting fill

| Text | Light | Dark | Floor |
|---|---|---|---|
| `inkPrimary` on `meetingFill` | 14.9 | 12.9 | 4.5 |
| `inkSecondary` on `meetingFill` (title, time, lock) | 7.5 | 5.8 | 4.5 for text, 3 for the lock |

Both from design-tokens section 5. Note a fixed meeting's title is therefore quieter than a block's by 7.4 versus 14.9 in light and 5.8 versus 12.9 in dark, which is the intended hierarchy and still above 4.5.

## 6. Corrections to earlier documents

### 6.1 `titleOnly` vertical padding is 2, not 4

`design-tokens.md` section 2 maps the `titleOnly` vertical padding of 2 to 4. A `titleOnly` chip can be as short as `minimumBlockHeight`, 20 pt. A `.caption2` line is about 13 pt, so 4 pt of padding top and bottom leaves 12 pt for a 13 pt line and clips the title. This spec keeps 2 for `titleOnly` only, as a second recorded exception beside the 0 title gap. The 4 stays for `full` and `single`. (Line height is the system's approximate figure, not measured; E3 should confirm.)

### 6.2 A spine-tinted symbol on its own fill fails 3:1

`CategoryGlyph` draws the fallback symbol with `style.spine` (`Emoji.swift:76`). On a chip that puts the spine colour on its own light fill. I computed three light swatches: Orange spine `#D26428` on `#FAC8A0` is 2.5:1, Teal `#1E8C96` on `#A0DCE6` is 2.6:1, Green `#3C965A` on `#AADCAA` is 2.4:1. All under 3:1 for a non-text glyph. Hence 1.3: on a chip the fallback symbol is `inkPrimary`. The emoji path is unaffected (emoji bring their own colour).

## 7. The reserved "done" state (for A3a, issue #25)

A3a stores the marker in the event token, so the chip receives a Boolean. The chip must be built by E3 so that this is the only thing A3a changes.

### 7.1 Treatment

| Part | Not done | Done |
|---|---|---|
| Glyph slot | category glyph | `checkmark.circle.fill`, same slot size and the same size as the glyph it replaces, `inkPrimary` |
| Title | `chipTitle`, `inkPrimary` | same style and weight, `onFillSecondary`, strikethrough (1 pt, same colour) |
| Time | `micro`, `onFillSecondary` | unchanged (no strikethrough) |
| Fill, border, spine | unchanged | **unchanged** |
| Edge | solid | solid (a done block must never look like a meeting) |
| VoiceOver | "title, category" | "title, category, done" |

Three channels carry "done": a shape (the check), a type treatment (the strikethrough) and a lower ink level. None is colour alone. Fill, border and spine staying put means identity (which category) is untouched and the layout cannot shift, so no density changes.

Why the fill is not faded: fading a fill toward canvas moves it toward `meetingFill`, which is the thing a block must never be confused with, and the Health fill is already at 9.3 from `meetingFill` under deuteranopia in light mode. A done block is told from a meeting by the solid edge, the spine and the check versus the lock, and it keeps the same fill-to-meeting distance as before.

### 7.2 Contrast, light and dark

| Part | Light | Dark | Floor | Result |
|---|---|---|---|---|
| Title, `onFillSecondary` on the six built-in fills | 5.3 to 5.9 | 4.8 to 5.4 | 4.5 | pass; dark margin on Green and Pink is 0.3 |
| Check, `inkPrimary` on the fill | 10.6 and up | 7.4 and up | 3 (non-text) | pass |
| Strikethrough line, same colour as the title | 5.3 and up | 4.8 and up | 3 | pass |

The strikethrough crosses the title glyphs, which reduces legibility; it is a 1 pt line over a title that stays at 4.5 or better, and the time line below is untouched. If a phone check shows a struck 11 pt `titleOnly` title is unreadable, drop the strikethrough in `titleOnly` only and keep the check and the lower ink, which already make two channels. That decision is for CP2, not now.

### 7.3 What E3 builds so that A3a is small

Draw the glyph slot from one value:

```swift
enum ChipMark {
    case category(CategoryStyle)   // block
    case lock                      // fixed meeting
    case done                      // reserved; A3a wires it
}
```

and let `BlockChip` take `isDone: Bool` (default `false`) that only changes two things: which `ChipMark` the slot receives and whether the title uses `onFillSecondary` with `.strikethrough()`. E3 should render `isDone` in a preview and a test so the state exists before A3a. A3a then reads the token marker and passes it in. Nothing in the density layouts needs to change.

## 8. Handoff checklist for E3

- Block: `fill`, `border` (solid), spine 4 pt, all opaque from the category record; text `inkPrimary` and `onFillSecondary`.
- Fixed meeting: `meetingFill`, dashed `meetingEdge`, no spine, `lock.fill`, text `inkSecondary` including the time line (replaces `.tertiary`).
- Glyph slot per 1.3 and 1.4; symbol fallback in `inkPrimary` on a chip.
- `titleOnly` vertical inset 1, `single` threshold 30, `full` 47 (measured in E3, 2026-12-14).
- Spacing inside the chip on the scale: inset 8, gap 4.
- `ChipMark` and `isDone` as in 7.3.

## 9. The old grey-blue Admin value

`BlockCategory.swift:72` still holds Admin's old grey-blue, `(0.40, 0.44, 0.54)` light and `(0.66, 0.71, 0.82)` dark, in the private `components` table. Nothing reads it. `components` is read only by `BlockCategory.tint` (`:79`), and a grep of every `.swift` file in `Blockey/` and `BlockeyTests/` finds no caller of `tint` on a `BlockCategory` (the other hits are local `let tint = style.spine` variables and `.tint(Self.swipeTint)` modifiers). The tests that touch `BlockCategory` compare `title`, `emoji` and `symbolName` only (`CategoryCatalogTests.swift:28-38`) and the slot order (`CategoryPaletteTests.swift:19-25`). Admin draws Teal from `CategoryPalette` slot 2. So no pixel and no test uses the grey-blue. It is dead code; recommended removal is `components` and `tint` (`BlockCategory.swift:65-85`). Keep `import SwiftUI` or update the comment at `CategoryCatalog.swift:71`, which says the copy exists because that file imports SwiftUI.

## 10. Open questions

1. **Meeting spine.** I dropped it. If the owner wants a mark that survives a very narrow overlapping column, the alternative is a 4 pt spine in `meetingEdge` colour. I recommend no spine, because the spine is the strongest "this is a block" cue and a second grey spine would dilute it.
2. **Strikethrough in `titleOnly`.** Recommended on; reversible after the phone check at CP2.
3. **Thresholds for Dynamic Type.** The 28 pt `single` threshold is for default size. E4 owns the scaled version.
4. **Weak colour-vision pairs.** No colour change recommended (section 4.4); revisit only if the owner reports confusing Blue and Violet.

# ADR 008: Task completion, and the rollover design it leaves for A3b

Status: **accepted** 2026-12-14. The owner accepted the recommendation for every open question
(1 to 10) without change. The architect grepped every mechanism named here against the code on
`sprint-2` after the QA revision. At acceptance the lead re-read every `file:line` reference
against e61e450, once E7 had landed: every file and symbol was found, and the two line numbers
that had moved (`TodayView.swift` Clear menu, `TimelineCanvas.swift` `isDone`) were corrected.
Line numbers will drift again; re-grep when building. Revised 2026-12-14 after QA review: every QA note is
resolved in the Decision sections (see "QA review notes" for the map).
Date: 2026-12-14
Story: A2 (issue #24). Builds: A3a (#25, mark done and Undo), A3b (#26, rollover, next sprint).

Owner decisions (2026-12-14), fixed, recorded in `docs/sprint-2-plan.md` section 2:
1. A placed block's done state is a marker in its `blockey://` token, beside `t=` (the plan's
   option a). No new store, no reconciliation pass.
2. Rollover is split out as A3b (#26) and moved to the next sprint. This ADR still decides its
   design, so A3b can build from it.
3. Reflow is out of scope. Nothing here frees, moves or repacks time.
4. Manual edits may overlap a fixed event and show an overlap marker. Automatic placement never
   overlaps.

## Context

CLAUDE.md gap 2: "`completedAt` has no writer, so `isDone` is always false and there is no
completion, rollover, or reflow." Checked on `sprint-2` (09f9ec6) on 2026-12-14. Paths are under
`Blockey/` unless they start with `BlockeyTests/` or `docs/`. Line numbers will drift; re-grep.

### What the code does now

- **`completedAt` has no writer.** `TaskItem.completedAt` (`Models/TaskItem.swift:17`) is set
  only by the initialisers (`:53` sets nil, `:80` copies a snapshot). `isDone` (`:99`) is
  therefore always false. `TodayView.openTasks` already filters on it (`Views/TodayView.swift:153`),
  and the inbox list (`:231`, `InboxTray` has no query of its own), the inbox badge (`:759-767`)
  and every planner call (`:948`, `:970`, `:995`, `:1019`, `:1052`) take `openTasks`. So a done task leaves
  the inbox, the badge and every planning input with no further change. Two other readers fetch
  every task and would count done ones: the category archive prompt
  (`Planning/CategoryStore.swift:53-59`, "move the N inbox tasks") and the restore warning
  (`Views/SettingsView.swift:224`). The first must filter done tasks in A3a; the second is right as
  it is, because restore deletes done tasks too.
- **A placed block has no task behind it.** `DayPlanner.place` writes the block, then deletes the
  `TaskItem` (`Planning/DayPlanner.swift:708-721`, delete at `:718`). `fillDay` does the same
  (`:688`). The only trace of the task is `t=<uuid>` in the block's token, and nothing reads that
  id back except Clear (below). So `completedAt` can only ever cover an inbox task that was never
  placed.
- **`returnToInbox` deletes the event and mints a new task** with a new id
  (`DayPlanner.swift:764-774`, delete at `:767`, new `TaskItem` at `:768-771`). It does not reuse
  `token.sourceTaskID`.
- **`clear` turns every removed block with a `t=` into a new open inbox task**
  (`DayPlanner.swift:654-662`). It has no past-day guard: `stamp` and `replace` refuse a past day
  (`:489`, `:534`, ADR 007 addendum), `clear` does not, and the More menu offers "Clear the day"
  whenever the day has blocks, past days included (`TodayView.swift:774-777`).
- **The token keeps what it does not own.** `BlockToken.init?(url:)` parses `c` and `t` and keeps
  every other query item, in order, in `unknownQueryItems` (`Calendar/BlockToken.swift:79-89`,
  filter at `:88`). The writer emits `c`, then `t`, then the unknown items (`:95-110`, `:107`). So
  **today's build already round-trips a `d=1` it does not understand.** Nothing in `Blockey/` or
  `BlockeyTests/` uses a query item named `d` or `r` (grep of `URLQueryItem(name:`, 2026-12-14).
- **The only url rewrite is the category path.** `CalendarService.update` rewrites the url only
  when a slug is passed (`Calendar/CalendarService.swift:427-436`), through
  `replacingCategorySlug`, which keeps id, `t` and unknown items. Time and title edits leave the url
  alone. `update` refuses non-editable blocks (`:417`).
- **`BlockWriting` has no update method** (`Planning/BlockWriting.swift:43-80`). ADR 007 kept
  `update` out deliberately, to be added when a `Planning/` caller needs it.
- **Undo does not know about completion.** The plan says "`UndoRecord.completedAt` already exists,
  `DayPlanner.swift:58`". It does not. Line 58 is `TaskSnapshot.completedAt` (`:58-60`), captured so
  a reinserted task keeps whatever `completedAt` it had. `UndoRecord` (`:281-324`) covers stamp,
  Start over and Fill day only, and has no completion field.
- **Backup cannot carry a done task.** Export filters done tasks out (`Models/Backup.swift:110`),
  and `BlockeyBackup.Task` (`:72-84`) has no `completedAt` (and no id or `createdAt`). Restore
  inserts every task as new and open (`:253-260`).
- **The streak counts adds, stored in SwiftData.** `recordActivity` (`DayPlanner.swift:757-760`)
  records the day of every add, from every add path and no removal path. `Streak`
  (`Scheduling/Streak.swift:109-147`) is pure over those days. The one-time seed reads the
  **creation dates** of Blockey events (`CalendarService.swift:249-257`, `StreakSeed` at
  `Streak.swift:151-165`) and runs once ever, guarded by `hasSeededStreakHistory`
  (`Planning/StreakStore.swift:51-66`, `:55`). Deleting events therefore hurts the streak only after
  the app is deleted, when the seed runs again.
- **Title suggestions read past Blockey events** (ADR 006), keyed on the title, through
  `BlockHistory.sample` (`Calendar/BlockHistory.swift:45-66`; ADR 006 put this mapper in
  `Catalog/`, the code has it in `Calendar/`). Anything that deletes past events erases history.
- **The chip is ready.** E3 built `BlockChip.isDone` (`Views/TimelineCanvas.swift:544`, used at
  `:554`, `:571`, `:600-601`) and `ChipMark.done` (`Views/ChipMark.swift:12-18`), per
  `docs/ui-spec-chip-anatomy.md` section 7. The call site does not pass it yet
  (`TimelineCanvas.swift:320`). Wiring it is A3a's one-line view change.
- **A done block is still busy.** `DayContents.busy` is every block's range
  (`Calendar/Block.swift:135`). That stays true under this ADR; freeing a done block's time would be
  reflow.

### The constraint

**Correctness of the user's record of work, with no second store.** The owner has fixed where done
lives. What remains is to make that marker behave predictably under every path that already rewrites,
deletes or recreates events (Clear, Undo, Calendar.app edits), and to design rollover so it never
destroys the history that suggestions and the streak seed read. Speed matters less: A3a is one
sprint story and A3b waits a sprint.

## Options

Only items without an owner decision get options here. Where done lives is decided (option a); the
rejected alternatives were (b) keep the task alive after placement, which needs gap 1's
reconciliation pass and a `BlockMeta`-like record, and (c) insert a done `TaskItem` snapshot, which
is a SwiftData copy of calendar data (ADR 001's option B in miniature).

### Marker value: `d=1` or a timestamp

- `d=1`. Costs: the moment of completion is not recorded. Buys: nothing to format, no time zone, no
  Buddhist-calendar trap, the shortest visible clutter in the URL field.
- `d=<epoch seconds>`. Costs: a number the user sees in Calendar.app, and a value nothing reads.
  Buys: "when", for a future statistic.
- **Nothing in A3a, A3b or the streak reads the completion time.** So `d=1`, with a parse lenient
  enough that a later build can switch to a timestamp without breaking this one.

### What Calendar shows for a done block

- Title unchanged; only the URL field gains `&d=1`. Costs: Calendar.app, the Lock Screen and the
  Watch do not show done. Buys: one source of truth.
- Title prefix ("✓ "). Costs: see Decision 2; it is decisive against.
- A line in `notes`. Costs: `notes` is the user's field (ADR 002 section 4); a second source of truth
  that the user can half-delete. Rejected for the same reason ADR 002 rejected `notes` for the token.

### Rollover: return to the inbox, stay, or ask

- Return the work to the inbox by deleting the block (`returnToInbox`). Costs: erases title history
  and, after an app deletion, streak seed days; loses the record of what was planned.
- **Return the work to the inbox and keep the block**, marked as rolled. Costs: the past block and
  the new task both exist; a second marker in the token. Buys: history kept, idempotent by reading
  the calendar.
- Stay: leave undone past blocks where they are. Costs: undone work is invisible unless the user
  scrolls back a day. Buys: zero code.
- Ask each morning. Costs: a prompt every day is friction in the one minute the app is used. Buys:
  nothing an Undo banner does not.

## Decision

### 1. Where done lives

**A block's done state is `d=` in its token. An inbox task that was never placed uses
`completedAt`.** These never describe the same thing at once, because a placed task has no
`TaskItem` and an inbox task has no block.

Token syntax:

```
blockey://block/<uuid>?c=<slug>&t=<source task uuid>&d=1
```

Parse rules (`Calendar/BlockToken.swift`, the only file that knows the format):
- `d` joins `c` and `t` as a known item. The **first** `d` item wins, as for `c`; later duplicates
  are dropped on rewrite.
- **Done** when that value, trimmed, is non-empty and is not `0`. Absent, `d` with no `=`, `d=`,
  whitespace and `d=0` all read as not done.
- **The raw value is kept, and an unchanged done state is written back verbatim.** Any rewrite that
  does not change the done state (a category change through `replacingCategorySlug`, a token
  carried by Undo) writes the first `d` item exactly as it was read, including `d=0`, `d=` and a
  later build's `d=<timestamp>`. This is the rule `c=` already follows (`update` leaves a slug this
  build does not know untouched, `CalendarService.swift:425-426`), and it is what lets an older and
  a newer build alternate on the phone.
- **Only a change of done state made by this build normalises `d`.** Marking done emits `d=1`.
  Marking not done removes the `d` item entirely (never writes `d=0`). A request that matches the
  state already read (marking a `d=0` block not done, or a `d=<timestamp>` block done) changes
  nothing and writes nothing.
- Accepted cost: unmarking and re-marking a block that carried a foreign `d=<timestamp>` leaves
  `d=1`. The timestamp is lost only through two deliberate taps.
- Order on write: `c`, `t`, `d`, then unknown items. A token with no `d` writes byte-for-byte what it
  writes today.

Which blocks can be marked done:
- Any **editable** block in the Blockey calendar, past, present or future. Done means the user says
  so; Blockey does not judge the clock.
- **Not** a block `Block.isEditable` rejects (recurring, all-day, 24 hours or longer,
  `Block.swift:93-97`). `update` already refuses them, and every occurrence of a recurring event
  shares one url, so marking one would mark all.
- **Not** a fixed event. It has no token, and it is not the user's work.
- A **tokenless** block whose URL field is empty gets a fresh token with **no slug** and `d=1`, the
  same precedent as ADR 007's tokenless Undo. Its identity changes once; losing or gaining a token is
  cosmetic (ADR 002). One whose URL field holds something else is refused (step 5 below).
- **Marking done rewrites the event in place** (one save of the url). It never deletes and
  recreates, because a recreated event gets a new `creationDate`, which the streak seed reads.

How marking done is written: `BlockWriting` grows **one** method, **set done on the live event**.
The caller passes the block it has on screen and the wanted done state, never a token. The method:
1. Finds the event the way `update` does (`event(for:)`, `CalendarService.swift:585-595`: event
   identifier first, then token).
2. Judges editability **from the live event**, not from the snapshot's `isEditable`, and refuses a
   non-editable one, writing nothing.
3. **Re-reads the live url and changes only `d`.** Id, slug, `t`, `r` and unknown items are taken
   from the live url, so a category or `t=` edit made in Calendar.app since the timeline loaded is
   kept. It never writes the snapshot's token.
4. If no event is found, or the snapshot had a token and the live url **parses as a Blockey token
   with a different id**, it treats the block as **not found and writes nothing**. The block on
   screen is stale; the refresh after the throw shows the truth. A live url with no token at all is
   not this case: it goes to step 5, so a block whose token was stripped is handled as tokenless.
5. If the live event has **no url**, marking done mints a fresh token with no slug and `d=1`;
   marking not done writes nothing. If the live url is **present but not a Blockey token** (a link
   the user pasted into the URL field), it refuses and writes nothing: minting a token would destroy
   the user's link. Open question 10.
6. If the requested state equals the live state, it writes nothing and succeeds.
7. Saves once, in place, and returns the block as written.

It lands in `CalendarService`, `FakeBlockWriter` and a test together (ADR 007's growth rule), and
the fake mirrors every step above. `DayPlanner` gains the two completion actions and calls it.
Reason for routing a single-store change through `Planning/`: completion touches Clear's and Undo's
rules, and those are tested against the fake.

Why not a general "replace the token" method: the block on screen can be up to a refresh behind a
Calendar.app edit, and `update` has the same lost-update shape today for its category path
(`CalendarService.swift:428` builds from `block.token`, the snapshot). A replace method would copy
that bug into every completion tap. `update` itself is not changed by this ADR.

**When Calendar.app edits the event** (ADR 002 section 2, extended):

| What the user does | Result |
|---|---|
| Edits time, title, notes or alarms | url untouched, done survives. |
| Clears the URL field | Block is tokenless: not done, default category, no task link, never rolled over (A3b requires a token). Marking it done again mints a fresh token. |
| Hand-edits the URL and removes `&d=1` | Reads as not done. A3b may roll it over; the worst case is a duplicate task, which the Undo rule already accepts. |
| Duplicates the event | The copy carries the same token, including `d`. Same as ADR 007's duplicate case. |
| Moves it to another calendar | It becomes a fixed event (`Block.swift:73-76`); done is ignored. |
| Makes it recurring | Non-editable; every occurrence reads the series' done state; Blockey cannot toggle it. |
| Deletes it | The done state goes with it. See section 4. |

This is ADR 002's accepted degradation, unchanged in kind: losing the marker is a wrong tick, never
a crash and never lost work.

**iCloud survival of `d=` is reasoned, not measured.** The 2026-11-04 probe (ADR 002 addendum)
verified the id, a Thai `c=` and `t=` through iCloud and an outside edit. `d=1` is one more ASCII
query item in the same field, so the risk is low, but it has not been observed. Recommended: add
`d=1` to the debug probe (`Calendar/TokenProbe.swift`) in A3a, and run it on the phone at CP6.

**Inbox task done:** `completedAt` is set from the planner's clock. The task leaves the inbox and
every planning input through the existing `isDone` filter. Reopening sets it back to nil. Done
tasks stay in SwiftData; they are small and nothing purges them in A3a.

### 2. What Calendar shows for a done block

**Nothing changes except the URL field.** The title, notes and alarms stay as they were. The
timeline shows done with the chip anatomy spec's treatment (check mark, struck title, lower ink,
fill unchanged), and VoiceOver says "done".

Why no title prefix, in order of weight:
1. **It forks the title history.** `BlockHistory` and `TitleKey` key suggestions on the title, so
   "✓ Deep work" and "Deep work" become two keys and the done one would be offered as a suggestion.
2. **It leaks into the inbox.** `clear` and `returnToInbox` copy `block.title` into the new task
   (`DayPlanner.swift:655`, `:768`), so the prefix would ride into task titles, and from there into
   new blocks.
3. **It is a second source of truth that disagrees with the first.** The user can delete the prefix
   in Calendar.app and leave `d=1`, or the reverse. Every reader would need a rule for which wins.
4. **Other people see it.** On a shared calendar, or on an event someone else can see, the prefix
   publishes the user's progress. It also survives the user's own retitle, so it cannot be "just a
   label".

Cost accepted: Calendar.app, the Lock Screen and the Watch do not show done. Blockey is where done
is read. Alarms are left alone in A3a, including on a block marked done before it starts (open
question 3).

### 3. Rollover (design for A3b, not built in sprint 2)

**Undone past work goes back to the inbox, and its block stays on the calendar, marked rolled.**

Which blocks qualify. All of these must hold:
- In the Blockey calendar, editable (`Block.isEditable`), with a parseable token.
- The token has a `t=` (it came from a task, through place or Fill day). Template rows and New
  block sheet blocks have none (`stamp` at `DayPlanner.swift:573`, `addBlockIfFree` at `:747` pass
  `sourceTaskID: nil`), so they do not roll over; they were plans, not queued work. Open question 1.
- Not done (`d` reads not done) and not already rolled (`r`, below).
- **Ended at or before the start of today**, by `calendar.startOfDay(now)`. A block that ended
  earlier today does not roll: the user can still tick it off today. A block that crosses midnight
  into today does not roll.
- **Started on or after the later of** seven calendar days before today (calendar-day arithmetic,
  as `BlockHistory.windowStart` does, never `7 * 86_400`) **and the rollover epoch.**

The rollover epoch is the moment rollover first ran on this install. Without it, A3b's first run
would roll back every placed task of the past week, because before A3a no block can carry `d=1`.
Rules:
- **First run** (no epoch stored), with calendar access granted: store `now` as the epoch and roll
  nothing, whether or not the Blockey calendar exists yet (with no calendar there is nothing to
  roll, so storing it is harmless).
- **Calendar access denied or not determined: store no epoch** and no last-run instant, and do
  nothing. The first run with access is then the real first run.
- **An epoch later than `now`** (the clock was ahead when the epoch was stored and has since been
  set back): the window is empty, so nothing rolls and nothing throws. The epoch is **not
  rewritten**: moving it earlier could let pre-A3a blocks roll. In practice the due gate below
  already keeps the pass from running in that state, because the last-run instant is written with
  the epoch and is just as far ahead; the empty window is the second guard, tested in the pure
  window function. Either way rollover stalls for the size of the clock's error and resumes on its
  own once the clock passes the stored instant. Accepted: a phone whose clock is wrong by days has
  bigger problems than a skipped morning.
- After a reinstall the epoch is gone and the first run stores a new one, which again can only roll
  back less.

Storage: **two plain `UserDefaults` keys of their own**, `rolloverEpoch` for the epoch and
`rolloverLastRun` for the last-run instant (below), both stored as dates, owned by a small store
in `Planning/` in the manner of `StreakStore`, read and written outside SwiftUI. They are **not** `SettingsKey` entries and not `@AppStorage`, because no
view reads them; the precedent is `blockeyCalendarID` (`CalendarService.swift:60-61`). **Backup
excludes both.** `BlockeyBackup.Settings.read` and `write` are an explicit allowlist
(`Models/Backup.swift:329-356`), so they are excluded by construction; A3b adds them to the "Not
carried" list in the comment at `Backup.swift:54-61` and a test pins that a restore neither reads
nor writes them. A restore therefore leaves the device's epoch where it was, which is right: the
epoch describes this install's calendar, not the backup's tasks.

What happens to a qualifying block:
- A new `TaskItem` goes on top of the inbox with the block's title, its duration from the range and
  its slug from the token, falling back as `returnToInbox` does.
- The block stays where it is and its token gains **`r=1`**, parsed by the same rules as `d`
  (first wins, non-empty and not `0` means rolled, raw value kept). It must be **a separate key**:
  under the lenient `d` rule, any rollover value in `d` would read as done.
- The event is never deleted, so title suggestions and the streak seed are untouched. That is the
  answer to "returnToInbox deletes the event": rollover does not call it.
- **This deliberately breaks the invariant in `place()`'s comment** (`DayPlanner.swift:714-716`,
  "there is never a task and a block representing the same thing at once"). After rollover a past
  block and an open task do represent the same work. The rolled marker is what makes that safe:
  Clear keeps the block and Return to inbox refuses it (section 5), so the block can never produce
  a second task. A3b updates that comment.
- **A rolled block later marked done leaves its inbox task open.** There is no link from the task
  back to the block (the new task has a new id, and adding a field for it would be a new
  cross-store link). Recommended: accept it; the user marks the task done too, or deletes it.
  Open question 9.

Write order, and why it reverses ADR 007's rule. ADR 007 says the calendar step goes first and asks
for a written reason to do otherwise. This is the reason. If the marker were written first and the
app died before SwiftData autosaved, the work would be in neither place, which breaks the governing
rule: **work must never end up in neither store; a duplicate is the acceptable failure.** The pass
holds, in memory, the pairing of each inserted task's id with its block's token id and day.

1. Insert every task, then **save the context explicitly.**
2. **If that save throws:** delete every inserted task from the context at once, before anything
   else can autosave them (the SwiftData twin of the `reset()` comment at
   `CalendarService.swift:482-485`), and **write nothing to the calendar.** No banner, no Undo
   record, no last-run instant. The blocks are untouched, so the next appearance tries again.
3. Stage every `r=1` write and commit once. Each write follows the live-event rule of Decision 1:
   re-read the url, change only `r`, refuse a block that is no longer editable.
4. **If the commit throws, the ADR does not assume nothing landed.** EventKit's `commit` is not
   documented as atomic, and a partial landing is possible. (`BlockWriting.swift:62-63` makes the
   same unproven "throws having changed nothing" claim for `applyUndo`; that claim is noted here,
   not redesigned.) Recovery:
   - `reset()` the store, then **re-read each paired block by token** over the window, from the
     live calendar.
   - **Delete a task only if its block was found and reads back without `r=1`.** That block is
     untouched, so it will roll again tomorrow; the task is redundant and goes.
   - **Keep the task** if its block reads `r=1` (it landed; deleting the task would leave a marked
     block and no task, work in neither store), if its block was not found (deleted or token
     stripped since; the task may be the only record), or if the re-read itself failed. A kept task
     whose block did not land is a duplicate, the accepted failure.
   - If any task was kept, the banner and Undo record cover exactly those, and the last-run
     instant is written. If none was kept, nothing landed: no banner, no last-run instant, and the
     next appearance tries again, as after a failed save.
5. A crash between steps 1 and 3 leaves saved tasks and unmarked blocks, which the next run rolls
   again: a duplicate, the accepted failure.

The re-read needs **per-token rolled state, not presence.** `existingTokenIDs` reports only that a
token exists, and returns an empty set on failure (`BlockWriting.swift:66-69`), which here would
read as "not rolled" and delete tasks whose marks landed. So the A3b read must distinguish three
answers per token (found rolled, found not rolled, not found) and report a failed read as a
failure, never as an empty result. A3b adds two `BlockWriting` members, protocol, service and fake
together: **set rolled on live events** (a staged batch, by token, over a range, taking the wanted
state so Undo can use it too) and **read rolled state by token** (the three-way read). The fake
gains a switch that lands the first N writes and then throws, so the partial case is tested.

When it runs: on the **first appearance of Today in a civil day**, including the first foreground
after midnight, and at no other time; only with calendar access. **Never on
`.EKEventStoreChanged`**, so gap 5 is not made worse. Running it again would be harmless, because
`r=1` makes it idempotent; the once-a-day limit is about the banner, not correctness.

The due check is a pure function in `Scheduling/`: it takes the last-run instant (or none), `now`
and a `Calendar`, and answers whether rollover is due. Rules:
- **The last run is stored as an instant**, not as a `CivilDay`. Both civil days are derived under
  the injected calendar at compare time. A stored `CivilDay` would carry its calendar's year
  numbering, so a switch between the Buddhist and Gregorian calendars (this Mac's
  `Calendar.current` is Buddhist) would compare unlike years.
- **No last run: due.**
- **Due when `now` falls on a later civil day than the last run.** Not "a different day": with the
  clock set back, the last run reads as in the future, and the pass stays silent until the clock
  passes that day, consistent with the future-epoch rule above. The cost is at most the clock's
  error in missed mornings.
- The last-run instant is written when a pass completes (including a first run that only stores the
  epoch, a run with nothing to roll, and a commit failure that kept at least one task), never after
  a failed save, a commit failure that kept nothing, or while access is denied.

What the user sees: a banner, "3 unfinished tasks are back in your inbox", with Undo. The record is
a new kind beside `UndoRecord`, on the same single-use rule, holding each pair's task id, token id
and block day. Known trap: a new banner drops a pending Undo record, so rollover runs only at that
first appearance, before the user has done anything that offers an Undo, never in the middle of a
session.

**Rollover Undo order: the calendar first, then the tasks.**
1. Pick the pairs to undo: those whose task still exists, is still in the inbox and is not done. A
   pair whose task was placed or completed since is left entirely alone: its block keeps `r=1`.
   Clearing `r=` there would make the old block roll again tomorrow, a second copy of work already
   placed or finished.
2. **Clear `r=` on those blocks** through the set-rolled batch, found by token within **7 days
   either side of each pair's recorded day**, the window Fill-day Undo uses
   (`existingTokenIDs(..., days: 7, ...)` at `DayPlanner.swift:877`). The record's day is used
   whatever day is on screen, so a rolled block the user dragged to another day is still found.
3. **If that commit throws, delete no task.** Same recovery shape as the forward pass: `reset()`,
   and no task deletion follows. Blocks whose `r=` was cleared before the failure will roll again
   tomorrow: a duplicate, the accepted failure. The record is spent and the banner says Undo could
   not finish.
4. Then delete only the picked tasks whose block the batch reports as found and cleared. A task
   whose block was not found (deleted or stripped in Calendar.app since) stays: it may be the only
   record of the work. The banner says how many stayed, as Fill-day Undo does for its unaccounted
   tasks.
5. A crash between steps 2 and 4 leaves unmarked blocks and their tasks: a duplicate, accepted.

Deleting the tasks first would be the wrong way round: if the calendar step then failed, the block
would keep `r=1` with its task gone, which is work in neither store.

Not decided here: how a rolled block looks on the timeline. It is an undone past block; whether it
gets its own mark is the designer's call in A3b.

### 4. Gap 1: what completion does and does not fix

**Completion does not fix gap 1, and does not make it worse.**

- Deleting a placed block in Calendar.app still loses the task from both stores. The `TaskItem` was
  deleted at placement (`DayPlanner.swift:718`); the event was the only record. Nothing in this ADR
  brings it back.
- A done block deleted in Calendar.app loses its done state with it. That is consistent: there is no
  second record to dangle.
- Rollover cannot recover a deleted block, because it reads events. It recovers only work whose
  block still exists and is undone.
- Completion adds **no** link between the stores. Done for blocks is in the event; done for inbox
  tasks is on a task that has no block. So there is nothing new for a reconciliation pass to repair,
  and A3a does not need gap 1's pass first.
- A3a pins the current behaviour with a test, so a later fix is a deliberate change: a placed block
  deleted outside Blockey leaves the inbox unchanged.

### 5. Backup v2 and Undo

**Backup: no change. The format stays version 2.** Done tasks are still not exported, and the
filter at `Backup.swift:110` stays.

Why, under ADR 005's version discipline: adding an optional `completedAt` to `BlockeyBackup.Task`
would decode in today's build and every older one, which would ignore the field and **restore a done
task as open**. That is a silent misread with no version bump to stop it, which ADR 005 forbids
("reinterpreting this one would make an older build misread a newer file"). If done tasks ever need
to travel, that is version 3, so older builds refuse the file. Nothing needs them now: block done
state lives in the calendar and is never in a backup, and done inbox tasks have no reader beyond the
session. Two consequences to know: restoring a backup erases done inbox tasks (restore replaces all
tasks), and the rollover epoch is deliberately not backed up. A3a's acceptance line "done tasks
restore without error" is satisfied trivially, because no v1 or v2 file can contain one; a fixture
test pins that restored tasks are open.

**Undo:**
- **Undoing an inbox completion** uses a new small record in `Planning/`, beside `UndoRecord`: the
  task's id and its previous `completedAt`. Undo writes the previous value back, found by id, on the
  same single-use rule. A task deleted since is reported and nothing is written.
- **Block done has no Undo record.** It is its own toggle: the chip stays on screen, so tapping
  again (or "Mark not done" in the block sheet) is the undo, and marking a block done shows **no
  banner**. That keeps it from dropping a pending Fill-day or stamp Undo. A record with no surface
  would be code no user path reaches, so it is not built. The cost is the one in Decision 1: a
  foreign `d=<timestamp>` toggled off and on comes back as `d=1`. If a block surface is ever added,
  it finds the block by token within the 7-days-either-side window Fill-day Undo uses
  (`DayPlanner.swift:877`).
- **Inbox done shows a banner with Undo**, because the row leaves the inbox and the toggle is gone
  with it. It replaces a pending banner, as every banner does today.
- **Stamp, Start-over and Fill-day Undo leave a block marked done since the action alone.**
  `applyUndo` already leaves non-editable blocks alone (`CalendarService.swift:386-389`); a done block
  joins that rule through the `Block` property below and is counted in `leftAlone`. For Fill day the
  task is then not reinserted, because its block survived (found by `existingTokenIDs`). Otherwise
  Undo would delete finished work and put it back in the inbox as open.
- **Recreated blocks keep their marks.** `UndoDraft.token` is written verbatim through `makeEvent`
  (`CalendarService.swift:309-335`), so `d` and `r` come back with any block Undo recreates, with no
  change.
- `TaskSnapshot.completedAt` stays as it is. Done tasks are never in `openTasks`, so they are never
  placed or filled, but the field keeps Undo honest if that changes.

**A done or rolled block never produces an inbox task.** Today two paths turn a block into an
open task: `clear` for every removed block with `t=` (`DayPlanner.swift:654-662`, on any day
including past ones) and `returnToInbox` for any block (`:764-774`). Applied to a done block they
would reopen finished work; applied to a rolled block (A3b) they would put the same work in the
inbox twice. So:
- **One pure rule, on `Block`.** `Calendar/Block.swift` gains a computed property, "replannable":
  editable, not done, and (from A3b) not rolled. It is derived from `isEditable` and the token, so
  the real init and the fake's memberwise init both get it with no extra input. Clear and Undo use
  the same rule because the question is the same ("may an automatic replanning step remove this
  block?"); if the two ever need to differ, the property splits then. Every caller uses it, and none
  re-derives it:
  - `CalendarService.deleteAllBlocks`, replacing the `isEditable` filter (`CalendarService.swift:472`).
  - `CalendarService.applyUndo`, replacing the `isEditable` guard (`:386`).
  - `FakeBlockWriter.applyUndo` (`BlockeyTests/FakeBlockWriter.swift:131`) and
    `FakeBlockWriter.deleteAllBlocks` (`:188`), so the fake cannot drift from the service.
  - The `kept` count in `DayPlanner.clear` (`DayPlanner.swift:648-650`), as its negation, so the
    count and the delete cannot disagree.
  - The `returnToInbox` refusal below.
- **Clear and Start over leave done and rolled blocks in place**, counted in `ClearResult.kept`,
  like the non-editable blocks of "Skip them". Done work is history, not plan; Clear means "replan
  what is left". Open question 2.
- **Return to inbox is not offered for a done or rolled block, and `returnToInbox` refuses one**,
  having changed nothing. The snapshot is enough here: `d` and `r` are written only by Blockey on
  this phone, and every such write bumps `revision` and refreshes the timeline (a hand-typed `d=1`
  in Calendar.app is the rare exception, and it costs at worst one reopened task). The block sheet
  offers "Mark not done" instead; a user who wants it back
  in the inbox unmarks it first, which is one deliberate step rather than a silent reopen.
- **The "left alone" banner line is reworded; nothing is counted separately.** Today it says the
  blocks "were changed in Calendar" (`UndoOutcome.message`, `DayPlanner.swift:375-377`), which is
  false for a block left alone because it is done. A3a rewords it to cover both causes, along the
  lines of "2 blocks were changed since, so they were left". **No protocol change:** `UndoApplied`
  keeps its shape, and only the doc comment on `leftAlone` (`BlockWriting.swift:28-30`) is widened to
  say "not editable, or marked done or rolled". The line stays a warning (`isWarning`,
  `DayPlanner.swift:396`), which is acceptable: Undo did less than the user asked, and the banner
  should say so. Counting separately would buy a more specific sentence for a case that needs the
  user to mark a block done between an action and its Undo, and would cost a field in `UndoApplied`,
  the service and the fake.

### 6. What the streak counts

**Unchanged: days on which a block was added.** Marking done records no activity; un-marking never
removes a day; rollover writes no block, so it records none.

Why: the owner chose "adds", and changing the definition now would silently change every current
streak. A day where the user only ticked things off is rare in a planning app, and counting it is a
product change, not a completion feature. What this ADR protects instead is the seed: marking done
saves in place (the `creationDate` stays) and rollover never deletes events, so a reinstall still
reseeds the same days.

### 7. Testing seams

Pure code, each with tests before any view uses it:

| Where | What | Inputs and outputs |
|---|---|---|
| `Calendar/BlockToken.swift` | The `d` (A3a) and `r` (A3b) parse and write rules | A url in, a token with done and rolled state and their raw values out; and back. Foundation only, tested with no event store. |
| `Calendar/Block.swift` | Whether Clear or Undo may remove a block ("replannable") | Editable, not done, and (A3b) not rolled. One computed property, called by `CalendarService.deleteAllBlocks` and `applyUndo`, by both `FakeBlockWriter` mirrors, by the `kept` count and by the `returnToInbox` refusal, so none can disagree. Tested on memberwise blocks, no event store. |
| `Scheduling/` (A3b) | Whether rollover is due | Last-run instant (or none), `now`, `Calendar` in; due or not out. Civil days derived under the given calendar; later civil day means due. |
| `Scheduling/` (A3b) | The rollover window | `now`, epoch, look-back days, `Calendar` in; a time range or nothing out (nothing when the epoch is in the future). |
| `Scheduling/` (A3b) | The rollover candidates | Plain facts per event (token id, has `t=`, done, rolled, editable, range) plus the window in; the qualifying token ids out. No EventKit, the way `BlockHistory` takes `EventFacts`. |
| `Planning/DayPlanner` | Mark a block done or not done; complete or reopen an inbox task; the inbox completion Undo record; (A3b) the rollover action, its failure recovery and its Undo | Against `FakeBlockWriter` and an in-memory store. |
| `Planning/BlockWriting` | Set done on the live event (A3a); set rolled on live events as a staged batch, and read rolled state by token, three-way (A3b) | Protocol, `CalendarService` and fake together; the fake mirrors the live re-read, the editable refusal, the stale-id refusal and (A3b) a partial landing. |
| `Planning/` (A3b) | The epoch and last-run store | Two `UserDefaults` keys, injected defaults in tests, as `StreakStore.seedIfNeeded` takes them. |

Tests A3a needs (dates built with `Calendar.current`; this Mac's is Buddhist, so no Gregorian year
is assumed):
- Token: no `d` reads not done; `d=1` done; `d=0`, `d=`, `d` with no value and whitespace not done;
  `d=1734000000` done and written back verbatim; first of two `d` items wins and the second is
  dropped; order on write is `c`, `t`, `d`, unknown; marking a done token not done writes no `d`
  (and never `d=0`); every token
  without `d` writes exactly what it writes today (regression); `d` alongside unknown items and a
  Thai `c=` round-trips; a category change through `replacingCategorySlug` (the path `update`
  uses, `CalendarService.swift:427-436`) keeps `d` and, once A3b adds it, `r`.
- Token, more (added in QA review): `d=&d=1` reads not done (the first `d` wins even when blank, as
  `c` does) and `d=1&d=0` reads done; every `d` item is dropped from `unknownQueryItems`, so none is
  written twice; a future value such as `d=2027-01-01T00:00:00Z` or `d=true` reads done and is
  written back verbatim by a category change; `D=1` (capital) is an unknown item, not done; a
  percent-encoded `d=%31` is checked against the platform's decoding, not assumed; `d=1` on a url
  whose scheme or host is differently cased still parses. Raw-value rule, pinned (QA note 1,
  resolved in Decision 1): a token parsed from `d=0` and then rewritten by a category change
  **writes `d=0` back**, in the `d` position; the same holds for `d=` and `d=<timestamp>`.
- Planner, block: marking done changes only `d` (id, slug, `t`, unknown items, title, range, notes
  and alarms unchanged); marking twice is idempotent and the second writes nothing; not done
  removes `d`; marking a `d=0` block not done writes nothing; a non-editable block and a fixed
  event are refused with nothing written; a block the snapshot calls editable but the live event
  does not (made recurring since) is refused; a tokenless block with an empty URL field gets a
  fresh token with no slug; a block whose URL field holds a non-Blockey link is refused and the
  link is unchanged; a live token id that differs from the snapshot's is treated as not found and
  nothing is written; no activity day is recorded; a done block still counts as busy; marking a
  block done offers no banner and leaves a pending stamp or Fill-day Undo record usable.
- Block toggle as its own undo: a `d=<timestamp>` block marked not done loses `d`, and marked done
  again writes `d=1` (the accepted cost in Decision 1).
- Planner, task: complete sets `completedAt` from the clock and removes the task from `openTasks`;
  reopen clears it; Fill day and stamp never see a done task.
- Mark done against a moving calendar (fake): the block deleted by `userDeletes` before the
  write throws, writes nothing, and records no Undo; the block re-identified by `reidentifyAll`
  is still found by token; a block whose url the user edited in Calendar.app since the timeline
  loaded (category or `t=` changed through the fake) keeps that edit and gains only `d`, rather
  than the stale snapshot's token overwriting it; a block whose token was stripped is handled as
  tokenless; a write that throws leaves the block as it was.
- Completion Undo, day change: QA's case, retargeted to A3b because block completion no longer has
  an Undo record (Decision 5, QA note 2). It now applies to rollover Undo and is listed with the A3b
  tests below.
- Completion Undo (inbox task): restores the previous `completedAt`, so the task is back in
  `openTasks`; a task deleted since is reported and nothing is written; a spent record does nothing.
- Replannable property: an editable not-done block is replannable; done, non-editable and fixed
  are not; `CalendarService` and the fake give the same answer for each (shared fixture).
- Clear: a done block is kept, counted in `kept`, and returns no inbox task; on a past day too.
- Return to inbox: refused for a done block, with nothing deleted and nothing inserted.
- Category archive: the "move N inbox tasks" count excludes done tasks.
- Stamp and Fill-day Undo: a block marked done after the action is left alone, counted in
  `leftAlone`, and the banner uses the reworded line, not "changed in Calendar"; for Fill day its
  task is not reinserted.
- Gap 1 pinned: a placed block removed from the fake outside the planner leaves the inbox unchanged.
- Backup: no setting named for the rollover epoch or the last-run instant is read or written by
  `Settings.read` and `write` (the key names, `rolloverEpoch` and `rolloverLastRun`, are fixed in
  Decision 3, so this test can land in A3a and pass from day one); export still excludes done tasks; `currentVersion` is still 2; the v1 and v2 fixtures
  restore every task open.
- History: a done block is still a title sample with its title unchanged.
- One real-EventKit check on the simulator, inside the existing `#if DEBUG &&
  targetEnvironment(simulator)` gate: mark a block done, refetch, and confirm the raw url ends
  `&d=1` and still parses. Never against the Mac's own calendar.

A3b adds (QA review additions marked +): the first run with no epoch stores the epoch and rolls
nothing (+), and a run while calendar access is denied stores no epoch (+); the 7-day boundary, with
a block starting exactly at the window start qualifying, one second earlier not, and one that
starts before the window but ends inside it not (+), all under `Calendar.current` and under an
injected Buddhist and an injected Gregorian calendar (+); the epoch filter against a block that
starts a minute before the epoch (+); the once-per-civil-day gate, including a stored day written
under a different calendar (+); the epoch set in the future by a clock change rolls nothing and
does not throw (+); a failing explicit save inserts nothing into the calendar and leaves no
pending task (+); a batch that throws after partly landing (fake: some `r=1` written, then throw)
leaves no block marked rolled without a task (+); rollover Undo with a batch failure leaves the
tasks in place (+); and window and candidate tests across a 23-hour and a 25-hour DST day, a block ending
exactly at midnight (qualifies) and one crossing it (does not), the epoch and the look-back limit,
each exclusion (done, rolled, no `t=`, tokenless, non-editable, fixed), a second run doing nothing,
the commit failure deleting the inserted tasks, and rollover Undo.

A3b adds, from this revision: the commit failure deletes **only** the tasks whose block reads back
found and not rolled, keeps those whose block reads `r=1`, keeps those whose block is not found,
and keeps all of them when the read-back fails; a failed explicit save leaves no task in the
context after a later unrelated save, and records no last-run instant; a future epoch is left as stored and
yields an empty window; the due check with no last run (due), the same civil day (not due), the next civil day
(due), and a last run in the future (not due); no epoch and no last-run instant are written while
access is denied; rollover Undo clears `r=` before deleting any task, leaves alone a pair whose task
was placed or completed since (its block keeps `r=1`), keeps a task whose block was not found, and
keeps every task when the clear throws after partly landing; and QA's day-change case, retargeted:
the rollover Undo record holds each block's day, acts on it whatever day is selected, finds the
block by token within 7 days either side, and still clears `r=` after the user dragged the block to
another day.

## Consequences

**Becomes easy**
- Completion needs no second store and no reconciliation pass. A3a is the token rule, one protocol
  method, two planner actions, Clear and Undo adjustments, and a one-line chip wiring.
- Done state survives app deletion, reinstall and restore, because it lives in the calendar.
- Rollover is idempotent by reading the calendar, and keeps every event, so suggestions and the
  streak seed keep their history.
- Today's build already preserves `d=` and `r=`, so a newer and an older build can alternate on the
  phone without stripping each other's marks.

**Becomes hard**
- Calendar.app cannot show done, and a user who edits the URL field can silently unmark a block.
- Every path that rewrites or removes an event (Clear, Undo, set done, set rolled) now has a done
  rule to respect, and the fake must mirror each one. The `Block` property keeps Clear and Undo to
  one definition; the live re-read keeps set done and set rolled from writing stale tokens.
- Rollover's failure recovery depends on a read-back that can say "I could not read". A future
  helper that collapses failure into an empty result, as `existingTokenIDs` does, would quietly
  make recovery delete tasks whose marks landed.
- Rollover is the first action that writes SwiftData before the calendar. A reviewer who knows
  ADR 007's rule will read that as a bug; the comment and this ADR must say why.
- Clear behaves differently on a day with done blocks; the confirmation should name them with the
  other kept blocks.

**Cannot undo**
- `d` and `r` become part of the public token format the moment one is written to an iCloud
  calendar. Every future parser must accept them with these meanings, as ADR 005 says of slugs.
- A tokenless block marked done keeps its new token.

**Escape hatch**
`BlockToken` is still the only file that knows the format. Backing out of completion is to stop
reading `d` (the chip shows nothing) and stop offering the control; existing markers stay in the
URLs, inert, and an older build already treats them as unknown items. If the URL field ever stops
round-tripping, ADR 002's `notes` trailer carries `d` and `r` the same way it would carry `c` and
`t`. Backing out of rollover is to stop running the pass; rolled blocks keep `r=1` harmlessly.

**Size, stated honestly.** A3a is an L: the token rule, protocol growth in three places, the
planner, the Clear and Undo changes, the view wiring and the probe. A3b is M to L, mostly in the
write order and its failure tests.

## Open questions for the owner (all answered 2026-12-14: the recommendation stands for each)

1. **Which past blocks roll over?** Recommended: only blocks that came from a task (they carry
   `t=`). Template and New-block-sheet blocks stay where they are, or a missed "Lunch" lands in the
   inbox every morning.
2. **Clear and Start over with done blocks.** Recommended: leave done blocks in place and say so in
   the confirmation. The alternative, deleting them without returning them to the inbox, erases the
   record of finished work and its title history.
3. **Alarms on a block marked done before it starts.** Recommended: leave them in A3a. Removing them
   means Undo must restore them, and finishing early is rare; revisit after CP6 if it annoys.
4. **Where done inbox tasks go.** Recommended: they leave the inbox with an Undo banner, and there
   is no "Done" list in A3a.
5. **Rollover timing.** Recommended: automatic on the first open of a day, with an Undo banner, not
   a question each morning.
6. **Future blocks.** Recommended: any editable block can be marked done, including one that has not
   started.
7. **Look-back.** Recommended: 7 days. Older undone work is probably abandoned, and a short window
   bounds the fetch.
8. **Clear on past days.** Not part of completion, found while checking it: "Clear the day" is
   offered on past days and `clear` has no past-day guard, so it can delete a past day's history and
   return its tasks as open. Recommended: hide it on past days, as Add my Workday already is, as a
   small follow-up outside A3a.
9. **A rolled block later marked done** (A3b). Recommended: its inbox task stays open and the user
   closes it. Linking the two would need a new field on `TaskItem` pointing at a calendar event,
   which is the cross-store link this ADR avoids.
10. **A block whose URL field holds the user's own link** (found in the QA revision). Marking it done
    needs a token, and writing one would destroy the link. Recommended: refuse, write nothing, and
    have the block sheet say the URL field is in use. Rare in the Blockey calendar, and the
    alternative loses user data silently.

## QA review notes (2026-12-14; QA's notes kept as written, each followed by its resolution)

1. Raw `d` versus "writes no `d`": Decision 1 says an unchanged done state writes the raw value back
   verbatim, and also says not done emits no `d`. A token read from `d=0` satisfies both only if
   one wins. Say which.
   **Resolved (Decision 1):** verbatim wins for an unchanged state, so `d=0` survives a category
   change. Only a change of state made by this build normalises (`d=1`, or no `d`). The token tests
   pin "writes `d=0` back".
2. Block done has no banner, so the block half of the completion Undo record has no caller. Either
   drop it for blocks (the toggle is the undo) or give it a surface.
   **Resolved (Decision 5):** dropped. The completion Undo record is inbox-only. QA's block
   day-change test is kept and retargeted to rollover Undo, the one place a by-token, by-day lookup
   remains.
3. The token-replace method must not write the caller's snapshot token. The block on screen may be
   stale after a Calendar.app edit, and `update` has the same lost-update shape today. Shape it as
   "set done to X on the live event", re-reading the url.
   **Resolved (Decision 1):** the method is "set done on the live event". It re-reads the live url,
   judges editability from the live event, changes only `d`, and writes nothing when the live token
   id differs from the snapshot's. A3b's set-rolled batch follows the same rule. `update`'s own
   lost-update shape is recorded, not fixed, here.
4. "Counts those separately or rewords" for done blocks in `applyUndo` is a choice that changes
   `UndoApplied`. Pick one; rewording needs no protocol change.
   **Resolved (Decision 5):** reworded. `UndoApplied` keeps its shape; only the `leftAlone` doc
   comment and the banner line change.
5. Rollover failure handling must read back, not assume. If `commit` throws after some saves
   landed, deleting every inserted task can leave a block marked `r=1` with no task: work in
   neither place. Delete only the tasks whose block, found by token, did not gain `r=1`. If the
   explicit SwiftData save throws, delete the inserted tasks and write nothing to the calendar.
   **Resolved (Decision 3, write order):** adopted and tightened. A task is deleted only if its
   block is found and reads back without `r=1`; a block not found, or a failed read-back, keeps the
   task. The read-back is a three-way read that reports failure as failure, never as an empty set.
6. Rollover Undo order is unspecified. The calendar step (clear `r=`) must go first, then the task
   deletes, the reverse would leave a marked block and no task if the batch fails.
   **Resolved (Decision 3, rollover Undo):** calendar first, then tasks; a failed clear deletes no
   task. Added: a pair whose task was placed or completed since is skipped entirely, or its old
   block would roll again and duplicate placed work.
7. The trigger ("first appearance in a civil day") and its stored last-run day are not placed. Put
   the due-check in `Scheduling/` as a pure function so it is tested without a view.
   **Resolved (Decisions 3 and 7):** a pure `Scheduling/` due check over the last-run instant, `now`
   and a calendar. The last run is stored as an instant under its own key (`rolloverLastRun`), so a
   calendar switch cannot corrupt it, and "due" means a later civil day. The epoch rules (the first
   run with access stores it, denied access stores none, a future epoch gives an empty window and is not rewritten) and the
   backup exclusion of both keys are in Decision 3.
8. (Architect, same pass.) QA's Clear seam is adopted as one pure `Block` property, "replannable",
   shared by Clear and Undo with every caller named (Decision 5). Where a by-token, by-day lookup
   remains (rollover Undo), it uses Fill-day Undo's 7-days-either-side window.

## Build order

1. `backend-engineer`: token tests for `d`, then the parse and write rule in `BlockToken`. Starts
   now; it changes nothing for tokens without `d`.
2. `backend-engineer`: the "replannable" `Block` property with its tests, then switch
   `deleteAllBlocks`, `applyUndo` and both `FakeBlockWriter` mirrors to it. After step 1, because
   "not done" is read from the token.
3. `backend-engineer`: "set done on the live event" on `BlockWriting`, `CalendarService` and
   `FakeBlockWriter`, with the live re-read, the editable, stale-id and foreign-url refusals, and
   tests.
4. `backend-engineer`: `DayPlanner` mark done and not done, complete and reopen, the inbox completion
   Undo record; Clear keeps done blocks and its `kept` count uses the property; `returnToInbox`
   refuses them; the reworded "left alone" banner line and `leftAlone` doc comment; the category
   archive count skips done tasks; the gap 1 pin test.
5. `backend-engineer`: `d=1` added to the debug token probe.
6. `frontend-engineer` (after E7 merges): pass `isDone` at `TimelineCanvas.swift:320`, the done
   control in the block sheet and on inbox rows, the inbox Undo banner, the Clear confirmation
   naming done blocks, the "URL field in use" message (open question 10).
7. `qa-engineer`: review against this ADR; the simulator EventKit check. Owner: CP6 on the phone,
   including the probe.
8. `architect`: re-grep every mechanism here against the code before this ADR is marked accepted
   (first pass done 2026-12-14; line numbers will have drifted by then).
9. Next sprint, A3b: `backend-engineer` builds the `r` rule and extends "replannable"; the
   `Scheduling/` due check, window and candidates; the epoch and last-run store; the set-rolled
   batch and three-way read on `BlockWriting`, service and fake (with the partial-landing switch);
   then the planner pass and its Undo in the orders above. `designer` decides how a rolled block
   looks; `frontend-engineer` wires the trigger and banner.

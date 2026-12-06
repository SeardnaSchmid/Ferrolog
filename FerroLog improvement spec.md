# FerroLog improvement spec

Nov 11, 2026 · @Andi

## How to use this spec

Each work package (WP) below is self-contained: problem, design, files to touch, acceptance criteria and tests. Implement one WP per pull request, in the order given in the next section.

All references are to the repo `SeardnaSchmid/Ferrolog` at commit `01d8f93` (8 Nov 2026). Line numbers will drift; function names are the stable anchor. The spec comes from reading the code, not from running the app, so confirm each stated problem with a failing test before fixing it.

### Codebase orientation

| File | What lives there |
| --- | --- |
| `lib/model.dart` | `Exercise` (plan), `Workout`, `ExerciseLog`, `Session`, `Store` (persistence, `finishSession`, `historyOf`), exercise catalogue and aliases, `estimated1rm`, `trendOf` |
| `lib/session.dart` | `SessionPage`: live logging, rest timer, timed holds, weight sheet, `restAlert`, `keepScreenOn` |
| `lib/sync.dart` | `GitHubSync`: device-flow login, `push`, `_put` to `ferrolog.json` |
| `lib/settings.dart` | `SyncSettings`: all settings and the GitHub setup steps |
| `lib/edit.dart` | `EditWorkout`, `ExerciseEditor`, `knownExercise` |
| `lib/main.dart` | Globals `store`, `sync`, `prefs`; `main()`; home, cards, `HistoryList`, `confirm`, `export` |
| `lib/findings.dart`, `lib/derived.dart`, `lib/stats.dart` | Findings on the home card, statistics for the export, statistics screens |
| `lib/timing.dart` | Duration estimates from `doneAt` timestamps (barbell detection `isBarbell` is in `lib/model.dart`) |
| `android/.../MainActivity.kt` | Method channel `ferrolog/alert`: sound, vibration, keep screen on |
| `tool/demo_server.py` | Demo data for the web preview on port 8091 (see `CLAUDE.md`) |

### Conventions to keep

- **Language:** UI strings are German and hardcoded. Code, identifiers and doc comments are English. Doc comments explain why, not what.
- **Storage:** everything is one JSON blob in `SharedPreferences` under `ferrolog`; the running session is stored separately under `ferrolog.active`. Weights are always stored in kg.
- **Export contract:** the stored JSON is also the AI export. Any new field must be described in the `format` string in `Store.toJson` (and in `derivedFormat` in `derived.dart` for computed values), added to the README example, and added to `demo_data()` in `tool/demo_server.py`.
- **Backwards compatibility:** `fromJson` must keep reading older files. New fields are optional and omitted from JSON when unset, as the existing code does.
- **Dependencies:** the app has five runtime dependencies and a hand-written Android channel. Add a package only where a WP says so.
- **Tests:** tests set the globals themselves (`SharedPreferences.setMockInitialValues({})`, then `prefs`, `store`), see `test/session_test.dart`. HTTP is mocked with `MockClient`, see `test/sync_test.dart`. Use `pump`, not `pumpAndSettle`, on pages with the live dot.
- **Done means:** `flutter analyze` clean, `flutter test` green, new behaviour covered by a test, export contract updated.

### Newer local state

The owner's feature summary describes things that are not on `main` at `01d8f93`: assisted exercises with negative weight, an export with `instructions`, `capabilities` and `planImport` blocks, a prompt in the system language, and a planned plan re-import. If your checkout has them, they take precedence over this spec. Three consequences:

- **Negative weights:** `main` clamps weights with `max(0.0, …)` and the weight sheet rejects values below 0. Every formula below (plates, warm-up, percentage deload, e1RM) must skip or special-case weights at or below 0.
- **Export layout:** new fields go into whatever block structure the export has in your checkout, and `capabilities` must list each new feature (RIR, supersets, warm-up) once it exists, so the AI stops treating it as impossible.
- **Plan import:** WP1 adds the first code path that reads JSON back into the store. Build it so the planned `planImport` can reuse the same validation and migration entry point.

## Status (12 Nov 2026)

Checked against the code on `main` plus the uncommitted working tree. The three done packages document their decisions in `docs/`.

| WP | Status | Where |
| --- | --- | --- |
| WP1 Restore and overwrite guard | done (`9207b8b`) | `docs/wiederherstellen.md` |
| WP2 Persistent rest timer | part A done (`440da51`); part B (alert in the background) is replaced by WP8d | `docs/pause.md` |
| WP3 Change exercises mid-session | done (`53d87e9`); web demo check pending | `docs/uebungen-im-training.md` |
| WP4 Edit past sessions | done (`c43d50a`) | `docs/training-bearbeiten.md` |
| WP5 Exercise rename and duplicates | done (`b1b0bfb`) | `docs/umbenennen.md` |
| WP6a Warm-up and plates | done (`0a001df`) | `docs/aufwaermen.md` |
| WP6b Reps in reserve | done (`f2e222c`) | `docs/reserve.md` |
| Auto mode for progression (beyond the spec, builds on WP6b) | first version done, not committed yet | `docs/auto-modus.md` |
| WP6c–e Training features | open (supersets are listed under `cannot` in `capabilities`) | |
| WP7a CI workflow | open (no `.github/workflows`) | |
| WP7b–d Migrations, token storage, localisation | open | |
| WP8a Lock screen | done (`507e481`) | `docs/android.md` |
| WP8b–e Volume keys, vibration, notification, Health Connect | open | `docs/android.md` |
| WP9a–f Statistics | open | |
| WP10a–c Backup, shortcuts, widget | open | |

Deviations from the spec, decided while implementing:

- **WP2:** part B was not built; WP8d brings the background alert.
- **WP3:** fewer sets than planned (taken off or swapped) hold the weight, no increase and no miss; more sets progress as usual and keep the plan's set count. The add button reads `+ Übung` like in the workout editor. WP3 was done before WP5; it rejects duplicate names within the training itself.
- **WP8a:** done before WP2, it has no dependency on it.
- **WP1:** installs from before the guard have no `sync.lastSha`; they keep pushing silently while GitHub holds no training or plan missing on the device (`Store.covers`), otherwise it is a conflict. The migration entry point is `migrate()` in `model.dart`.
- **WP4:** `planBefore` is stored but left out of the export. The sheets were extracted here, not in WP3. Moving the newest training behind another of its workout by date leaves the plan as it is.
- **WP5:** a merge of two names that share a workout is refused (it would put one exercise in twice); the merge menu doesn't offer them. The plan import rejects duplicate names too. Renames from the workout editor run when the workout is saved.
- **WP6a:** the warm-up ramps to the first set, not the heaviest; it is computed in the shown unit (5 lb steps, 10 lb "near"); lb bars 45, 35, 15. The time estimate keeps its own formula. Warm-up sets are optional and off by default (owner's call); the plates per side always show.
- **WP6b:** built although the recommended cut listed it as not planned (owner's call). Shown in the history and recap too ("noch 2 übrig"); the question sits on the exercise's card under its sets until answered or the next set is tapped, not in the strip; no RIR for assistance; plus `rirLastDate` in `derived`.
- **Auto mode (not in the spec):** per exercise "Automatisch" instead of the fixed steps, nothing to set: an adaptive share of the weight (2,5 %, halved by deloads, doubled back by easy trainings) on a learned load step, steered by the reps in reserve, rep bridges where a step is too small to load, bad-day tags excuse a miss twice in a row, a break of 14/28/56 days starts 5/10/20 % lighter. Reviewed by an analyst, version 2 follows that review. It already does WP6d's percentage deload for exercises in auto mode; the fixed mode keeps its kg decrement.

## Order of work

Do CI first so every later WP is checked automatically, then the two fixes that protect data and the rest timer, then the model change that the session features build on.

| Step | Work package | Why here | Size | Depends on | Status |
| --- | --- | --- | --- | --- | --- |
| 1 | WP7a CI workflow | Safety net for everything after | S | none | open |
| 2 | WP1 Restore and overwrite guard | Only real data-loss risk | M | WP7b migration scaffold (do it inside WP1) | done (`9207b8b`) |
| 3 | WP2 Persistent rest timer | Felt in every training | M | none | part A done (`440da51`), part B via WP8d |
| 4 | WP5 Exercise rename and duplicates | Small; WP3 relies on unique names per session | S | none | done (`b1b0bfb`) |
| 5 | WP3 Change exercises mid-session | Biggest usability gain | M | WP5 | done (`53d87e9`) |
| 6 | WP4 Edit past sessions | Reuses sheets extracted in WP3 | M | WP3 | done (`c43d50a`) |
| 7 | WP6c best-set e1RM, WP6d percentage deload | Small, pure model changes | S each | none | open |
| 8 | WP6a warm-up and plates, WP6b RIR | New UI on the session page | M each | WP3 merged, to avoid conflicts in `session.dart` | WP6a done (`0a001df`); WP6b done, not committed |
| 9 | WP6e supersets | Touches rest logic and time estimates | L | WP2, WP3 | open |
| 10 | WP7c token storage, WP7d localisation | Only when the app goes to other users | S, L | none | open |

Size: S is under half a day for an agent, M one focused session, L several.

### Recommended cut (11 Nov 2026)

This overrides the table where they differ.

1. **Change requests first:** WP7a, WP1, WP2 part A, WP9a, WP9b, WP5.
2. **Then features:** WP8a and WP8d, WP3, WP4, WP9d.
3. **Later, on demand:** WP8e, WP9e, WP9f, WP9c, WP6a, WP6c, WP6d, WP8b, WP8c, WP10.
4. **Not planned:** WP6b RIR, WP6e supersets, WP7c, WP7d, a Zepp OS watch app.

## WP1 Restore from GitHub and overwrite guard

**Problem.** Sync only pushes. `GitHubSync._put` reads the remote file's `sha` and then overwrites it with the local snapshot. Nothing reads the content back, and `Store` has no public import. After a reinstall or on a new phone the local store is empty, and two paths then destroy the remote history:

- `SyncSettings.loadRepos` auto-selects the repo when exactly one is shared, and `select()` pushes `store.exportJson()` immediately.
- `store.onSaved` (wired in `main()`) pushes after every save, so creating the first workout overwrites the file too.

The old data survives only in the git history of the data repo, which a normal user will not find.

**Design.**

1. **Track what this install last pushed.** After a successful PUT, store the new blob sha from the response (`content.sha`) in prefs as `sync.lastSha`. Clear it on `logout()` and when `selectRepo` changes the repo.
2. **Guard in `_put`.** After the GET: if the file exists and its `sha` differs from `sync.lastSha`, do not PUT. Throw a typed `SyncConflict` carrying the remote sha. `_pushLoop` catches it, sets the status to `Konflikt: Daten auf GitHub sind neuer oder fremd`, and sets a `ValueNotifier<bool> conflict` to true. A missing file (404) or a matching sha pushes as today.
3. **Fetch.** Add `Future<String> fetchRemote()` using the same contents URL with `Accept: application/vnd.github.raw+json`, which returns the raw file and avoids the 1 MB limit of the JSON response. Check that the GitHub App's single-file permission covers this; it is declared read and write.
4. **Import in the store.** Add `Future<void> Store.importJson(Map<String, dynamic> j, {required bool merge})`:
   - Reject unless `j['app'] == 'ferrolog'` and `j['version']` is at most the supported version; run the migration chain from WP7b first.
   - Read only `workouts`, `sessions`, `muscles`. Ignore `derived`, prompt and other export-only blocks.
   - `merge: false` replaces the three collections. `merge: true` unions sessions by `id` (local wins on a clash), keeps `sessions` sorted newest first, unions workouts by `id` (remote wins, because its weights carry the progression of the newer sessions) and merges `muscles` key by key (remote wins).
   - Leave `active` untouched. Save once, without triggering `onSaved` until `sync.lastSha` is set to the fetched sha, otherwise the guard fires against our own import.
5. **Resolve dialog.** Shown from `SyncSettings` when `conflict` is true, and from `select()` before the first push. It states both sides in numbers: `Auf GitHub: 142 Trainings, letztes am 8.11.` and `Auf diesem Gerät: 0 Trainings`. Three actions:
   - `Von GitHub wiederherstellen` → `importJson(merge: false)` when the device has no sessions, else `merge: true`.
   - `GitHub überschreiben` → set `sync.lastSha` to the remote sha, then push. Requires a second `confirm` when the remote has more sessions than the device.
   - `Abbrechen` → sync stays paused; the status line keeps showing the conflict.
6. **Manual restore.** Add a `Von GitHub wiederherstellen` list tile under `Daten` in the settings, enabled when `sync.configured`. Same dialog.

**Files.** `lib/sync.dart`, `lib/model.dart` (`Store.importJson`, migration hook), `lib/settings.dart`, `lib/main.dart` (the `onSaved` wiring stays, the guard is inside `push`).

**Acceptance criteria.**

- Fresh install, login, one shared repo holding 100 sessions: nothing is pushed until the user chooses; after restore the history and the plans are present and the next save pushes without a conflict.
- A device that pushed last continues to push silently.
- An edit to `ferrolog.json` made elsewhere (another device, by hand, by an AI) is never overwritten without the dialog.
- A file with a higher `version` than supported is refused with a readable message and changes nothing locally.

**Tests.** Extend `test/sync_test.dart`: the mock keeps a sha; assert no PUT when the sha is foreign, PUT after `GitHub überschreiben`, raw fetch headers. New `test/import_test.dart`: replace, merge with overlapping ids, rejection of a foreign or newer file, `active` preserved.

**Out of scope.** Import from a local file. It needs a file picker package; add it only if restore without GitHub is wanted.

## WP2 Rest timer that survives leaving the page

**Status:** part A done (`440da51`, see `docs/pause.md`); part B replaced by WP8d.

**Problem.** The rest lives only in `_SessionPageState`: `lastSetAt`, `pausedAt`, `restTarget`, `alerted`. Two effects follow.

- **State loss.** `ActiveTrainingCard.resume` pushes a new `SessionPage`, so going back to the home screen and reopening the training starts with `lastSetAt == null`. The same happens after the app is killed. Timed holds already survive because `ExerciseLog.startedAt` is persisted; the rest does not.
- **No alert in the background.** `restAlert()` is called from a Dart `Timer.periodic`. When the app is not in the foreground (music app, chat, screen locked by hand) the timer does not run reliably and no signal comes. `session.keepScreenOn` hides this only while the user stays in the app.

**Design, part A: persist the rest (pure Dart).**

1. Add to `Session`: `DateTime? restStartedAt`, `int? restSeconds`, `DateTime? restPausedAt`. Serialise them only when set. `Store.finishSession` and the discard paths set all three to null so they never reach the history or the export.
2. In `_SessionPageState`, replace the fields `lastSetAt`, `pausedAt`, `restTarget` with getters and setters over those session fields. Every place that changes them already calls `store.saveActive(s)` right after (`tapSet`, `endHold`); add the call in `restartRest` and `toggleRestPause`.
3. `alerted` stays in memory but is initialised in `initState` as `restLeft <= 0`, so reopening an overrun rest does not alert again.
4. `ActiveTrainingCard` and `Remaining` on the home screen can then show the running rest from the same fields. Optional, but cheap.

**Design, part B: alert outside the app (Android).** Keep the hand-written channel `ferrolog/alert` instead of adding a notification package; it matches the current dependency policy. Verify the Android details below against the current platform documentation before coding.

1. New channel methods: `scheduleRest {atEpochMs, sound, vibrate, title, body}` and `cancelRest`.
2. `scheduleRest` sets an exact alarm with `AlarmManager.setExactAndAllowWhileIdle` for a `BroadcastReceiver` (`RestAlarmReceiver`). On API 31 and later this needs an exact-alarm permission (`SCHEDULE_EXACT_ALARM`, or `USE_EXACT_ALARM` from API 33); if `canScheduleExactAlarms()` is false, fall back to an inexact `setAndAllowWhileIdle` and accept a late signal.
3. The receiver checks a static flag that `MainActivity` sets in `onResume` and clears in `onPause`. If the activity is in the foreground it does nothing, because the Dart ticker already alerts. Otherwise it posts a notification on a high-importance channel `rest` with the title `Pause vorbei` and the next set as body (for example `Kniebeuge · Satz 3 · 100 kg`), with sound and vibration as configured. Tapping it opens the app.
4. API 33 and later need the runtime permission `POST_NOTIFICATIONS`. Ask once, when the user logs the first set of a training, with a one-line explanation. If denied, the feature silently stays in-app only.
5. Dart calls `scheduleRest` wherever a rest starts or changes (set logged, hold ended, restart, resume from pause) and `cancelRest` wherever it ends (pause, next hold started, set undone, training finished, discarded, auto-finished). Put both behind two functions next to `restAlert` in `session.dart` that swallow `MissingPluginException`, as `keepScreenOn` does, so web and tests are unaffected.
6. Cancel the notification when the app returns to the foreground.

**Files.** `lib/model.dart`, `lib/session.dart`, `lib/main.dart` (optional home display), `MainActivity.kt`, new `RestAlarmReceiver.kt`, `AndroidManifest.xml` (receiver, permissions).

**Acceptance criteria.**

- Log a set, go back to the home screen, reopen the training: the rest shows the correct remaining time, including paused state.
- Kill the app during a rest and reopen: same.
- Log a set, switch to another app: at the end of the rest a notification with sound or vibration arrives, once. In the foreground nothing changes compared with today, and no notification appears.
- Finishing or discarding a training leaves no pending alarm and no rest fields in the stored session.
- Settings `rest.sound` and `rest.vibrate` both off: no alarm is scheduled.

**Tests.** `test/session_test.dart`: pump a `SessionPage`, log a set, dispose, pump a new page for the same session and assert the remaining time; JSON round trip of the three fields; finished sessions carry none. Channel calls: register a mock handler for `ferrolog/alert` and assert the `scheduleRest` and `cancelRest` sequence for log, pause, restart, finish. The receiver itself needs a manual check on a device; list the steps in the pull request.

**Out of scope.** Signals of timed holds in the background (a hold is done with the app open), iOS, an ongoing countdown notification.

## WP3 Change exercises during a session

**Status:** done, not committed yet (see `docs/uebungen-im-training.md`).

**Problem.** `Session.start` copies the plan into `ExerciseLog`s and `SessionPage` then offers only two actions per set: tap the reps, tap the weight. There is no way to replace an exercise (machine taken), add one, add or drop a set, or change the order. The only workaround is editing the plan before starting.

**Design.**

1. **Factory.** Extract the body of the loop in `Session.start` into `ExerciseLog.fromPlan(Exercise e)`. Both `Session.start` and the new actions use it.
2. **Rest and step for unplanned exercises.** `planOf(log)` returns null for an exercise that is not in the workout, so rest falls back to 120 s and the weight step to the default. Add optional `restSeconds`, `failRestSeconds` and `increment` to `ExerciseLog`, filled by `fromPlan`, and let `planOf` callers prefer the plan and fall back to these. Serialise only for logs that were added or swapped in.
3. **Provenance.** Add optional `String? replaces` (name of the planned exercise this one stood in for) and `bool added` to `ExerciseLog`. They do not affect logic; they tell the AI export what happened. Describe both in `format`.
4. **Menu per card.** Add a `PopupMenuButton` in the header row of `_exerciseCard`, left of the check icon:
   - `Übung ersetzen` → push `ExerciseEditor(null)` with the name search; convert the result with `fromPlan`, set `replaces`, and put it at the same index. Allowed only while the original has no logged set; otherwise the item reads `Rest ersetzen` and keeps the done sets by trimming the original to its done sets and inserting the new exercise after it.
   - `Satz hinzufügen` → one more set copying the last set's target and weight.
   - `Letzten Satz entfernen` → only when the last set is open and more than one set remains.
   - `Nach oben` and `Nach unten` → swap with the neighbour.
   - `Entfernen` → only for logs with `added == true` and no logged set.
5. **Add at the end.** Below the last card, reuse `DashedAddButton` (`main.dart`) with the label `Übung hinzufügen`. It opens `ExerciseEditor(null)` and appends with `added = true`.
6. **Unique names.** Reject a name that is already in the session with a snackbar `Schon im Training`. Plan matching is by name (see WP5).
7. **List mechanics.** `Session.start` builds `reps` with `List.filled`, which is fixed-length, and the list fields of `ExerciseLog` are final. Do not mutate them: build a new `ExerciseLog` and replace it in `s.exercises`. The page keys state by log identity, so update `touched`, `hold` and `cardKeys` when a log object is replaced.
8. **Plan stays as it is.** `Store.finishSession` already skips logs without a plan entry and plan entries without a log, so a swap neither raises nor deloads the original exercise. The `_skipped` finding counts only logs with zero sets that are in the plan; a replaced exercise is no longer in the session and is not counted. Add tests that pin both behaviours.
9. **Extra sets and progression.** `Exercise.applyResult` compares `log.weights.length == sets` when the plan has per-set weights. A log with an added or removed set must not change the plan's set count; check `applyResult` with a test for 3 planned and 4 logged sets and for 3 planned and 2 logged.

**Files.** `lib/model.dart`, `lib/session.dart`, `lib/timing.dart` (`shapeOfLog` should read the new fallback fields), `lib/main.dart` (history card unaffected, but check `OverviewCard` rows render unplanned exercises).

**Acceptance criteria.**

- Every action persists through `store.saveActive` and survives an app restart mid-training.
- After finishing, the plan is unchanged except for the normal progression of exercises that were trained as planned.
- The time estimate in the live strip (`leftLabel`) still renders after each action.
- The recap and the history show added and swapped exercises like any other.

**Tests.** Widget tests in `test/session_test.dart` for swap, add, add set, remove set, reorder. Model tests for `finishSession` with an added exercise, a swapped one, and changed set counts.

**Follow-up, not in this WP.** After a swap that happens in three trainings in a row, offer `Im Plan ersetzen?` on the recap.

## WP4 Edit past sessions

**Problem.** A finished session can be deleted (`HistoryList`, `store.deleteSession`) and its body weight, mood, tags and note can be changed on `RecapPage` (`store.updateSession`). Reps, weights and the date cannot. A mistyped set stays wrong in every statistic, record and export, or the whole training has to be deleted.

A second, hidden problem: `finishSession` applies the progression to the plan at once and keeps no record of the plan before. Deleting or correcting the latest session therefore leaves the plan at a weight that the corrected data does not justify.

**Design.**

1. **Snapshot for undo.** In `finishSession`, before the `applyResult` loop, store on the session `planBefore`: for each planned exercise that gets a result, `{name: {weight, setWeights, fails}}`. Serialise it; omit it from the export, or describe it in `format`. Keep it only on the newest session of each workout: when a newer one of the same workout is finished, set the older one's `planBefore` to null.
2. **Recompute.** Add `Store.reapplyProgression(Session s)`: only if `s` is `lastSessionOf(workout)` and `planBefore` is set, restore the snapshot values into the plan, then run the same loop as `finishSession`. Add `Store.revertProgression(Session s)` that only restores. Call the first after an edit, the second in `deleteSession`.
3. **Shared sheets.** `pickWeight` and the cardio sheet are methods of `_SessionPageState`. Move them to top-level functions (`showWeightSheet(context, log, i)` returning weight and scope, `showCardioSheet`) so the edit page can reuse them. WP3 touches the same code; do this extraction there or here, once.
4. **Edit page.** New `EditSessionPage(Session s)` reachable from an edit icon next to the delete icon in the `HistoryList` card actions and from the `RecapPage` app bar. It works on a deep copy (`Session.fromJson(s.toJson())`) and shows one card per exercise with the same `SetTile`s as the live page:
   - Tap reps: a small sheet with a number stepper and `Nicht gemacht`, not the tap-to-count-down of the live page, which is tuned for speed.
   - Tap weight: `showWeightSheet`.
   - Date and start time: `showDatePicker` and `showTimePicker`; shift `finishedAt` and all `doneAt` by the same delta.
   - `Speichern` replaces the session in `store.sessions` by id, re-sorts newest first, calls `reapplyProgression` if applicable and saves once. `Abbrechen` discards the copy.
5. **Tell the user what happens to the plan.** If the session is the latest of its workout, show under the save button `Die Plan-Gewichte werden neu berechnet.` Otherwise `Ältere Trainings ändern nur Verlauf und Statistik, nicht den Plan.`
6. **Sessions without snapshot.** Sessions finished before this WP have no `planBefore`; treat them like older sessions.

**Files.** `lib/model.dart`, `lib/session.dart` (extraction), new `lib/edit_session.dart`, `lib/main.dart` (`HistoryList` action), `lib/recap.dart` (app bar action).

**Acceptance criteria.**

- Correcting 5/5/3 to 5/5/5 on the latest squat session raises the planned weight by the increment exactly once; correcting it back lowers it again and restores `fails`.
- Deleting the latest session of a workout restores the plan to its state before that session.
- Editing an older session changes statistics, records and the export, and leaves the plan untouched.
- Changing the date moves the session to the right place in the history and keeps set durations intact.

**Tests.** Model tests for snapshot, reapply, revert, snapshot hand-over to the next session, and legacy sessions without snapshot. One widget test for the edit page round trip.

## WP5 Exercise rename and duplicate names

**Problem.** An exercise has no id; its name is its identity. `Store.historyOf`, `finishSession`, `planOf`, `planFor`, the findings, records and statistics all compare `name` exactly. Only the muscle lookup normalises with `searchKey`. Two effects:

- **Rename splits history.** Changing `Bankdrücken` to `Bankdrücken (Pause)` in `ExerciseEditor` starts a new, empty history. Trend, records, plateau detection and snoozed findings (`tasks.snoozed` ids contain the name) lose the link.
- **Duplicates collide.** The same name twice in one workout makes `finishSession` and `planOf` take the first plan entry for both logs (`firstOrNull`), so one entry gets two results and the other none.

**Decision.** Do not introduce exercise ids. It would touch about 30 comparison sites, the export contract and every analysis prompt, for a problem that two small measures solve. Revisit only if exercises ever need properties shared across workouts.

**Design.**

1. **`Store.renameExercise(String from, String to)`.** In one save: rename in every workout, in every session log, in `active`, move the `muscles` entry, and rewrite the name inside the keys of `tasks.snoozed` in prefs. `ExerciseLog.name` is final, so rebuild logs through JSON. If `to` already has a history, this is a merge; that is intended and is how a user repairs an existing split.
2. **Ask on rename.** In `EditWorkout`, when an edited exercise comes back from `ExerciseEditor` with a different name and `store.historyOf(oldName)` is not empty, ask: `Verlauf von „Alt“ auf „Neu“ übertragen?` with `Übertragen` (calls `renameExercise` when the workout is saved) and `Neue Übung` (today's behaviour). Skip the question when the new name already has its own history and the old one is still used in another workout; then it is a swap, not a rename.
3. **Merge entry point.** In the exercise statistics screen (`ExerciseStats`), add a menu action `Mit anderer Übung zusammenführen` that picks a target from `store.loggedExercises` and calls `renameExercise` after a `confirm`.
4. **No duplicates per workout.** `EditWorkout` rejects adding or renaming to a name that is already in the workout (compare with `searchKey`), with the hint to use per-set weights or more sets instead. For existing data that already has duplicates, make `finishSession` match the n-th log of a name to the n-th plan entry of that name instead of the first.

**Files.** `lib/model.dart`, `lib/edit.dart`, `lib/stats.dart`, `lib/training_card.dart` (snooze keys).

**Acceptance criteria.**

- After a rename with transfer, the exercise chart, trend, records and plateau finding continue unbroken under the new name, and the export contains only the new name.
- Merging two names produces one history ordered by date.
- A workout cannot be saved with two exercises of the same name; legacy duplicates each get their own result on finish.

**Tests.** `renameExercise` across workouts, sessions, active session, muscles and snoozed ids; merge ordering; n-th matching in `finishSession`.

## WP6 Training features

Five independent features, smallest first. Each is its own pull request.

### WP6c Best-set e1RM

**Problem.** `estimated1rm` applies Epley to the average reps of all sets, counting skipped sets as 0. That is deliberate (it shows how the training went), but it understates strength: 100 kg for 5/5/2 scores lower than 100 kg for 5, although the lifter is equally strong.

**Design.** Add `double bestSetE1rm(ExerciseLog log)`: the maximum over done sets of `weight × (1 + reps / 30)`, returning the bare weight for a single rep, and 0 for cardio, timed and weights at or below 0. Ignore sets above 12 reps when a set at 12 or fewer exists, because the formula drifts for long sets. Keep `estimated1rm` and everything built on it (`setbacks`, `trendOf`) unchanged.

- `derived.dart`: add `e1rmBestSet` next to `e1rmNow` and `e1rmBest`; describe it in `derivedFormat`.
- `stats.dart`: add a fourth value to `_Measure` and a chip in `ExerciseStats`, labelled `1RM (bester Satz)`.

**Tests.** `test/model_test.dart`: 5/5/2 equals 5/5/5 on the new measure and is lower on the old one; single rep; all sets above 12.

### WP6d Percentage deload

**Problem.** The deload is a fixed `decrement` in kg. For a plateau the usual practice is a relative drop of about 10 %, and a fixed 2.5 kg at 120 kg changes almost nothing.

**Design.** Add `double? decrementPercent` to `Exercise` (null means use `decrement`). In `applyResult`, when it is set, `delta = -max(increment, roundTo(weight × percent / 100, increment))`, so the result stays on the exercise's plate grid. With per-set weights apply the same percentage to each set and round each. Skip for weights at or below 0. In `ExerciseEditor`, the `dec` chip group gets two more chips, `5 %` and `10 %`; picking a kg chip clears the percentage. Update the deload sentence in `_plateaus` (`findings.dart`) and the `format` string.

**Tests.** 120 kg, 10 %, increment 2.5 gives 107.5; 30 kg, 5 %, increment 2.5 gives 27.5 (minimum one step); per-set weights; JSON round trip; old files without the field behave as before.

### WP6a Warm-up sets and plate calculator

**Problem.** `timing.dart` already assumes warm-up sets for barbell lifts in its time estimate (`_setupSeconds`), but the app never shows them, and the user has to work out the plates per side in their head.

**Design.**

1. Make `_barbell(name)` in `timing.dart` public (`isBarbell`) and reuse it.
2. Pure functions in a new `lib/loading.dart`:
   - `List<(double kg, int reps)> warmupSets(double work, {double bar = 20})`: empty bar × 8, then 50 % × 5, 70 % × 3, 85 % × 1 of the work weight, each rounded to 2.5 kg, dropping steps that are not above the previous one or within 5 kg of the work weight. Empty when `work <= bar`.
   - `List<double>? platesPerSide(double total, {double bar = 20, List<double> plates})`: greedy from the heaviest plate; null when the total cannot be loaded.
3. Settings (new group `Hantel`): bar weight (20, 15, 10 kg), available plates as toggle chips (25, 20, 15, 10, 5, 2.5, 1.25, 0.5 kg). In lb: bar 45, plates 45, 35, 25, 10, 5, 2.5. Store in prefs.
4. Session page: for barbell exercises with no set logged yet, show a collapsed line `Aufwärmen: 20×8 · 50×5 · 70×3 · 85×1` under the card header; tapping expands it to tick boxes. The ticks live in page state only. Warm-up sets are not logged, do not count as volume and start no rest.
5. Weight sheet (`pickWeight`): under the field, for barbell exercises, `Pro Seite: 25 + 10 + 2,5`, or `Mit deinen Scheiben nicht ladbar` when null.

**Tests.** Unit tests for both functions including kg and lb, unloadable totals and work weights near the bar.

**Out of scope.** Logging warm-up sets in the data, warm-ups for dumbbell or machine exercises.

### WP6b Reps in reserve (RIR)

**Problem.** The app knows whether reps were hit, not how hard they were. A 5/5/5 with two reps left and a 5/5/5 at the limit look identical, so the plateau finding and any AI analysis guess.

**Design.** Ask once per exercise, not per set, to keep logging fast.

1. `ExerciseLog` gets `int? rir`: reps in reserve after the last work set, 0 to 4 where 4 means four or more. Omitted from JSON when null.
2. Setting `session.askRir`, default off.
3. When the last open set of a weighted, non-timed exercise is logged, show a row of five chips in the live strip's detail area for the first seconds of the rest: `Wie viele gingen noch? 0 1 2 3 4+`. One tap stores it; ignoring it stores nothing. It must never block the next tap on a set.
4. Use: in `_plateaus`, add to `why` and choose the advice: stuck with `rir >= 2` in the latest training suggests effort or technique, stuck with `rir == 0` twice in a row suggests the deload. In `derived.dart` export `rirLast` per exercise.
5. Do not feed RIR into `estimated1rm`; it would change every existing trend. It may refine `bestSetE1rm` later.

**Tests.** JSON round trip, chips appear only when the setting is on and only after the last set, plateau advice text for both cases.

### WP6e Supersets

**Problem.** Exercises are strictly sequential: every logged set starts that exercise's rest. Alternating two exercises works only by ignoring the timer, and the highlight and time estimates are wrong.

**Design.**

1. `Exercise` and `ExerciseLog` get `bool supersetWithNext`. A chain of linked exercises forms a group; v1 supports groups of two.
2. `EditWorkout`: a link icon between two adjacent tiles toggles the flag on the upper one. Reordering clears links that would cross the moved tile.
3. Session page: linked cards are drawn joined, with a bracket and the label `Supersatz`. After set *i* of the first exercise no rest starts and the highlight (`touched`) moves to set *i* of the second. After set *i* of the second, the rest starts with the larger of both `restSeconds`. With unequal set counts, the extra sets behave as normal sets.
4. `timing.dart`: `measured` attributes the time before an exercise's first set to that exercise and treats gaps between its own sets as rest plus one set. Interleaved sets break both assumptions. For grouped logs, measure the group as one unit and split the total evenly; exclude grouped logs from the per-exercise pace samples in `Pace`.
5. WP3 actions on a grouped exercise (swap, remove, reorder) clear the link.

**Tests.** Rest start and highlight order for 3×3 and 3×2 groups; link cleared on reorder; timing of a grouped pair; JSON round trip.

**Risk.** This is the only feature that changes the rest and timing core. Do it after WP2 and WP3 have settled.

## WP7 Engineering

### WP7a CI workflow

**Problem.** The repo has 12 test files and no `.github` directory, so nothing runs them on push.

**Design.** Add `.github/workflows/ci.yml`:

- Triggers: push to `main`, pull requests, tags `v*`.
- Steps: checkout, set up Flutter stable with caching (pin the version that matches `environment.sdk: ^3.10.8` in `pubspec.yaml`; read the exact version from the developer's `flutter --version`), `flutter pub get`, `flutter analyze`, `flutter test`.
- On tags: `flutter build apk --release` and attach the APK to a GitHub release.
- **Signing.** `android/app/build.gradle.kts` signs release builds with the debug key. A CI machine has a different debug key, so its APK cannot update an install made from the developer's machine. Before publishing APKs from CI, create a release keystore, load it from repository secrets in the workflow, and add a `signingConfigs.release` block. Until then, build the APK in CI only as a compile check and do not publish it.

Also replace the placeholder `description: "A new Flutter project."` in `pubspec.yaml`.

**Acceptance criteria.** A pull request with a failing test or an analyzer warning shows a red check.

### WP7b Schema migrations

**Problem.** The stored file says `version: 1`, and older shapes are handled by scattered fallbacks in `fromJson` (`increment` 0 meaning off, missing `weights`). That works while the app is the only writer. WP1 lets files from other installs and other versions in.

**Design.** In `model.dart`, add `const schemaVersion` and `Map<String, dynamic> migrate(Map<String, dynamic> j)` that applies numbered steps (`1 → 2`, …) and throws a typed error for a version above `schemaVersion`. `Store._load` and `Store.importJson` both call it. Bump the version only for changes that an older app would misread; additive optional fields do not need a bump. Commit `test/fixtures/v1.json` (a small export from the demo data) and assert that it loads, so later changes cannot silently break old files.

### WP7c Token storage

**Problem.** The GitHub token is stored in plain `SharedPreferences` (`sync.token`). The code comment already marks this as a shortcut. The token only reaches the one file in the repos the app is installed on, so the exposure is limited.

**Design.** Add `flutter_secure_storage`. Read and write the token through a small `TokenStore` interface injected into `GitHubSync`, so `test/sync_test.dart` can pass an in-memory fake. On start, move an existing `sync.token` from prefs into secure storage and delete it from prefs. Do this when the app is given to other users, not before.

### WP7d Localisation

**Problem.** All UI text is hardcoded German, including text generated in model code (`findings.dart`) and the `noteTags` labels, which are stored in the data by their German label.

**Design.** Only worth doing for non-German users. Order: first give `noteTags` stable keys with a migration (WP7b), then move findings to return ids and parameters instead of sentences, then introduce `flutter_localizations` with ARB files for `de` and `en`. Expect a large, mechanical diff across every UI file; do it in one pass while no feature branch is open.

### Left as it is

- **One JSON blob in prefs.** Rewritten on every change, which is fine at the current size; the code comment names the trigger for a database (a few MB). The running session is already stored separately, so logging a set does not rewrite the history.
- **Globals `store`, `prefs`, `sync`.** They keep the code short and the tests already handle them. Splitting `main.dart` (1,319 lines) by moving `HistoryList` and the card widgets into their own files is a safe tidy-up at any time.

## WP8 Android experience

Android is the only mobile target in use. These packages make a running training usable without unlocking the phone and bring in data from the owner's Amazfit watch. All Android API statements here are from memory; check each against the current platform documentation. Do WP8a to WP8c right after WP2, WP8d replaces part B of WP2, WP8e is independent.

### WP8a Show the training over the lock screen

**Status:** done (`507e481`, see `docs/android.md`).

**Design.** New method `showWhenLocked {on}` on the `ferrolog/alert` channel; `MainActivity` calls `setShowWhenLocked(on)` (API 27 and later; window flag before that). `SessionPage` switches it on in `initState` and off in `dispose`, next to `keepScreenOn`. Do not call `setTurnScreenOn`. New setting `session.showWhenLocked`, default on, labelled `Über dem Sperrbildschirm zeigen`.

**Acceptance.** With a training open, pressing power twice shows the session page without unlocking; leaving the page (back, home) requires the unlock as usual; after finishing, the lock screen behaves normally.

### WP8b Volume keys log sets

**Design.** While `SessionPage` is visible and the setting `session.volumeKeys` is on (default off), `MainActivity.dispatchKeyEvent` consumes volume key presses and forwards them over the channel. Volume up acts on the next open set of the highlighted exercise like the first tap in `tapSet` (logs the target or range top); volume down takes one rep off the set logged last. For timed exercises volume up starts and stops the hold. Keys pass through unchanged when the setting is off or another page is on top.

**Tests.** Drive the channel handler from a widget test and assert the same state changes as tapping.

### WP8c Distinct vibration patterns

**Design.** `restAlert` gets a `kind` argument sent to the channel: `soon` (one short pulse, 10 s before the rest ends, new), `over` (today's double pulse), `holdGo`, `holdLow`, `holdDone` (three distinct patterns, today all the same). `MainActivity` maps each kind to a waveform. The sound stays as it is and plays only for `over` and `holdDone`.

### WP8d Ongoing notification and Live Update

**Design.** A foreground service runs from the first logged set until the training ends. Its notification shows exercise, set and weight, the rest as a system countdown (`setUsesChronometer` with count-down, so no per-second updates from Dart) and two actions: `Satz geschafft` and `+30 s`. Actions are delivered to Dart over the channel when the engine is alive; otherwise they open the app. On Android 16 and later, request promotion of the notification to a Live Update so it appears on the lock screen and as a status bar chip; older versions show the normal ongoing notification. At rest end the service posts the alert itself, which makes the exact alarm and `RestAlarmReceiver` from WP2 part B unnecessary; keep WP2 part A.

**Side effect worth having.** The Zepp app mirrors phone notifications to the Amazfit watch. A separate, one-shot `Pause vorbei` notification on its own channel therefore buzzes the wrist without any watch-side code. Keep the ongoing notification silent so the watch is not spammed on every update.

**Acceptance.** Rest end signals with the app in the background and the screen off; the lock screen shows the current set and countdown; no notification remains after finish, discard or auto-finish; with notification permission denied the app works as before.

### WP8e Health Connect: heart rate and body weight from the watch

**Context.** The Zepp app writes Amazfit data to Health Connect, one way, after it syncs with the watch; third-party reports put the delay at 15 to 30 minutes and the heart-rate granularity at about one sample per minute. Heart rate is therefore available after the training, not live.

**Design.**

1. Add a Health Connect client (the Flutter `health` package or a thin Kotlin channel; prefer the channel if only three record types are needed). Read permissions: heart rate, weight, exercise sessions. Declare the permission rationale activity the platform requires.
2. Setting group `Uhr und Gesundheitsdaten` with a connect button and one line of setup help: enable Health Connect in the Zepp app, and start a strength workout on the watch for dense heart-rate samples.
3. `Session` gets optional `hrAvg`, `hrMax` and `hrSource`; `ExerciseLog` gets optional `hrAvg`, `hrMax`, computed from samples between the exercise's first and last `doneAt` (extended back to the previous set of any exercise, as `measured` in `timing.dart` does). Do not store the raw series in the blob.
4. Fetch when the recap opens and again when the app next resumes, until samples covering `finishedAt` have arrived or 24 hours have passed. Mark a session as pending in memory, not in the data.
5. Body weight: on the recap, prefill the field with the latest Health Connect weight of the last 24 hours, shown as a suggestion the user confirms.
6. Show on the recap and in the history card footer: `Ø 128 · max 161 bpm`. Add both to the export and describe them in `format`; they give the AI analysis an effort signal next to mood and tags.
7. Writing FerroLog sessions to Health Connect is off by default: if the watch also recorded the workout, Zepp writes its own exercise session and the training would count twice.

**Acceptance.** Without Health Connect or permission nothing changes and nothing is asked again; a training with watch data shows heart rate at the latest after the next Zepp sync; sessions before the feature stay untouched.

**Tests.** Aggregation per session and per exercise from a fake sample list, including gaps and sessions without `doneAt`; retry window logic.

### Parked

- **Zepp OS mini program** (log sets and see the rest on the watch). Zepp OS apps run JavaScript on the watch and talk to a side service inside the Zepp app, which reaches the outside world through HTTP. There is no direct local channel to FerroLog, so this needs a relay and is a project of its own.
- **Live heart rate during the training.** No supported path from the watch to a third-party phone app.
- **Home screen widget and app shortcuts.** Useful, independent, low risk; do them when the list above is done.

## WP9 Statistics that explain the training

The statistics describe what happened; these packages make the existing measures more reliable (9a to 9c are change requests) and add the one analysis that says why a training went well or badly (9d). All functions are pure and belong in `model.dart` or a new `lib/insights.dart`, with the UI in `stats.dart`. Every new number goes into `derived.dart` and `derivedFormat`.

### WP9a Trend from several trainings (change request)

**Problem.** `trendOf` compares `progressOf` of the latest training with one training at or before 28 days ago. A single weak or strong day at either end flips `up`, `flat` and `stuck`, and the plateau and gain findings inherit the noise.

**Design.** Keep the signature `(Trend, double)? trendOf(history, now, {days = 28})`.

1. Take the trainings of the last 90 days, at most the latest 8. With fewer than 4, keep today's two-point logic.
2. Fit a line through (days since first point, `progressOf`) with the Theil-Sen estimator (median of all pairwise slopes); it ignores one outlier, which least squares does not.
3. Change = slope × `days` ÷ median of the values × 100, in percent per 28 days.
4. `up` when the change is above 2; else `stuck` when at least two of the last three trainings missed reps (unchanged rule); else `flat`.
5. Add `double? ratePerMonthKg(history, now)` from the same slope on the working weight, for WP9f.

**Tests.** `test/model_test.dart`: steady climb with one bad day stays `up`; flat series with one lucky day stays `flat`; sawtooth of a deload and recovery; fewer than 4 trainings equals the old result. Existing trend tests must still pass or be updated with a stated reason.

### WP9b Records for reps and e1RM (change request)

**Problem.** A record is only a heavier working weight than ever (`periodStats`, `sessionRecap`, `_positives` in `findings.dart`, each with its own copy of the rule). With rep ranges, most progress is more reps at the same weight, which never counts.

**Design.** One function replaces the three copies: `List<Record> recordsOf(List<(DateTime, ExerciseLog)> history)`, returning per training at most one record with a kind.

- **Rule.** A done set (weight w, reps r) is a record when no earlier set of that exercise had weight ≥ w and reps ≥ r. This covers heavier weight and more reps at a known weight with one definition.
- **Kind.** `weight` when w is above every earlier weight; else `e1rm` when the best-set e1RM (WP6c) is above every earlier one; else `reps`. Priority in that order, one per exercise and training.
- **Exclusions.** The first training of an exercise sets no record (as today). Cardio, timed and weights at or below 0 use total reps or seconds of the training instead.
- **Use.** `periodStats.recordLifts` and `lastRecord`, `sessionRecap.records`, the record finding (title `Rekord: Bankdrücken 80 kg × 7` for kind `reps`), marks on the exercise chart, and a line `Letzter Rekord vor 5 Wochen` in `ExerciseStats`.
- **Export.** Per exercise `lastRecord: {date, kind, kg, reps}`; update `derivedFormat`, which today defines a record as heavier than ever.

**Acceptance.** 80 kg for 6/6/5 followed by 6/6/6 is a `reps` record; a deload week sets none; the KPI tile `for records (_Kpi.records, history text "Neue Höchstgewichte") is relabell`ed `Rekorde` and its history counts all kinds.

### WP9c Volume KPI (change request)

**Problem.** `ExerciseLog.volume` is kg × reps. Bodyweight exercises at 0 kg and timed holds contribute nothing, and the sum across unrelated exercises moves mostly when the exercise mix changes.

**Design.** Replace the `Volumen` tile on the statistics page (`_Kpi.volume`) with `Sätze`: done work sets per week, with the same history chart. Keep volume where it is comparable: per exercise in `ExerciseStats` (`_Measure.volume`) and against the previous training of the same workout on the recap. The export keeps `volume` and `volumeBefore` for compatibility and adds `setsPerWeek`.

### WP9d Context comparisons (new)

**Goal.** Show which circumstances go with hit or missed targets, from data already logged: tags, mood, dates, exercise order and `doneAt`.

**Design.**

1. **Observation.** One `ExerciseLog` with weight above 0, not cardio, not timed, at least one set done, and a working weight of at least 90 % of the exercise's best so far. The last condition drops deload and ramp-up trainings, which succeed by design. Outcome: `succeeded`.
2. **Factors and levels.**
   - Each tag in `noteTags`: present or absent in the session.
   - Mood: 1, 2, 3.
   - Rest days: days since the last session that trained one of the exercise's primary muscles (`musclesOf`); levels 1, 2, 3 and more.
   - Position in the session: 1 to 2, 3 to 4, 5 and later.
   - Actual rest: median set-to-set gap from `measured` divided by the plan's `restSeconds`; below 0.8, 0.8 to 1.3, above 1.3. Only for logs with `doneAt`.
   - Start time: before 12, 12 to 17, after 17.
3. **Result.** `List<Insight> contextInsights(sessions, workouts, now, {days = 180})`, each with factor, level, n and hit rate in the group, and n and hit rate in all other observations.
4. **Threshold.** Report only when both groups have at least 8 observations and the rates differ by at least 15 percentage points. Sort by difference times the square root of the smaller n. Return at most 5.
5. **UI.** A new collapsible card `Zusammenhänge` on `StatsPage` after Balance, closed by default, following the conventions in `docs/statistik.md`. One line per insight: `Nach „Schlecht geschlafen“: 4 von 9 geschafft (44 %), sonst 78 %`. Footer: `Beobachtungen aus deinen Trainings, kein Beweis für die Ursache.` Empty state: `Noch zu wenig Trainings mit Tags oder Zeitstempeln.`
6. **Not a home finding yet.** The home card allows one piece of advice at a time (decision Q5 in `docs/dein-training.md`). Leave it out until the card has proven stable on real data.
7. **Export.** `derived.context` with the same fields, so the AI analysis does not recompute it.

**Tests.** Synthetic sessions where one tag halves the hit rate; thresholds at 7 and 8 observations and at 14 and 15 points; deload trainings excluded; logs without `doneAt` skipped for the rest factor only.

**Limit.** Factors overlap (a stressed day may also be a late, short training). The card reports each factor alone and must not suggest more.

### WP9e Plateau diagnosis (new, extends the plateau finding)

**Design.** In `_plateaus` (`findings.dart`), over the trainings in `stuck`:

- **Failing set.** Find the index of the first missed set per training. If it is the last set in at least two of three, add to `why` `Es scheitert am letzten Satz` and advise a longer rest or a `failRestSeconds`. If it is the first set, advise the deload.
- **Deload cycles.** `List<Cycle> cyclesOf(history)`: a new cycle starts when the working weight drops by 5 % or more against the previous training. Each cycle has its peak weight. In `why`: `3 Anläufe, Spitze jeweils 80 kg` or `Spitzen 77,5 → 80 → 82,5 kg`. Equal peaks over three cycles is the strongest plateau signal; rising peaks mean the finding should not fire.
- Show the cycles as a text line in `ExerciseStats` under the chart.

**Tests.** Extend `test/findings_test.dart` for both advice branches and for rising peaks suppressing the finding.

### WP9f Rate, relative strength, frequency (new, small)

- **Rate.** In `ExerciseStats`, next to the trend chip: `+1,1 kg pro Monat` from `ratePerMonthKg` (WP9a). With at least 6 trainings and a positive rate, add the next round number: `80 kg etwa im März`, only when it lies within 6 months.
- **Relative strength.** New `_Measure.relative`: best-set e1RM divided by the body weight entered closest to the training, within 30 days; trainings without one are left out. Hide the chip when fewer than 3 points exist.
- **Frequency per muscle.** `Map<Muscle, double> daysPerWeek(sessions)`: training days per week with at least one done set for the muscle as primary. Show it at the end of each bar in `Sätze je Muskel` as `2,1×`. Export as `daysPerMuscleWeek`.

## WP10 Android leftovers

### WP10a Device backup (check, then decide)

The manifest sets no `allowBackup`, `fullBackupContent` or `dataExtractionRules`, so the platform default applies. Decide explicitly: include the shared-preferences file that holds `flutter.ferrolog`, exclude `flutter.sync.token` and `flutter.sync.lastSha` (a restored install must log in again and then meets the WP1 dialog). Confirm the file name and key prefix on a device, then test with a backup and restore through `adb`.

### WP10b App shortcuts

After every `Store._save`, send the workout list over the channel; `MainActivity` publishes up to four dynamic shortcuts (`ShortcutManagerCompat`), one per workout, most recently trained first. The shortcut intent carries the workout id; Dart reads it on start and on new intents and opens `Session.start` for it, or resumes the running training if one is active.

### WP10c Home screen widget

A small native widget that reads one JSON string Dart writes to prefs after each save (`widget.summary`: trainings this week, goal, streak weeks, name of the workout trained longest ago). Tap opens the app. Dart triggers a widget refresh over the channel. No live rest countdown in the widget; the notification from WP8d covers that.

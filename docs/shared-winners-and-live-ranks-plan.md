# Shared winners and live ranks: investigation and fix plan

Implemented on 16 December 2026. All lowest-score players now share first place
and receive one full career win. Displayed standings update during entry while
the entry sequence stays fixed and survives resume. Winner results support
multiple long names in English and Bosnian. Awards save together before the game
is cleared; failed writes retry the same snapshot and repeated taps cannot award
another win. The result screen does not write career counters.

Validation after implementation:

```powershell
cd rummy_tracker
flutter test --no-pub test/standings_test.dart test/winner_save_retry_test.dart test/local_writes_test.dart test/empty_rounds_test.dart --reporter expanded
flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
```

All **8 targeted checks passed**. They exercise provisional score/rank changes,
presets, tied places, partial and legacy resume with reordered roster objects,
round cancellation, player addition/removal during entry, career awards, duplicate
Finish taps, cancelled Finish, result rebuilds, save failures/retries, and narrow
screens with long names and larger text in both languages. Analysis reported no
errors or warnings, with informational lints remaining.

The full suite produced **15 passed / 13 failed**. A separate copy of untouched
committed source produced **11 passed / the same 13 failed**. Those existing
failures are pending 15-second Play updater timers in menu/credits widget tests;
they are outside this change. Tests use mocked storage, not the Android emulator.
The app version and installed device data were not changed.

The original investigation and accepted plan follow. Their line references and
characterization check describe the pre-fix source; the tracked regression tests
above supersede that historical script. The interrupted-finish process-death
limitation and lack of completed-game history described below still apply.

---

Investigated on 16 December 2026 against local source version **3.2.6+9**.
At investigation time, application code and the installed emulator app were not changed.

The intended rule, based on the owner's instruction, is: **every active player
with the lowest final total shares the win and receives +1 career win**. Two,
three, or more winners are allowed. “Gain points” means this existing career-win
counter; game scores are not increased and the award is not divided.

The README and English/Bosnian rules say the lowest total wins. They specify no
tie-breaker. The README explicitly promises sorting after each completed round;
live re-ranking during entry is therefore a proposed behavior improvement.

| Finding | Source evidence | Cause |
| --- | --- | --- |
| Ana alone wins a -40/-40 tie | `phase_two_tracking.dart:180` and `:1443` | Both leader highlighting and finishing select one ID, replacing it only for a strictly lower score. The first equal player encountered remains selected. This is an implicit list-order tie-break, not a documented rule. |
| Ben gets no career win | `phase_three_win.dart:9`, `:32`, `:70`; `player_service.dart:115` | The result screen accepts one winner and calls `incrementWin` for that ID only. |
| Equal totals show different ranks | `phase_two_tracking.dart:1987`; `phase_three_win.dart:250` | Rank is row index + 1, rather than position by score with ties. |
| -140 remains below -80 during entry | `phase_two_tracking.dart:110`, `:148`, `:1972` | Controller listeners update provisional totals, but deliberately leave `_sortedPlayerIndices` locked. Rank badges still use the old positions. |
| Completion/restart fixes ordering | `phase_two_tracking.dart:80`, `:304`, `:326` | Completing a round and loading saved completed rounds both call the sorting function. Scores are saved correctly; this is a presentation/state-order issue. |

The reviewed screenshots were `rummy-tie.png` and
`rummy-three-players-resumed.png` under the Stickr closed-testing evidence folder.
The latter shows the recovered correct order; it does not capture the provisional
misordering. The testing log supplies that observation.

1. **Use one score rule everywhere.** Collect all IDs at the minimum total and
   use that same result for tracking highlights, final celebrations, and awards.
   Assign competition ranks: `rank = 1 + number of players with a lower total`.
   Example: -40, -40, 0 produces **1st, 1st, 3rd**. Apply tied ranks to all equal
   session scores, including ties below first. Preserve a deterministic display
   order among equal scores using saved session player order; this order carries
   no extra reward. Keep the rule valid for negative, zero, and positive totals.
   A small shared function is sufficient; no ranking framework or dependency.

2. **Award all winners in one roster write.** Generalize the existing
   `PlayerService.incrementWin` path to accept a set of winner IDs, read the
   roster once inside `LocalWrites.run`, increment each matching player once,
   and save one encoded roster snapshot. Preserve the current retry behavior:
   retry the same encoded snapshot rather than calculating another increment.
   Update its only production caller and the existing persistence test.
   Do not introduce fractional wins or a new career-points field.

3. **Present every winner.** Let `PhaseThreeWinScreen` derive its winners from
   the final standings instead of accepting one `Player`. Announce WINNER or
   WINNERS and list all winning names with wrapping/vertical layout so long names
   and three-plus winners fit. Give every joint winner the same trophy/gold
   treatment and shared #1 rank. Update English and Bosnian finish confirmation,
   result labels, and rules; update the README's sorting/tie description.

4. **Update displayed standings as scores change.** Recompute ascending row
   order and tied ranks from the same totals already displayed by `_getTotals`,
   including provisional entries. Use that single order for both player rows and
   score columns. Keep the edited player's identity/controller selected while
   their row moves. Recompute after cancellation, completion, historical edits,
   player addition/removal, and resume as well. Avoid delayed sorting snapshots
   overwriting newer totals; deriving display order from current totals removes
   the existing 300 ms stale-order window.

5. **Separate entry sequence from display order.** `_addPoint` and
   `_isOnLastPlayer` currently depend on `_sortedPlayerIndices`. Simply sorting
   on every keystroke would make Next skip/revisit players or show Complete too
   soon. Freeze an entry sequence of player IDs when a round opens, and use it
   for Next/Complete while the leaderboard sorts independently. Persist that
   sequence for partial-round resume; add an optional saved-state field with a
   fallback for existing saves. Resolve the saved current player against
   `selectedPlayerIds` before mapping to restored roster objects, since roster
   order can differ from session order after mid-game additions. Append newly
   added players to the sequence and remove deleted IDs while retaining the
   current player when still present. Cancelling discards the provisional round
   and restores completed-score standings.

6. **Keep award persistence explicit.** The current flow queues game deletion
   before the result screen asynchronously records a win. Move award ownership
   to the finish action, prevent repeated submissions, await the batch save,
   and only then clear the game and open the display-only result screen. On a
   failed save, retain the game and retry the same pending snapshot. This
   protects normal completion/retry and avoids introducing separate per-winner
   writes. Exact-once recovery from process death between roster save and game
   deletion is a separate existing persistence limitation: awaiting two writes
   does not make them transactional. Do not claim crash-safe completion without
   a durable completion marker and a recovery check.

Acceptance checks for implementation:

- Finish Ana -40 / Ben -40: both named winners, both rank #1, career 4/2 becomes
  5/3, and each increment survives reload. Reversing player order has no effect
  on who wins.
- Repeat with three joint winners; all players tied at 0; all tied at a positive
  score; one sole lowest scorer; and a non-winning tie. Only minimum-score
  players gain a win. All-zero completion still requires a completed round.
- Rebuild the result screen, retry a failed roster write, or tap Finish
  repeatedly: no additional award and no partial subset of winners saved.
  Cancelling Finish awards nobody.
- Starting from Ana -40 / Vedo 0 / Ben +200, enter round two Ana -40 and Vedo
  -140. Before completing: Vedo -140 is 1st and Ana -80 is 2nd, their score
  columns align, and Next still reaches Ben. Complete with Ben +200; final
  totals are -140 / -80 / +400.
- Change scores repeatedly across a lead/tie boundary using both presets and
  custom input. Clear back to zero and cancel the round: restore completed
  ranks immediately. No delayed callback restores an obsolete order.
- Reload an unfinished first round and a later partial round: scores, active
  player, remaining entry sequence, and provisional standings match. Also load
  a pre-fix saved game and exercise adding/removing a player during entry.
- Check English/Bosnian, narrow screen, larger text, and several long winning
  names. Career leaderboard still reads integer win counts correctly.

Investigation validation used mocked storage and Flutter widget tests, not a new
Android emulator session. The local characterization check reproduced the sole
winner and career counts 5/2, stale provisional badges, correct completed order,
saved rounds, and correct reopened order. It deliberately asserts existing
behavior; it is not a passing test of the proposed fix.

Run from `rummy_tracker`:

```powershell
flutter test --no-pub ../output/standings-investigation/observations_test.dart test/local_writes_test.dart test/empty_rounds_test.dart --reporter expanded
```

Result: **5 checks passed** (one investigation check, one write-queue check,
three existing empty-round layout checks). The investigation script is in the
Git-ignored output folder. No release build, device data change, or full-suite
claim is included.

Existing player win storage remains compatible. An optional entry-order field
needs a legacy-save fallback, not a destructive reset. Past tied games cannot
be automatically repaired: completed game results are discarded, leaving only
career counters. Leave existing counters intact; any manual correction needs
specific historical evidence. No release/version bump is needed for this plan.

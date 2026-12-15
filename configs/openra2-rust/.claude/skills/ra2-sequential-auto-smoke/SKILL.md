---
name: ra2-sequential-auto-smoke
description: Design an AUTO smoke that a person can watch live - several units act one at a time in a fixed order, each selected so its team label shows, the camera on it and held on its result, one verdict at the end (reference AUTO_STOLEN_UNITS)
---

# Sequential AUTO Smoke (one unit at a time, team labels)

A smoke that fires every unit at once passes in screenshot mode but
cannot be judged by eye in a live run: everything happens in the same
second, off screen. A sequential smoke runs the same checks as a list
of steps, one unit acting per step, so the user can follow it live and
the log reads step by step.

Reference implementation: `auto_stolen_units_smoke_system` in
`src/debug/ability_smokes.rs` (AUTO_STOLEN_UNITS, Phase 29h-7) and its
test `the_stolen_units_camera_holds_on_the_last_result_first`.

## When to use

- The smoke exercises several different units or abilities (one row
  per unit or per ability), and the user will watch it live.
- The user says a live run is "too fast" or asks to see which unit is
  acting.
- Effects that hide each other when they happen at once (explosions,
  teleports, link lines, deploy waves).

Do not use it for a smoke that measures timing between units acting
together (group movement, crossings, salvos): there the simultaneity is
the point.

## Step design

1. One constant list of step names, in the order the user expects (the
   original order of the feature, not an order that is easy to code):

   ```rust
   const STOLEN_STEPS: [&str; 6] = [
       "team 1: the Chrono Commando shoots the GI",
       "team 1: the Chrono Commando blows up the reactor with FakeC4",
       // ...
   ];
   ```

2. One actor per step: `let actors = [commando, commando, psi, civan, prime, prime];`

3. Team labels: at spawn give each own unit `ControlGroup(n)` in the
   step order (teams 1-4). The label is drawn only for selected or
   hovered local units (`health_bar::group_number_system`), so each
   step selects its actor with
   `super::hotkey_smokes::select_only(&[a], &mut selection, &mut commands)`
   right before its order. The user can also press the team key to
   find a unit.

4. Progress state in a `Local<...>` struct: `step`, `step_at` (game
   frame the step started or the last one ended), `ordered` (the
   current step's order went out), `done`.

5. Per frame:
   - Before the order: wait `STOLEN_PAUSE` game frames after the last
     step ended, plus any stock gate (for example a reload, below);
     then select the actor, send the order, set `ordered = true` and
     `step_at = tick`, log `step N: <name> at game frame F`.
   - After the order: a `step_done(step)` predicate on world state
     (target gone, owner changed, building gone). When true, log
     `step N done in K game frames`, advance `step`, reset `ordered`,
     set `step_at`.
   - A step not done in `STOLEN_STEP_LIMIT` game frames is a FAIL with
     the step name.

6. Camera: follow the acting unit's `Transform` every frame while the
   step runs. During a pause, stay on the unit that just acted for the
   first `STOLEN_HOLD` frames, then move to the next actor before its
   order:

   ```rust
   fn stolen_camera_step(step: usize, ordered: bool, since: u64) -> usize {
       if !ordered && step > 0 && since < STOLEN_HOLD { step - 1 } else { step }
   }
   ```

   Stock values used: pause 90 game frames (3 s), hold 60 (2 s). If the
   held unit is dead (a suicide unit), the camera stays where it was,
   on the result.

7. Final verdict after the last step: re-check every result from world
   state (not from the step log) and log one `PASS n/n` / `FAIL` line
   with the named checks.

8. Start: read `AUTO_<NAME>_START` (render frame, default 10) so a live
   run can start late enough for the window to be up
   (`AUTO_STOLEN_START=300` is about 10 s).

## Pitfalls

- Gate orders on the `ordered` flag, never on `since == N`: catch-up
  updates advance several game frames at once and an exact frame can be
  skipped.
- The camera must not jump to the next actor the moment a step ends:
  the result (a building collapse, a kill) happens exactly then and the
  user misses it. Hold on the result first (`STOLEN_HOLD`).
- Stock gates are real: Yuri Prime's deploy right after a
  SuperMindControl shot does not pulse, because one arm timer covers
  both weapons (clone_ra2 infantry.cpp `Do_MISSION_UNLOAD`,
  `Update_Deployed_Attack`). Wait on
  `LiveArmament.cooldown_remaining <= 0` instead of resetting the
  cooldown (no cheats, see the smoke-goals rule).
- Judge a visible result, not a transient marker: `DyingBuilding` lives
  one update (`DEFAULT_COLLAPSE_MS` 0) and a once-per-frame smoke can
  miss it. Detect what the user sees (the `building_explosion`
  `SpriteAnimation` added, the body gone, cells freed).
- Spawn cells must be visible from the recommended camera: check a
  screenshot for trees, rocks and cliffs over the units (the first
  commando cell sat behind pines). Keep Foot spawns in
  `HEARTLAND_FOOT_AUTO_SPAWNS` (`src/debug/auto_smoke_cells.rs`).
- Pick the opening camera between the first actor and its first target
  so both are on screen (AUTO_STOLEN_UNITS: 58,38 between the commando
  at 63,38 and the reactor at 52,40).
- Buildings spawn only for owners in `TUNER_OWNERS` (Neutral,
  Multi0-2); a Multi3 building fails with "no palette for owner".
- Use the stock name of what the user sees in logs and step names
  (`FakeC4`, not "plants C4"; "Tesla Reactor" `NAPOWR`, not "nuclear
  reactor" `NANRCT`).

## Checklist

- [ ] Steps in the original order, one actor each, named in the log.
- [ ] Own actors carry `ControlGroup` 1..n in step order.
- [ ] Each step selects its actor (`select_only`) before the order.
- [ ] Camera follows the actor, holds on the result through
      `STOLEN_HOLD`, then moves on.
- [ ] Orders gated by `ordered` + pause + stock gates, never an exact
      frame.
- [ ] Per-step limit FAIL and one final `PASS n/n` / `FAIL` line
      re-checked from world state.
- [ ] Unit test for any pure helper (camera step, checks list).
- [ ] Screenshot-mode run at the recommended `AUTO_FRAME`
      (the total grows with every pause), then a live run with
      `AUTO_<NAME>_START=300` and `DEBUG_CREDITS=99999`.
- [ ] Recommended `AUTO_FRAME`, `CAM_CPOS`, `CAM_ZOOM` in the rustdoc,
      `docs/testing/environment-variables.md` and the run-all-auto
      matrix row.

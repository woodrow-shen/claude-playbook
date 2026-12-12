---
name: ra2-selection-and-groups
description: Selection SSoT (stock CurrentObject), type select (T key), P/U/Y/N/M selection keys, rubber band, control groups (stock team keys), mixed armed/unarmed dispatch
---

# RA2 Selection and Control Groups

Phase 27j redesigned selection around a single source of truth and OpenRA-style exclusive group membership.

## SelectionState SSoT

`src/game/selection.rs` — `SelectionState { all_selected, mode, across_map }` is the stock `CurrentObject` plus `TypeSelectMode` and `SelectAcrossMap`. There is no subgroup filter: the old Tab filter was OpenRA-style and was removed in 29s-9d-1 (stock `KEYBOARD.INI` binds nothing to Tab).

- `selection::unselect_all` is `Tactical::Unselect_All`: it empties the list and resets `mode`; `across_map` stays.
- `selection::select` / `unselect` keep the `Selected` marker in step with the list. Every selection change goes through them.

### Type Select (T key, 29s-9d-1)

`src/game/type_select.rs`, ported from meastes uicmnds.cpp 0x006F7360 / 0x006F7650 / 0x006F7670:

- A T tap (500 ms or less, wall clock) runs `Command_Type_Select`: every type in the selection joins on the screen; the selection is never cleared. When the screen has nothing more, the next tap reaches across the map (`SelectAcrossMap`).
- A lone foreign selection is dropped first (`Unselect_Foreign_Object`). The scope message (`MSG:SelAcrossScreen` etc.) is logged, not drawn yet.
- While T is held, a click selects the whole type (`Select_Type`), a Shift-click adds or removes it (`Unselect_Type`), and a band selects every type inside it.
- The type of an object is its rules ID from the registry (`resolve`), so GTNK and MTNK are both the Grizzly.

AUTO_TYPE_SELECT checks the key and the band through the real input (PASS 7/7).

## Control Groups (stock team keys, 29s-9c)

`src/game/control_groups.rs` follows clone_ra2 init.cpp's team command classes over uicmnds.cpp:

- The `ControlGroup` component is the only store (stock `TechnoClass::Group`): one team per object, 1-10, and the 0 key is team 10.
- Ctrl+N (`Group_Assign`): the old members leave the team and the selected objects join it. An empty selection clears the team.
- N (`Group_Select`): unselects everything first, so an empty team leaves nothing selected. A second N within 25 game frames, while the selection is exactly that team, centres the view.
- Shift+N (`Group_Select_Members`): adds the team to the selection.
- Alt+N (`Group_Reselect`): keeps the selection only if its first object is a foot unit of that team, then selects the team and centres the view.
- `Center_Map`: the mean position; with more than two objects the farthest one is dropped.
- There is no Ctrl+Shift+N in stock (that was the old OpenRA version).
- Only the player's objects outside limbo count: passengers and garrison occupants keep their number but are never selected or assigned.
- The number box (techno.cpp:9150 `Draw_Pips`, `health_bar::group_number_system`) shows only while the unit is selected or hovered.
  - It is a black box edged in the house `RemapColorRGB`, with the digit in `GAME.FNT`.
  - It sits left of the health bar.

Smokes:

- AUTO_GROUP_SELECTION goes through the real keys (PASS 6/6).
- AUTO_GROUP_COLORS checks that the box appears only while selected (PASS 2/2).
- AUTO_GROUP_DISPATCH covers command routing.

### Selection Keys (P, U, Y, N, M; 29s-9d-2)

`type_select::selection_keys_system`, ported from clone_ra2 uicmnds.cpp:817 and meastes 0x006F7B80 / 0x006F7EC0, display.cpp:1432:

- P (`Select_All_Combatants`): the player's `IsSelectableCombatant=yes` units on the screen; once none there is left unselected, the map. Shift keeps the selection. The registry field is `TechnoDef.selectable_combatant`.
- U / Y (`Apply_State_Command` / `Apply_Rank_Command`): the first press takes the list (the selection, else the player's on-screen units) and selects its red units (U) or elite ones (Y). Each further press steps to yellow / green (veteran / rookie). Shift keeps the selection.
- N / M (`Next_Object` / `Prev_Object`): the next or previous unit of the player's army alone, with the view centred on it. Sell and repair modes end.

AUTO_SELECTION_KEYS checks all five keys through the real keyboard (PASS 9/9).

## Rubber Band (drag box, 29s-9d-1)

`type_select::band_select_system` and `band_draw_system` (stock `Mouse_Left_Press` / `Held` / `Release`, tactical.cpp `Select_These`):

- The press only counts on the map, outside the sell and repair modes. Ctrl and Alt do not stop a band.
- The band starts once the mouse has moved more than 4 stock pixels; its end is clamped to the tactical view.
- On release without Shift, the selection is cleared only if the band holds an object (of any house). An empty band goes on as a click.
- The band takes the player's units, not buildings and not passengers.
- The outline is one stock pixel of `PALETTE.PAL` colour 15 (white), drawn as a UI node.
- `MarqueeState.consumed` tells `click::active_click_system` (which runs after the band) that the release was a band.

## Mixed Armed/Unarmed Dispatch

`src/game/orders.rs` — `GroupDispatcher` (Phase 27j):

- Right-click on enemy with mixed selection: armed units get CombatOrder, unarmed get MoveOrder to the click cell
- Example: Grizzly + MCV selected, right-click enemy → Grizzly attacks, MCV moves

AUTO_GROUP_DISPATCH and AUTO_MIXED_ATTACK_MOVE cover this.

## Force-Fire / Force-Move (Phase 27g)

- Ctrl+right-click → force-fire (attack ally, bypasses stance)
- Alt+right-click → force-move (ignore obstacles/attack)
- `src/render/cursor.rs` switches cursor frames from `mouse.shp` based on modifier + range
- One map click system (`game::click::active_click_system`) selects and orders; the legacy `ClickConsumed` gates are gone (29s-8b-10)

## Pitfalls

- Adding a new selection query → read from `SelectionState` resource, do NOT iterate entities looking for `Selected` marker
- New control-group assignment must remove from prior group (exclusive membership)
- Drag-select threshold: click-vs-drag distinction is pixel-based; too low = accidental drags
- Infantry reveal fog of war AND preserve capture click blocking — don't drop either (`80ab48c`)

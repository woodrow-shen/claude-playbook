---
name: ra2-selection-and-groups
description: Selection SSoT, subgroup filtering (Tab, T key), control groups (stock team keys), marquee drag, mixed armed/unarmed dispatch
---

# RA2 Selection and Control Groups

Phase 27j redesigned selection around a single source of truth and OpenRA-style exclusive group membership.

## SelectionState SSoT

`src/game/selection.rs` — `SelectionState` holds full selection + active subgroup filter.

Key refactor (429cd9d): subgroup filter lives on `SelectionState`, NOT as scattered per-entity components. All queries derive the active set from this single resource.

### Subgroup Filtering

- [Tab] cycles the subgroup filter through distinct unit types in the selection (e.g. GTNK(2) → GI(2) → all(4))
- Double-click is two left clicks as in stock (keyboard.cpp:730): a double-click on a selected GI deploys it. Same-type select is the T key; the OpenRA double-click type select was removed in 29s-8b-8.
- T-key → select all same-type units on map

AUTO_TAB_FILTER smoke test verifies Tab cycle with 2 Grizzly + 2 GI.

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

## Marquee Drag-Select

`src/game/selection.rs` — drag-box selection with shift-add support (`ec1b63b`). Disambiguates click vs drag via pixel threshold (`a4f8aae`). Handles mixed VXL + infantry groups.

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

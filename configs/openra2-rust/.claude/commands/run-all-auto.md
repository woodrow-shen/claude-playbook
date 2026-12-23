# Run All AUTO Smoke Tests

Run all 263 AUTO smoke tests sequentially with full validation. Covers Phases 23-29a, 29e, 29g, 29s, 29h and 28o: unit control / combat / VFX / pathfinding / death variants and veterancy / Phase 28k V3 ballistic-missile pipeline (Half A + Half B) / Phase 28l naval combat / Phase 28m aircraft (Kirov, Harrier, Black Eagle, Nighthawk, airfields, carrier Hornets, Rocketeer) and ground anti-air.

## Input Validation

This command takes no user arguments, but it MUST validate the environment before kicking off ~263 cargo runs (~3.9 hours of GPU time):

- Refuse to start if `[[ -z "$WAYLAND_DISPLAY" ]]` and SSH session detected -- headless without Wayland will silently render to nowhere.
- Refuse to start if `git status --porcelain` shows un-stashed changes that could be lost on a panic-driven `pkill`.
- Sanitize each test-row's `AUTO_*` env-var name against `[A-Z_]+` before splicing into the shell command (the matrix below is hard-coded, but validate anyway).
- Check input scope: ensure no stale openra2-rust process is holding `target/release/` (`pgrep -f openra2-rust`). Ask the user to close it, do not `pkill` blindly.

## Execution

### Step 1: Build the Release Binary

```bash
source .env && cargo build --release || exit 1
```

### Step 2: Run the 263-Test Matrix

Run each of the 263 tests below sequentially. For each test:

- Run the command exactly as specified (AUTO_FRAME=1800, no override)
- Capture stdout+stderr to a log file at `/tmp/auto_<name>.log`
- After completion, check exit code for PASS/FAIL
- Scan the log for symptoms: `panic`, `WARN`, `ERROR`, `overflow`, `Could not despawn`, `unwrap`, `index out of bounds`, unexpected state transitions
- Report per-test: PASS/FAIL + any symptoms found (excluding known baseline noise)

### Known baseline noise (ignore these)

- `vxl_material.wgsl` asset not found -- harmless, pre-loaded elsewhere
- `sctk_adwaita::buttons` Wayland decoration warning
- `wgpu_hal::vulkan::instance` Vulkan debug messages

### Test invocation pattern

For each test, run (set `RA2_MAP=<map>` if the test's row lists one — otherwise omit it):

```bash
source .env && WAYLAND_DISPLAY=wayland-0 DEBUG_HUD=1 DEBUG_COMBAT=1 [RA2_MAP=<map>] AUTO_FRAME=1800 AUTO_SCREENSHOT="/tmp/auto_<NAME>.png" AUTO_<NAME>=1 CAM_CPOS=<X,Y> CAM_ZOOM=<Z> cargo run --release > /tmp/auto_<name>.log 2>&1
```

### All 263 tests with camera presets

`RA2_MAP` is **required for every test** — every row spells out the exact map name so no test runs on an unintended layout. Two maps in use:

- `heartland` — default land map; used by most combat / infantry / VFX tests
- `bering-strait` — open-ocean naval map; used by all 38 water-dependent tests (naval VXL ships, swimming infantry, water-cell impact, dolphin / squid sprites, amphibious commando vs naval target matrix)

| # | Env Var | CAM_CPOS | CAM_ZOOM | RA2_MAP |
|---|---------|----------|----------|---------|
| 1 | AUTO_PATROL | 55,15 | 1.0 | heartland |
| 2 | AUTO_INFANTRY | 109,-2 | 2.0 | heartland |
| 3 | AUTO_CAPTURE | 109,-2 | 2.0 | heartland |
| 4 | AUTO_COMBAT | 62,30 | 2.0 | heartland |
| 5 | AUTO_ATTACK_MOVE | 70,35 | 1.0 | heartland |
| 6 | AUTO_NORMAL_MOVE | 70,35 | 1.0 | heartland |
| 7 | AUTO_PURSUIT | 62,30 | 1.0 | heartland |
| 8 | AUTO_STANCE | 62,30 | 2.0 | heartland |
| 9 | AUTO_HOLDFIRE_NOCHASE | 62,30 | 2.0 | heartland |
| 10 | AUTO_DEFEND_NOCHASE | 70,30 | 1.0 | heartland |
| 11 | AUTO_FORCE_FIRE | 62,30 | 2.0 | heartland |
| 12 | AUTO_ATTACK_GROUND | 62,30 | 2.0 | heartland |
| 13 | AUTO_THREAT_SCORING | 63,30 | 2.0 | heartland |
| 14 | AUTO_INFANTRY_DEATH | 62,30 | 2.0 | heartland |
| 15 | AUTO_INFANTRY_DEPLOY | 62,30 | 2.0 | heartland |
| 16 | AUTO_INFANTRY_COMBAT_MIX | 80,30 | 2.0 | heartland |
| 17 | AUTO_TYPE_SELECT | 62,31 | 1.5 | heartland |
| 18 | AUTO_GROUP_SELECTION | 79,31 | 2.0 | heartland |
| 19 | AUTO_MIXED_GROUP_SELECTION | 80,10 | 1.5 | heartland |
| 20 | AUTO_GROUP_COLORS | 62,31 | 2.5 | heartland |
| 21 | AUTO_GROUP_DISPATCH | 79,8 | 2.0 | heartland |
| 22 | AUTO_MIXED_ATTACK_MOVE | 72,36 | 1.5 | heartland |
| 23 | AUTO_INFANTRY_NAV | 77,25 | 1.5 | heartland |
| 24 | AUTO_PATROL_INFANTRY | 80,8 | 1.5 | heartland |
| 25 | AUTO_SWIM | 78,10 | 1.5 | bering-strait |
| 26 | AUTO_C4 | 109,-2 | 2.0 | heartland |
| 27 | AUTO_C4_FORCE | 109,-2 | 2.0 | heartland |
| 28 | AUTO_INFANTRY_AG | 62,30 | 2.0 | heartland |
| 29 | AUTO_INFANTRY_AG_8WAY | 75,35 | 2.0 | heartland |
| 30 | AUTO_ZORDER | 78,25 | 2.0 | heartland |
| 31 | AUTO_MUZZLE | 78,25 | 2.5 | heartland |
| 32 | AUTO_APOC | 60,31 | 2.0 | heartland |
| 33 | AUTO_EXPLOSIONS | 63,33 | 1.5 | heartland |
| 34 | AUTO_PRISM | 62,30 | 2.0 | heartland |
| 35 | AUTO_PARTICLES | 65,30 | 1.5 | heartland |
| 36 | AUTO_DAMAGE_SMOKE | 65,30 | 1.5 | heartland |
| 37 | AUTO_SCORCH_CRATER | 112,10 | 2.0 | heartland |
| 38 | AUTO_WAKE | 80,8 | 1.5 | bering-strait |
| 39 | AUTO_NAVAL_DEPTHS | 79,13 | 2.5 | bering-strait |
| 40 | AUTO_V3_4WAY | 64,34 | 1.5 | heartland |
| 41 | AUTO_V3_DIAG | 64,34 | 1.5 | heartland |
| 42 | AUTO_V3_MINRANGE | 64,34 | 2.5 | heartland |
| 43 | AUTO_V3_MAXRANGE | 64,34 | 1.5 | heartland |
| 44 | AUTO_V3_PREFIRE | 65,30 | 2.0 | heartland |
| 45 | AUTO_V3_TRAIL | 64,34 | 1.5 | heartland |
| 46 | AUTO_WATER_IMPACT | 78,7 | 2.0 | bering-strait |
| 47 | AUTO_DEST_CANNON | 74,17 | 2.0 | bering-strait |
| 48 | AUTO_DRED_MISSILE | 124,-33 | 0.8 | bering-strait |
| 49 | AUTO_DRED_MISSILE_ATTACK_LAND | 93,-4 | 1.5 | bering-strait |
| 50 | AUTO_HYD_FLAK | 74,16 | 2.5 | bering-strait |
| 51 | AUTO_HYD_FAG | 74,16 | 3.0 | bering-strait |
| 52 | AUTO_V3_BUILDING | 53,15 | 2.0 | heartland |
| 53 | AUTO_DLPH_SPAWN | 78,13 | 3.0 | bering-strait |
| 54 | AUTO_DLPH_SONIC | 78,7 | 3.0 | bering-strait |
| 55 | AUTO_VETERANCY_INFANTRY | 64,30 | 2.5 | heartland |
| 56 | AUTO_TWO_WAY_PURSUIT | 63,25 | 2.0 | heartland |
| 57 | AUTO_IDLE_FIDGET | 62,30 | 3.0 | heartland |
| 58 | AUTO_DLPH_VS_SQD | 79,10 | 2.0 | bering-strait |
| 59 | AUTO_SQD_DLPH_LORE | 82,10 | 2.0 | bering-strait |
| 60 | AUTO_DLPH_FORCE_FIRE | 78,10 | 2.5 | bering-strait |
| 61 | AUTO_DLPH_ATTACK_MOVE | 77,8 | 2.0 | bering-strait |
| 62 | AUTO_SQD_ATTACK_MOVE | 80,8 | 2.0 | bering-strait |
| 63 | AUTO_TANYA_VS_SEAL | 78,8 | 2.5 | bering-strait |
| 64 | AUTO_TANYA_VS_DLPH | 77,8 | 2.5 | bering-strait |
| 65 | AUTO_TANYA_VS_SQD | 76,8 | 2.0 | bering-strait |
| 66 | AUTO_SEAL_VS_DLPH | 77,8 | 2.5 | bering-strait |
| 67 | AUTO_SEAL_VS_SQD | 76,8 | 2.0 | bering-strait |
| 68 | AUTO_SUB_TORPEDO | 83,9 | 2.0 | bering-strait |
| 69 | AUTO_NAVAL_SINK | 83,9 | 2.5 | bering-strait |
| 70 | AUTO_SWIM_DEATH | 83,9 | 2.5 | bering-strait |
| 71 | AUTO_SQD_GRAPPLE | 125,-27 | 1.0 | bering-strait |
| 72 | AUTO_BUILDING_COLLAPSE | 109,-2 | 2.0 | heartland |
| 73 | AUTO_FIRE_COMPARE | 62,30 | 2.5 | heartland |
| 74 | AUTO_ROAD_PATH | 67,20 | 1.0 | heartland |
| 75 | AUTO_KIROV_CLIMB | 109,-2 | 1.5 | heartland |
| 76 | AUTO_AEGIS_VS_KIROV | 74,10 | 2.0 | bering-strait |
| 77 | AUTO_AEGIS_OVERFLY | 78,10 | 1.0 | bering-strait |
| 78 | AUTO_DEATH_VARIANTS | 62,30 | 2.0 | heartland |
| 79 | AUTO_FLAMEGUY | 62,30 | 2.5 | heartland |
| 80 | AUTO_WRECKAGE | 62,30 | 2.5 | heartland |
| 81 | AUTO_VETERANCY | 64,30 | 2.0 | heartland |
| 82 | AUTO_ELITE | 63,30 | 2.0 | heartland |
| 83 | AUTO_ELITE_GI | 62,30 | 2.5 | heartland |
| 84 | AUTO_VFX | 62,30 | 2.0 | heartland |
| 85 | AUTO_VFX_CROSS | 62,30 | 2.0 | heartland |
| 86 | AUTO_BUILDING_AIM_8WAY | 110,-1 | 2.0 | heartland |
| 87 | AUTO_DROWN | 80,8 | 2.5 | bering-strait |
| 88 | AUTO_AA_PATRIOT | 62,28 | 3.0 | heartland |
| 89 | AUTO_AA_TANK_VS_KIROV_FORCE | 62,30 | 2.0 | heartland |
| 90 | AUTO_AA_NAFLAK | 64,28 | 2.0 | heartland |
| 91 | AUTO_AA_FLAKT | 59,26 | 2.0 | heartland |
| 92 | AUTO_AA_HTK | 58,24 | 1.5 | heartland |
| 93 | AUTO_AA_IFV | 58,23 | 1.5 | heartland |
| 94 | AUTO_AA_APOC | 58,22 | 2.0 | heartland |
| 95 | AUTO_KIROV_VS_KIROV | 62,28 | 2.0 | heartland |
| 96 | AUTO_AIR_VS_GROUND_BOMB | 60,30 | 2.5 | heartland |
| 97 | AUTO_AIR_HARRIER | 58,28 | 1.5 | heartland |
| 98 | AUTO_AIR_HARRIER_SORTIE | 57,28 | 1.2 | heartland |
| 99 | AUTO_AIR_HARRIER_EGRESS | 62,28 | 1.2 | heartland |
| 100 | AUTO_AIR_BLACK_EAGLE_SORTIE | 57,28 | 1.2 | heartland |
| 101 | AUTO_AIR_NIGHTHAWK | 58,28 | 1.5 | heartland |
| 102 | AUTO_AIRFIELD_PADS | 50,25 | 4.0 | heartland |
| 103 | AUTO_AIRFIELD_STRIKE | 50,20 | 1.2 | heartland |
| 104 | AUTO_CARRIER_HORNET | 68,8 | 1.5 | bering-strait |
| 105 | AUTO_CARRIER_REGEN | 68,8 | 1.5 | bering-strait |
| 106 | AUTO_CARRIER_SINK | 68,8 | 1.5 | bering-strait |
| 107 | AUTO_ASW_HORNET | 81,8 | 2.5 | bering-strait |
| 108 | AUTO_ROCKETEER | 63,30 | 2.0 | heartland |
| 109 | AUTO_ROCKETEER_AIR | 63,28 | 2.0 | heartland |
| 110 | AUTO_ROCKETEER_DEATH | 62,28 | 3.0 | heartland |
| 111 | AUTO_ROCKETEER_SWARM | 62,27 | 1.5 | heartland |
| 112 | AUTO_V3_INTERCEPT | 58,30 | 1.0 | heartland |
| 113 | AUTO_V3_ROCKETEER | 58,30 | 1.0 | heartland |
| 114 | AUTO_V3_FLAK | 58,30 | 1.0 | heartland |
| 115 | AUTO_TRANSPORT_HTK | 60,31 | 2.0 | heartland |
| 116 | AUTO_TRANSPORT_HTK_KILL | 60,31 | 2.0 | heartland |
| 117 | AUTO_TRANSPORT_IFV | 63,30 | 2.0 | heartland |
| 118 | AUTO_TRANSPORT_LCRF | 56,9 | 1.5 | bering-strait |
| 119 | AUTO_TRANSPORT_LCRF_KILL | 56,9 | 1.5 | bering-strait |
| 120 | AUTO_TRANSPORT_SHAD | 63,30 | 1.5 | heartland |
| 121 | AUTO_TRANSPORT_SHAD_KILL | 63,30 | 1.5 | heartland |
| 122 | AUTO_VXL_HILL_CLICK | 85,-62 | 1.5 | heartland |
| 123 | AUTO_GAME_SPEED | 62,30 | 1.5 | heartland |
| 124 | AUTO_DATA_REGISTRY | 63,32 | 2.0 | heartland |
| 125 | AUTO_STATS_DUEL | 63,35 | 2.0 | heartland |
| 126 | AUTO_CMIN_UNARMED | 63,37 | 2.0 | heartland |
| 127 | AUTO_MCV_DEPLOY | 59,42 | 1.5 | heartland |
| 128 | AUTO_PLACEMENT_RULES | 56,42 | 1.5 | heartland |
| 129 | AUTO_SELL_REPAIR | 57,42 | 1.5 | heartland |
| 130 | AUTO_LOW_POWER | 56,40 | 1.5 | heartland |
| 131 | AUTO_BUILD_INFANTRY | 57,42 | 1.5 | heartland |
| 132 | AUTO_BUILD_VEHICLE | 58,44 | 1.5 | heartland |
| 133 | AUTO_BUILD_STRUCTURE | 57,42 | 1.5 | heartland |
| 134 | AUTO_TECH_TREE | 57,42 | 1.5 | heartland |
| 135 | AUTO_SIDEBAR | 57,42 | 1.5 | heartland |
| 136 | AUTO_RALLY | 56,44 | 1.5 | heartland |
| 137 | AUTO_ROSTER_SPAWN | 55,58 | 0.6 | heartland |
| 138 | AUTO_BUILD_SHIP | 74,17 | 1.0 | bering-strait |
| 139 | AUTO_BUILD_SHAD | 58,44 | 1.5 | heartland |
| 140 | AUTO_TNKD_SABOT | 63,35 | 2.0 | heartland |
| 141 | AUTO_DOG_ATTACK | 63,35 | 2.0 | heartland |
| 142 | AUTO_SQDG_ANCHOR | 122,-25 | 1.5 | bering-strait |
| 143 | AUTO_SONIC_8WAY | 78,8 | 1.5 | bering-strait |
| 144 | AUTO_PRISM_COLORS | 62,30 | 2.0 | heartland |
| 145 | AUTO_PRISM_SHRAPNEL | 60,27 | 1.5 | heartland |
| 146 | AUTO_TESLA_BOLT | 62,32 | 2.0 | heartland |
| 147 | AUTO_TESLA_BOUNCE | 62,30 | 2.0 | heartland |
| 148 | AUTO_FLAK_ELITE | 62,32 | 2.0 | heartland |
| 149 | AUTO_MAP_CRITTERS | 93,16 | 2.0 | heartland |
| 150 | AUTO_CRITTER_BITE | 61,31 | 2.5 | heartland |
| 151 | AUTO_MIRAGE_DISGUISE | 62,30 | 2.0 | heartland |
| 152 | AUTO_MIRAGE_OWNER | 62,30 | 2.0 | heartland |
| 153 | AUTO_MIRAGE_FIRE_BLINK | 62,30 | 2.0 | heartland |
| 154 | AUTO_SUB_CLOAK | 79,8 | 2.0 | bering-strait |
| 155 | AUTO_CLOAK_SENSORS | 80,8 | 2.0 | bering-strait |
| 156 | AUTO_GUARD_HOLD | 64,32 | 1.5 | heartland |
| 157 | AUTO_GUARD_RETALIATE | 65,32 | 1.2 | heartland |
| 158 | AUTO_DOG_GUARD_AREA | 61,35 | 1.2 | heartland |
| 159 | AUTO_ASW_MISS | 79,10 | 2.0 | bering-strait |
| 160 | AUTO_BUILD_SOVIET | 58,44 | 1.5 | heartland |
| 161 | AUTO_BUILD_DRONE | 60,46 | 2.0 | heartland |
| 162 | AUTO_DRONE_INFEST | 65,36 | 2.0 | heartland |
| 163 | AUTO_DRONE_TARGETS | 63,35 | 2.0 | heartland |
| 164 | AUTO_ORE_FIELD | 52,34 | 1.5 | heartland |
| 165 | AUTO_ORE_RENDER | 52,34 | 2.0 | heartland |
| 166 | AUTO_HARVEST_LOAD | 53,35 | 1.5 | heartland |
| 167 | AUTO_HARVEST_UNLOAD | 60,40 | 2.0 | heartland |
| 168 | AUTO_HARVEST_CYCLE | 60,40 | 2.0 | heartland |
| 169 | AUTO_HARVEST_QUEUE | 60,40 | 2.0 | heartland |
| 170 | AUTO_HARVEST_DRY | 60,40 | 2.0 | heartland |
| 171 | AUTO_CELL_OCCUPANCY | 63,37 | 1.5 | heartland |
| 172 | AUTO_BLOCK_CROSSING | 64,36 | 1.5 | heartland |
| 173 | AUTO_BLOCK_HEAD_ON | 64,36 | 1.5 | heartland |
| 174 | AUTO_BLOCK_COLUMN | 65,36 | 1.5 | heartland |
| 175 | AUTO_BLOCK_GROUP | 64,36 | 1.5 | heartland |
| 176 | AUTO_BLOCK_BRIDGE | 84,3 | 1.0 | heartland |
| 177 | AUTO_BLOCK_SCATTER | 84,3 | 1.0 | heartland |
| 178 | AUTO_BLOCK_RETARGET | 64,36 | 1.5 | heartland |
| 179 | AUTO_HARVEST_PARKED | 60,40 | 2.0 | heartland |
| 180 | AUTO_BLOCK_ATTACK | 84,3 | 1.0 | heartland |
| 181 | AUTO_INF_SPOTS | 64,35 | 1.5 | heartland |
| 182 | AUTO_INF_VEHICLE | 64,37 | 1.5 | heartland |
| 183 | AUTO_CRUSH | 64,38 | 1.5 | heartland |
| 184 | AUTO_INF_SCATTER | 84,3 | 1.0 | heartland |
| 185 | AUTO_HARVEST_ORDERS | 60,38 | 1.5 | heartland |
| 186 | AUTO_FREE_UNIT | 58,44 | 1.5 | heartland |
| 187 | AUTO_CMIN_TELEPORT | 60,44 | 1.2 | heartland |
| 188 | AUTO_ORE_GROWTH | 85,-61 | 1.5 | heartland |
| 189 | AUTO_ORE_MINE | 52,34 | 2.0 | heartland |
| 190 | AUTO_GARRISON_ENTER | 94,3 | 2.0 | heartland |
| 191 | AUTO_GARRISON_FIRE | 96,4 | 2.0 | heartland |
| 192 | AUTO_GARRISON_EVICT | 96,4 | 2.0 | heartland |
| 193 | AUTO_GARRISON_TEN | 70,3 | 2.0 | heartland |
| 194 | AUTO_SIDEBAR_TEXT | 62,30 | 1.0 | heartland |
| 195 | AUTO_SIDEBAR_FRAME | 62,30 | 1.0 | heartland |
| 196 | AUTO_SIDEBAR_CLICK | 57,42 | 1.5 | heartland |
| 197 | AUTO_BUILD_HARRIER | 58,46 | 1.5 | heartland |
| 198 | AUTO_FORCE_FIRE_OWN | 59,44 | 1.2 | heartland |
| 199 | AUTO_AMMO_PIPS | 58,46 | 1.5 | heartland |
| 200 | AUTO_SIDEBAR_BUTTONS | 57,42 | 1.5 | heartland |
| 201 | AUTO_POWER_CREDITS | 57,42 | 1.5 | heartland |
| 202 | AUTO_RADAR | 57,42 | 1.5 | heartland |
| 203 | AUTO_RADAR_MAP | 57,42 | 1.5 | heartland |
| 204 | AUTO_RADAR_CLICK | 57,42 | 1.5 | heartland |
| 205 | AUTO_SPY_SATELLITE | 57,42 | 1.0 | heartland |
| 206 | AUTO_MOUSE_CURSOR | 57,42 | 1.5 | heartland |
| 207 | AUTO_EDGE_SCROLL | 57,42 | 1.0 | heartland |
| 208 | AUTO_SELECT_CURSOR | 57,42 | 1.5 | heartland |
| 209 | AUTO_ACTION_KEYS | 106,-2 | 1.5 | heartland |
| 210 | AUTO_INFANTRY_ACTION | 103,0 | 1.5 | heartland |
| 211 | AUTO_UNIT_ACTION | 60,46 | 1.5 | heartland |
| 212 | AUTO_BUILDING_AIRCRAFT_ACTION | 59,46 | 1.5 | heartland |
| 213 | AUTO_CLICK_SELF | 61,46 | 1.5 | heartland |
| 214 | AUTO_CLICK_ENTER | 61,46 | 1.5 | heartland |
| 215 | AUTO_CLICK_AIRFIELD | 59,47 | 1.5 | heartland |
| 216 | AUTO_CLICK_DEPOT | 59,46 | 1.5 | heartland |
| 217 | AUTO_CLICK_CAPTURE | 101,3 | 1.2 | heartland |
| 218 | AUTO_CLICK_HOSPITAL | 59,46 | 1.5 | heartland |
| 219 | AUTO_CLICK_MOVE | 60,48 | 1.0 | heartland |
| 220 | AUTO_CLICK_ATTACK | 104,2 | 1.2 | heartland |
| 221 | AUTO_CLICK_SELECT | 59,46 | 1.2 | heartland |
| 222 | AUTO_CLICK_SPY | 57,45 | 1.2 | heartland |
| 223 | AUTO_HOTKEYS | 62,30 | 1.5 | heartland |
| 224 | AUTO_UNIT_COMMANDS | 62,33 | 1.5 | heartland |
| 225 | AUTO_SELECTION_KEYS | 62,31 | 1.5 | heartland |
| 226 | AUTO_VIEW_KEYS | 62,31 | 1.5 | heartland |
| 227 | AUTO_SIDEBAR_KEYS | 57,42 | 1.5 | heartland |
| 228 | AUTO_TOOLTIPS | 57,42 | 1.5 | heartland |
| 229 | AUTO_PRIMARY_LABEL | 56,44 | 1.5 | heartland |
| 230 | AUTO_COMMAND_BAR | 79,31 | 2.0 | heartland |
| 231 | AUTO_DEBUG_KEYS | 62,31 | 1.5 | heartland |
| 232 | AUTO_MIND_CONTROL | 63,32 | 2.0 | heartland |
| 233 | AUTO_PSI_WAVE | 63,34 | 2.0 | heartland |
| 234 | AUTO_IVAN_BOMB | 63,34 | 2.0 | heartland |
| 235 | AUTO_BOMB_DEFUSE | 65,35 | 1.5 | heartland |
| 236 | AUTO_RADIATION | 57,32 | 1.2 | heartland |
| 237 | AUTO_CHRONO | 63,38 | 1.2 | heartland |
| 238 | AUTO_SUICIDE | 62,37 | 1.2 | heartland |
| 239 | AUTO_SPY_INFILTRATE | 56,44 | 1.0 | heartland |
| 240 | AUTO_STOLEN_TECH | 52,42 | 1.0 | heartland |
| 241 | AUTO_STOLEN_UNITS | 58,38 | 1.0 | heartland |
| 242 | AUTO_BUILT_COLLAPSE | 55,41 | 1.5 | heartland |
| 243 | AUTO_BUILDUP | 56,42 | 1.5 | heartland |
| 244 | AUTO_SELL_REVERSE | 57,42 | 1.5 | heartland |
| 245 | AUTO_MCV_UNDEPLOY | 58,44 | 1.5 | heartland |
| 246 | AUTO_WALL_LINE | 58,42 | 1.5 | heartland |
| 247 | AUTO_AA_TURRET | 56,44 | 1.5 | heartland |
| 248 | AUTO_PILLBOX | 54,43 | 1.5 | heartland |
| 249 | AUTO_GRAND_CANNON | 52,44 | 1.2 | heartland |
| 250 | AUTO_TESLA_COIL | 54,44 | 1.5 | heartland |
| 251 | AUTO_PRISM_TOWER | 56,43 | 1.2 | heartland |
| 252 | AUTO_GAP_GENERATOR | 58,43 | 1.2 | heartland |
| 253 | AUTO_AA_TRACKING | 53,43 | 1.2 | heartland |
| 254 | AUTO_BUILDING_EXPLOSION | 54,43 | 1.5 | heartland |
| 255 | AUTO_PRISM_MULTI | 58,44 | 0.8 | heartland |
| 256 | AUTO_GC_PLANT | 50,42 | 1.2 | heartland |
| 257 | AUTO_BUILDING_DAMAGE | 55,41 | 1.5 | heartland |
| 258 | AUTO_BUILDING_HEALTH | 55,58 | 0.6 | heartland |
| 259 | AUTO_BUILD_AIRFIELD | 55,41 | 0.8 | heartland |
| 260 | AUTO_VXL_VPL | 62,35 | 1.0 | heartland |
| 261 | AUTO_VXL_OCCLUSION | 96,4 | 2.0 | heartland |
| 262 | AUTO_CLICK_ON_PAD | 59,47 | 2.0 | heartland |
| 263 | AUTO_CLIFF_OCCLUSION | 76,24 | 1.5 | heartland |

### Known test-specific symptoms (non-blocking)

- Phase 29b / 29c economy smokes (AUTO_MCV_DEPLOY, AUTO_BUILD_SOVIET, AUTO_BUILD_DRONE, AUTO_PLACEMENT_RULES, AUTO_SELL_REPAIR, AUTO_LOW_POWER, AUTO_BUILD_*, AUTO_TECH_TREE, AUTO_SIDEBAR, AUTO_RALLY): verdicts are in game frames and finish well before frame 1800; each logs one `PASS` / `FAIL` line. A missing verdict line means the run ended early, not a pass. AUTO_BUILD_SHIP (shipyard exit + `ProductionAnim`, needs ~1600 frames) and AUTO_BUILD_SHAD (Nighthawk roof exit, needs ~1500 frames) finish closest to the limit. AUTO_BUILD_INFANTRY's hold check is occasionally flaky; rerun once before calling it a regression.
- AUTO_MUZZLE, AUTO_PRISM, AUTO_EXPLOSIONS, AUTO_BUILDING_AIM_8WAY (rewritten in 28o): units fire at the stock cadence (no cooldown reset) and each logs one `PASS` / `FAIL` line (8/8 for the two eight-tank smokes).
- AUTO_APOC (rewritten in 28o-1): a Rookie and an Elite Apocalypse fire at the stock cadence; `PASS 2/2` needs Burst 2 / 84 frames and Burst 4 / 60 frames with alternating barrels. AUTO_TNKD_SABOT logs two PASS lines (SABOT, then SABOTE after the forced promotion).
- AUTO_SQDG_ANCHOR / AUTO_SONIC_8WAY / AUTO_PRISM_COLORS / AUTO_PRISM_SHRAPNEL / AUTO_TESLA_BOLT / AUTO_TESLA_BOUNCE / AUTO_FLAK_ELITE / AUTO_CRITTER_BITE / AUTO_MIRAGE_DISGUISE / AUTO_MIRAGE_OWNER / AUTO_MIRAGE_FIRE_BLINK / AUTO_SUB_CLOAK / AUTO_CLOAK_SENSORS (28o) / AUTO_GUARD_HOLD / AUTO_GUARD_RETALIATE / AUTO_DOG_GUARD_AREA (stock guard): each logs one `PASS` line well before frame 1800 (frame 300 / about 20 / about 120 / about 120 / about 200 / about 100 / about 250 / about 150 / about 250 / about 470 / about 200 / about 180 / about 1300; the guard smokes at 22 / 20 / 12 game seconds). AUTO_MAP_CRITTERS logs `PASS 1/2` and `PASS 2/2`; its verdicts wait for game frames 600 and about 700, which may need more than 1800 render frames on a fast machine (recommended 2400). AUTO_SONIC_8WAY and AUTO_PRISM_COLORS are also visual checks: at 1800 the screenshot may fall between waves or beams, so judge the look live with their recommended `AUTO_FRAME` (16 / 120) and judge the matrix run by the `PASS` line.
- AUTO_DRONE_INFEST / AUTO_DRONE_TARGETS (29c-8 Terror Drone): each logs one `PASS` / `FAIL` line in game frames (about 750 / 240). AUTO_DRONE_INFEST needs eight 60-frame hits on the Rhino; AUTO_ROSTER_SPAWN must now spawn all 90 roster objects (89 before 29b-2c added CTECH) (the drone is no longer a known failure).
- AUTO_ORE_FIELD / AUTO_ORE_RENDER (29a-1 / 29a-2): each logs one `PASS` / `FAIL` line at render frame 30 (670 ore cells on heartland, a Power Plant on ore refused with `Overlay`; 670 ore sprites on their density frames). AUTO_ORE_RENDER turns on the debug spy satellite, so its screenshot shows the map unshrouded.
- AUTO_HARVEST_LOAD (29a-3a): logs one `PASS` / `FAIL` line in game frames, PASS about 1040 game frames after the start (40 bales at 18 frames each). At 1800 render frames the run reaches about 1000-1140 game frames depending on the frame rate (with `DEBUG_COMBAT=1` it can fall short of the PASS), and never the FAIL deadline (1500); a missing verdict line means the run ended early: rerun it with `AUTO_FRAME=2400` before calling it a regression.
- AUTO_HARVEST_UNLOAD / AUTO_HARVEST_CYCLE / AUTO_HARVEST_QUEUE / AUTO_HARVEST_DRY (29a-3b): each logs one `PASS` / `FAIL` line in game frames, PASS about 300 / 890 / 460 / 960 game frames after the start (FAIL deadlines 900 / 1500 / 1500 / 1500; DRY settles as soon as both miners sit idle). The first three end well inside 1800 render frames; DRY can fall short of its verdict at 1800 when render frames run ahead of game frames (2026-12-13: 801 game frames): rerun it with `AUTO_FRAME=2400` before calling a missing line a regression. The log also carries one `[harvest] ... unloaded: Multi1 +N credits` line per unload step. AUTO_HARVEST_ORDERS (29a-3c) clicks through the real cursor and logs one `PASS` / `FAIL` line about game frame 790 (FAIL 1000 game frames after the refinery stands); render frames run ahead of game frames, so at 1800 it may end before the verdict (recommended 2400). Its `[harvest-order] ... Harvest(..)` lines and its `[click] ... Enter ...: Dock` line (29s-8b-3a) are expected. AUTO_FREE_UNIT (29a-4) builds an Ore Refinery the real way (about 1240 game frames), places it from the factory and logs one `[free-unit] CMIN ...` line, then one `PASS` / `FAIL` line about game frame 1470 (FAIL 900 game frames after the placement); at 1800 render frames it ends before the verdict (recommended 3600). The refusal of the first site (`BridgeOrRamp`) is expected. AUTO_CMIN_TELEPORT (29a-5) logs one `PASS` / `FAIL` line about game frame 330 (FAIL 900 game frames after the miner is sent home); its `[chrono-warp]` and `[drone-infest] ... kicked out` lines are expected. From 29a-5 on, AUTO_FREE_UNIT's Chrono Miner also teleports home after its first load (one `[chrono-warp]` line per trip).
- AUTO_GARRISON_ENTER (29e-1): logs one `PASS` / `FAIL` line well before frame 1800 (FAIL 600 game frames after its click). Its `[garrison] ... entered`, `... -> Multi0` and one `... turned away` line (the fourth GI at a full cottage) are expected. AUTO_GARRISON_FIRE (29e-2) logs one `[auto-garrison-fire] Rhino destroyed` line about game frame 370 and one `PASS` / `FAIL` line about game frame 430 (FAIL at 900); its `[garrison] ... armed with` and `[combat fire hitscan] ... OccupyW` lines are expected. AUTO_GARRISON_EVICT (29e-3) logs one `PASS` / `FAIL` line about game frame 90 (FAIL at 600); its `[garrison] ... occupants out` lines (unload, red health, destroyed) are expected; the ejected GIs scatter to separate cells. AUTO_GARRISON_TEN logs one `PASS` / `FAIL` line about game frame 150 (FAIL 600 game frames after its click); one `[garrison] ... turned away ... (door true, 10 inside)` line (the eleventh GI) is expected, and no `[auto-target] attacker=<farmhouse> -> target=<GI>` line may appear.
- AUTO_SIDEBAR_TEXT (29s-0): logs one `Stock text: 4558 labels` line at start-up and one `PASS 10/10` / `FAIL` line at frame 5; the screenshot shows the Allied (light blue) and Soviet (yellow) credits, Ready, On Hold and queue count text at the top-left. FAIL without `RA2_ASSETS_DIR`.
- AUTO_SIDEBAR_FRAME (29s-2): logs one `[sidebar-frame] side 0, 720 lines, 9 cameo rows` line and one `PASS 5/5` / `FAIL` line at frame 10; the screenshot shows the Allied sidebar frame at the right with the Soviet frame beside it. FAIL without `RA2_ASSETS_DIR`.
- AUTO_SIDEBAR_CLICK (29s-3): clicks the GI cameo through the real cursor and logs three `[build-bar] left click on E1` lines, one `right click on E1: Some(Suspend)` line and one `PASS` / `FAIL` line at render frame 120, well before 1800; the screenshot shows the GI cell with On Hold, the count 3 and the build clock. AUTO_SIDEBAR (29s-3 on) judges the GI cell one frame after the lines resume (count 3, clock on) instead of at frame 220.
- AUTO_BUILD_HARRIER (29s-3 fix): logs `the line took 4 of 5 Harriers`, one `[production] ORCA ... refused, not buildable` line (no dock left), `parked on GAAIRC pad N` lines, one `first Harrier ... sent to` line and one `PASS` / `FAIL` line about game frame 1070 (the Harrier flies to a ground point and lands back on its pad). At 1800 render frames it may end before the verdict; rerun with `AUTO_FRAME=3000` before calling a missing line a regression.
- AUTO_FORCE_FIRE_OWN (29s-3 fix; step 4 added in 29f): four `step N: Ctrl-click` lines (step 4 on the ground beside the yard, logging `building under the mouse None` and an `AttackGround` order), `AttackGround` / `AttackOrder ... force_fire=true` order lines, `[combat impact] target=<plant>` lines (the Grizzly's one 105mm shell, then two Mavericks) and one `PASS` / `FAIL` line about game frame 460 (steps 2-4 wait for Harrier 1 to land), well before 1800. No Harrier may take a `[combat impact]` of its own missile.
- AUTO_AMMO_PIPS (29s-3 fix): logs `armed with 1 pip`, `fired: ammo 0, no pip` and `reloaded: ammo 1, one pip`, then one `PASS` / `FAIL` line about game frame 560 (FAIL 900 game frames after the order), well inside 1800 render frames.
- AUTO_SIDEBAR_BUTTONS (29s-4): clicks the sidebar buttons and the map through the real cursor; logs `[build-bar] Sell button` / `Repair button` / `tab 2`, `[sell-repair] click on GAPOWR` / `GAPILE`, `[sell] GAPOWR of Multi0 sold for 400`, one `[repair] GAPILE ... paid 1` line per repair step, `fully repaired` and `mode ended` lines, then one `PASS` / `FAIL` line about game frame 1210 (FAIL 900 game frames after the Power Plant is ordered). At 1800 render frames it may end before the verdict (recommended 2400): rerun it at 2400 before calling a missing line a regression.
- AUTO_POWER_CREDITS (29s-5): logs `settled at game frame N: pips (g, y, r)`, `[sell] GAPOWR of Multi0 sold for 400`, `the stock roll [...]` and `first credits step shows 10050`, then one `PASS` / `FAIL` line about game frame 285 (FAIL 900 game frames after the base stood), well inside 1800 render frames.
- AUTO_RADAR (29s-6a): logs the `[radar]` state changes (Inactive -> Activating -> Active, then Deactivating -> Inactive after the sale) and `open after N s` (about 2.2 s wall clock), then one `PASS` / `FAIL` line about game frame 185, well inside 1800 render frames.
- AUTO_RADAR_MAP (29s-6b): logs `[radar-map] 76 x 154 cells` and `106 x 108 pixels at zoom 0.701`, the `[radar]` opening, then one `PASS` / `FAIL` line about render frame 230, well inside 1800 render frames.
- AUTO_RADAR_CLICK (29s-6c): logs four `[radar-click] view to ...` lines and one `left press ... with units selected` line, then one `PASS` / `FAIL` line about render frame 340, well inside 1800 render frames.
- AUTO_SPY_SATELLITE (29s-6d): builds the Spy Satellite Uplink through the tech tree (about 920 game frames) and logs `[spy-sat] map revealed` / `map shrouded again`, then one `PASS` / `FAIL` line about game frame 1320. At 1800 render frames it may end before the verdict (recommended 3000); the `[place] ... Err(...)` lines are its spot search.
- AUTO_CELL_OCCUPANCY (29g-1): logs one `PASS` / `FAIL` line about game frame 210, well before 1800. `off_track` in the line counts frames a turning tank arcs into a third cell; it is reported, not judged.
- AUTO_BLOCK_CROSSING / AUTO_BLOCK_HEAD_ON / AUTO_BLOCK_COLUMN / AUTO_BLOCK_GROUP / AUTO_BLOCK_BRIDGE (29g-2a) / AUTO_BLOCK_SCATTER / AUTO_BLOCK_RETARGET (29g-2b): each logs one `PASS` / `FAIL` line about game frame 180-460. AUTO_HARVEST_PARKED (29g-2b) logs one line like AUTO_HARVEST_UNLOAD; its `[harvest] ... scattered` line is expected. `[blocked] ... Stop` lines in BLOCK_GROUP are expected (the units that stop near the taken goal). AUTO_BLOCK_ATTACK (29g-2c) logs one line about game frame 520; its `[blocked] ... attacks` and `... gone, drives on` lines are expected. AUTO_INF_SPOTS / AUTO_INF_VEHICLE / AUTO_INF_SCATTER (29g-3) and AUTO_CRUSH (29g-4) each log one line about game frame 150-230; `[walk-blocked] ... Stop` lines in AUTO_INF_SPOTS (the two GIs that stop beside the full goal cell) and one `[crush]` line in AUTO_CRUSH are expected. AUTO_CRUSH fails if the crushed GI plays a die anim (stock removes it at once).
- AUTO_CLICK_HOSPITAL (29s-8b-5): sets the game speed to a quarter from frame 60 and logs one `PASS` / `FAIL` line about render frame 530, well before 1800; its `[hospital] ... entered`, `... healed` and `... left` lines are expected.
- AUTO_CLICK_MOVE (29s-8b-6): six real-cursor clicks (the last pans the camera to the cliff at 65,31) and one `PASS` / `FAIL` line about render frame 800; `[click] ... Move ...` / `NoMove ...: Refused` and `[rally] ... rally point` lines are expected.
- AUTO_CLICK_ATTACK (29s-8b-7): four real-cursor clicks and one `PASS` / `FAIL` line about render frame 250; `[click] ... Attack / AttackGround / AttackMove / Move / Sabotage` and `DEMOLISH:` lines (the Tech Outpost blown up) are expected.
- AUTO_CLICK_SELECT (29s-8b-8): eight real-cursor clicks and one `PASS` / `FAIL` line about render frame 250; it switches to the right-click mode for its last two steps and back.
- AUTO_CLICK_SPY (29s-8b-9, 29h-6): one real-cursor click and one `PASS` / `FAIL` line about game frame 400 (the spy goes into the plant and Multi1 blacks out); one `[click] ... Capture ...: Infiltrate` and one `[infiltrate] ... Blackout` line are expected.
- AUTO_HOTKEYS (29s-9a): presses twelve key combinations through `ButtonInput` and logs one `[hotkey] ...` line per command (12 lines) and one `PASS 12/12` / `FAIL` line at render frame 60; `[hotkey] 90 keys bound` with the loose `Keyboard.ini`, 91 with the `local.mix` copy.
- AUTO_UNIT_COMMANDS (29s-9b): presses D, D, S, G and X through `ButtonInput`; logs `[hotkey]` and `[unit-command] ... deploy key / stop key / guard key / scatter key` lines, one line per check and one `PASS 4/4` / `FAIL` line at render frame 340, well inside 1800.
- AUTO_GROUP_SELECTION / AUTO_GROUP_COLORS (29s-9c): press the team keys through `ButtonInput`; they log `[control-group] team N ...` lines, then one `PASS 6/6` / `PASS 2/2` / `FAIL` line at render frame 90 / 70, well inside 1800. Their cameras moved to 79,31 and 62,31.
- AUTO_TYPE_SELECT (29s-9d-1, row 17, replaces AUTO_TAB_FILTER): taps and holds T and drags bands through `ButtonInput` and the cursor; logs `[type-select] T: ...` and `[band] ...` lines, then one `PASS 7/7` / `FAIL` line about render frame 110, well inside 1800. The long-hold step waits 0.7 s of wall clock.
- AUTO_SELECTION_KEYS (29s-9d-2, row 225): presses P, U, Shift+U, Y, N and M through `ButtonInput`; logs `[select-keys] ...` lines (P, U, Y, N, M with their `MSG:` labels), then one `PASS 9/9` / `FAIL` line at render frame 120, well inside 1800.
- AUTO_VIEW_KEYS (29s-9e, row 226): deploys an MCV and presses Ctrl+F1, Right, Alt+Right, F1, H, numpad 5 and F through `ButtonInput`; logs `[view-keys] ...` lines and the measured scroll (`... px over N game frames, want ...`), then one `PASS 7/7` / `FAIL` line at render frame 150, well inside 1800. Edge scrolling is off until the verdict, then restored (live runs scroll with the mouse again).
- AUTO_SIDEBAR_KEYS (29s-9f, row 227): deploys an MCV, places two Power Plants and a Barracks, presses E, R, K, L, L through `ButtonInput`, then orders a Power Plant and presses Q once it is done (about game frame 560); logs `[build-bar] tab N` / `Repair button` / `Sell button` / `tab key 0: place GAPOWR` lines and one `PASS 6/6` / `FAIL` line, inside 1800 render frames.
- AUTO_TOOLTIPS (29s-10a/b, row 228): drives the cursor over the vehicle tab, a cameo, the power bar, the scroll-up button and the radar's Options / Diplomacy buttons, then over the Power Plant and open ground on the map (the tactical tip, 29s-10d), timed in wall-clock ms; logs one `[tooltip] ...` line per tip shown, one `[build-bar] Briefing button clicked (no dialog yet)` line and one `PASS 11/11` / `FAIL` line about 15 s after the strip is ready, well inside 1800. The screenshot shows the first cameo's tip.
- AUTO_PRIMARY_LABEL (29s-10c, row 229): selects the primary Barracks, the other Barracks, the Power Plant, then both; logs `[primary-label] ...` lines and one `PASS 4/4` / `FAIL` line at render frame 94. The screenshot shows the `Primary` and `Power = N Drain = M` labels.
- AUTO_COMMAND_BAR (29s-11, row 230): clicks the command bar buttons through the real cursor; logs one `[command-bar] ButtonList=...` line, one `side 0, W x H: N tiles, buttons [...]` line, `[command-bar] Team01 left / right click`, `Guard / Deploy / TypeSelect button`, `closed` / `opened` and `[control-group] team 1 ...` lines, one line per check and one `PASS 12/12` / `FAIL` line about 8 s (wall clock) after the bar is drawn, well inside 1800. The screenshot shows the open bar.
- AUTO_DEBUG_KEYS (29s non-stock review, row 231): needs `DEBUG_HUD=1` (the matrix sets it); presses plain A, Z, F5, F8, F12, then Ctrl+Shift with each through `ButtonInput`; logs one line per check and one `PASS 6/6` / `FAIL` line at render frame 80. The stock `[hotkey] ToggleAlliance` / `PlanningMode` / `Taunt(N)` lines, `Turret rotation: ON` and `[controls] switched to right-button orders` are expected.
- AUTO_MIND_CONTROL (29h-1, row 232): a Yuri takes one hold-fire Grizzly, then the other (the first goes back to Multi1), is killed (the second goes back), and a second Yuri takes the first again and stays selected; logs `[mind-control] ... took ...` / `... freed back to Multi1` lines and one `PASS 4/4` / `FAIL` line about game frame 220, well inside 1800. The screenshot shows the link line from the selected Yuri to its Grizzly.
- AUTO_PSI_WAVE (29h-1b, row 233): a Yuri deploys and pulses once; logs `[psi-wave] ... pulsed PsiWave`, two `[combat impact] ... weapon=PsiWave` kills (an enemy GI and an own GI), `... undeploys after 150 game frames` and one `PASS 6/6` / `FAIL` line about game frame 160 after the order, well inside 1800.
- AUTO_IVAN_BOMB (29h-2, row 234): two Ivans bomb a hold-fire Grizzly and GI V; V is killed and its bomb goes off at once, sparing Ivan B (its planter: stock blasts skip their source); the smoke then kills B, who blows up; the Grizzly's bomb goes off 451 game frames after planting and kills the Grizzly and the GI beside it. Logs `[ivan-bomb] ... planted` / `... exploded` / `IVAN ... blew up as he died` lines, three `IvanBlast at` lines and one `PASS 6/6` / `FAIL` line about game frame 455 after the orders; render frames run ahead of game frames, so it needs about 1200 render frames, inside 1800.
- AUTO_BOMB_DEFUSE (29h-2b, row 235): an engineer walks within `BombSight=4` of an enemy bomb on an own Grizzly, sees it at the next 45-frame pass, defuses it with `DefuseKit`; the other Grizzly's bomb goes off on time. Logs `[ivan-bomb] ... defused`, two `IvanBlast at` lines (the other Grizzly, then its Ivan) and one `PASS 6/6` / `FAIL` line about game frame 455 after the orders; it needs about 1200 render frames, inside 1800.
- AUTO_RADIATION (29h-3, row 236): a Desolator kills a GI with one rad beam, deploys and erupts at his cell (a site of 500, spread 10); the GIs at 2 and 5 cells die of radiation in that order, the Grizzly at 6 cells loses 4 a hit, the GI at 12 cells and the Desolator stay unhurt; he erupts again 334 game frames later, undeploys, and the site runs out. Logs two `[radiation] RadEruptionWeapon left 500 at ...` lines, two `[psi-wave] ... pulsed RadEruptionWeapon` lines and one `PASS 8/8` / `FAIL` line about game frame 1050 after the deploy order. At 1800 render frames it can end before the verdict (the site lasts 666 frames after the refire): rerun it with `AUTO_FRAME=2400` before calling a missing line a regression.
- AUTO_CHRONO (29h-4, row 237): Chrono Legionnaires hold and erase a GI and a Grizzly (two chained), and one teleports 10 cells mid-hold, then chases a target out of range to 3-4 cells from it; logs `[temporal] ... holds / warped out / let go`, two `[teleport] ... locked N frames` lines and one `PASS 8/8` / `FAIL` line about game frame 245, well inside 1800.
- AUTO_SUICIDE (29h-5, row 238): a Terrorist blows himself up at a hold-fire Grizzly (it loses 56-112), a second Terrorist shot dead explodes too, then Demolition Truck A blows up at the Grizzly and its blast sets off truck B. Logs `[death-weapon] ... fired its suicide weapon` / `... fired TerrorBomb / Demobomb as it died` lines, two `[radiation] Demobomb left 100` lines and one `PASS 8/8` / `FAIL` line about game frame 370, well inside 1800.
- AUTO_SPY_INFILTRATE (29h-6, row 239): five Multi0 spies walk into a Multi1 Power Plant, Ore Refinery, Battle Lab, War Factory and Barracks and a Multi1 spy and a Multi0 engineer into the Multi0 Air Force Command, then Multi0 builds a Grizzly and a GI that must come out veteran; logs the placements (one `Err(Occupied ...)` / `Err(NotBuildable ...)` per refused site is expected), six `[infiltrate] spy ... infiltrated ...` lines, one `[capture] engineer ... inside the footprint: Some(true)` line, `MTNK / E1 ... out` lines and one `PASS 11/11` / `FAIL` line about game frame 550, inside 1800.
- AUTO_STOLEN_TECH (29h-7, row 240): Multi0 and Multi1 order the four stolen-tech infantry (refused), two spy waves steal the Allied and the Soviet tech from Multi2's Battle Labs (Multi2 switches from Americans to Russians between the waves), then both houses order again; logs `[production] ... refused, not buildable` lines (five before, one after: the second Yuri Prime, `BuildLimit=1`), four `[infiltrate] ... StealTech` lines, `stopped short ... walks to ... again` retry lines (expected) and one `PASS 4/4` / `FAIL` line about game frame 1050, inside 1800.
- AUTO_STOLEN_UNITS (29h-7, row 241): the Chrono Commando, Psi Commando, Chrono Ivan and Yuri Prime fire their stock weapons one at a time (six steps, each selecting its unit with the camera on it); logs `[auto-stolen-units] step N` lines, `[teleport]`, `[mind-control] ... took`, `[ivan-bomb]`, `[psi-wave]` lines, one `[building collapse]` line (the Tesla Reactor) and one `PASS 7/7` / `FAIL` line about game frame 1310. At 1800 render frames it may end before the verdict (recommended 3000; on 2026-12-19 a 2400 run ended at step 6): rerun it at 3000 before calling a missing line a regression. The Chrono Ivan dying in his own bomb blast is expected.
- AUTO_BUILT_COLLAPSE (29h-7, row 242): builds a Power Plant from the yard, places it, and a Multi1 Chrono Commando blows it up with `FakeC4`; logs one `[building collapse]` line and one `PASS 3/3` / `FAIL` line about game frame 545 (25 after the plant stands), well inside 1800.
- AUTO_BUILDUP (29b-2a, row 243): an MCV deploys (its yard builds up for 28 game frames and a sale mid-buildup is refused), then a Power Plant and a Patriot are built and placed from the factory; logs `[construction] ... opened` lines and one `PASS 7/7` / `FAIL` line about game frame 1170 (FAIL by game frame 1400). Render frames run ahead of game frames, so at 1800 it may end before the verdict (recommended 3000): rerun at 3000 before calling a missing line a regression. One `[sell] GACNST of Multi0 refused: still building up` line is expected. AUTO_FREE_UNIT's miner now arrives about 47 game frames after the placement (the refinery's buildup).
- AUTO_SELL_REVERSE (29b-2c, row 244): a Power Plant and then the yard are sold; logs `[sell] ... selling: refund N at the end, crew [...]` and `... sold for N` lines and one `PASS 3/3` / `FAIL` line about game frame 171, well inside 1800 (one `second GAPOWR killed at stage 10` line is expected). The crew (one E1 from each plant; three men, at most one ENGINEER, from the yard) stays on the map. From 29b-2c on, a sale pays at the end of the reversed buildup: AUTO_SELL_REPAIR, AUTO_SIDEBAR_BUTTONS, AUTO_POWER_CREDITS, AUTO_RADAR and AUTO_SPY_SATELLITE log `[sell] ... selling` before `sold for`.
- AUTO_MCV_UNDEPLOY (29b-2d, row 245): the yard is selected and clicked to open ground through the real cursor; logs `[redeploy] ... packs up to drive to ...`, `[sell] GACNST ... packed up into AMCV on ...` and one `PASS` / `FAIL` line about game frame 217, well inside 1800.
- Timing flakes seen in the 2026-12-16 matrix (rerun once before calling a regression): AUTO_HARVEST_PARKED (no unload within 900 game frames), AUTO_EDGE_SCROLL (`full_speed: false`: the scroll inertia ramps on wall-clock system ticks, so a loaded machine measures about 11 px instead of 13 per game frame). AUTO_STOLEN_UNITS needs `AUTO_FRAME=3000` (PASS 7/7 about game frame 1310); at 1800 it ends after step 4 and at 2400 after step 6 without a verdict.
- AUTO_WALL_LINE (29f-0, row 246): builds three Allied Walls from the factory; the second joins the first five cells away (one `[wall] GAWALL of Multi0 at ... joins 4 segments` line), the third stands alone six cells north; logs one `PASS 6/6` / `FAIL` line (the sixth check: each wall along the run draws in front of its west neighbour) about game frame 410, well inside 1800.
- AUTO_AA_TURRET (29f-0b, row 247): a Patriot and a Flak Cannon turn to a Kirov at the stock `ROT=`; one `PASS 4/4` / `FAIL` line about game frame 115, well inside 1800.
- AUTO_PILLBOX (29f-1, row 248): a Pill Box and a Sentry Gun fire at GIs; one `[auto-pillbox] both guns fire on the ground` line and one `PASS 8/8` / `FAIL` line (the seventh check: the Sentry Gun's flash at its turret pivot plus its FLH; the eighth: both guns fire on a ground cell) about game frame 185, well inside 1800.
- AUTO_GRAND_CANNON (29f-1, row 249): the Grand Cannon turns 180 degrees in about 128 frames, recoils its barrel and stops on low power; one `PASS 6/6` / `FAIL` line about game frame 440, inside 1800.
- AUTO_TESLA_COIL (29f-2, row 250): the coil charges 28 frames, Tesla Troopers overpower it; `[delayed-fire] ... charging`, `[overpower] ...` and `[power] TESLA ... offline` / `back online` lines are expected; one `PASS 6/6` / `FAIL` line about game frame 370; at 1800 render frames it can end before the verdict (recommended 3600).
- AUTO_PRISM_TOWER (29f-3, row 251): two Prism Towers support a third; `[prism] ... supports`, `... charges with 2 supporters`, `... support beam ...` and `[combat impact] ... dmg=480` lines are expected; one `PASS 4/4` / `FAIL` line about game frame 190, inside 1800 (recommended 2400). Under load the first shot can come 2 game frames early (2026-12-19: FAIL 3/4 on the charge-timing check); rerun at 2400 before calling it a regression.
- AUTO_GAP_GENERATOR (29f-4, row 252): a Multi1 Gap Generator turns a fogged cell black and back; `[gap] ... jams 10 cells` / `... stops jamming` lines are expected; the gap stays black about five seconds before the sale; one `PASS 5/5` / `FAIL` line about render frame 490 (recommended 900).
- AUTO_AA_TRACKING (29f-0b, row 253): a Kirov flies ten cells past a Patriot and a Flak Cannon; logs two `faces the Kirov` lines and one `PASS 5/5` / `FAIL` line when it arrives, about game frame 620, well inside 1800 (the Patriot stays on it, the Flak Cannon turns no faster than ROT 8 and keeps up, both sweep and fire, the Kirov is hit).
- AUTO_BUILDING_EXPLOSION (29f-1, row 254): a Pill Box, a Sentry Gun and a Barracks are destroyed one at a time at a quarter game speed; logs `three buildings stand`, one `... destroyed` line per building and one `PASS 3/3` / `FAIL` line about game frame 200 (one stock `Explosion=` anim per foundation cell, on the cell's ground), well inside 1800.
- AUTO_PRISM_MULTI (29f-3, row 255): three Prism Towers each fire at their own Apocalypse and an idle fourth one supports; `[prism] ... charges with 0 supporters` lines for the armed towers, `... supports ...` lines from the idle one, and one `PASS 3/3` / `FAIL` line about game frame 190, well inside 1800. Later `supports` lines from an armed tower whose Apocalypse died are expected (it is no longer attacking).
- AUTO_GC_PLANT (29f-1, row 256): a Grand Cannon shells an enemy Power Plant; one `shell N took D` line per hit (about 234 each) and one `PASS 2/2` / `FAIL` line about game frame 510, inside 1800.
- AUTO_BUILDING_DAMAGE (29b-3, row 257): the yard is set to half strength and back (stock art.ini `*Damaged` anims, fire, damaged body frame), the Power Plant to half while it still builds up (it must open burning on its damaged frame), then the cottage CAEUR1 at (96,5) is destroyed and leaves its `LeaveRubble=yes` rubble (frame 3), and a Power Plant placed on the rubble is refused (`Err(Overlay(..))`); one `PASS 6/6` / `FAIL` line about game frame 600, inside 1800 (recommended 1500).
- AUTO_BUILDING_HEALTH (30.0 fix, row 258): every Building Tuner art and every roster building is spawned for Multi0 through `StructureSpawner::spawn` at frame 30; at frame 31 each must carry `Health` at its stock `Strength=`, `ActorInfo`, an `Owner` and its cells. One `PASS 80/80` / `FAIL` line at frame 31, well inside 1800.
- AUTO_BUILD_AIRFIELD (30.0 fix, row 259): an MCV deploys, a base is placed, then the Air Force Command (`AMRADR`, `Image=GAAIRC`) is built from the sidebar and placed from the factory; the real cursor hovers it and the smoke checks its stock health, owner, cells, `ggairc_a/b/c` anim layers, `MouseOver` and health pips. One `PASS` / `FAIL` line about game frame 830; render frames run ahead of game frames, so 1800 can end before the verdict (recommended 3000): rerun at 3000 before calling a missing line a regression.
- AUTO_VXL_VPL (30.1-0, row 260): a Grizzly and a Rhino on hold fire; the smoke predicts each tank's stock VPL colours, captures the screen at render frame 60, moves the tanks to an undrawn render layer and captures again at frame 70; one `PASS 2/2` / `FAIL` line about render frame 72 (per tank: matched / changed pixels, dark and lit counts), well inside 1800.
- AUTO_VXL_OCCLUSION (30.1-2, row 261): voxels and sprites share one depth in the actor camera; a Grizzly behind the cottage at (96,5) must be partly hidden by it, and a GI one row in front must draw over the Grizzly; one `PASS 2/2` / `FAIL` line about render frame 120 (recommended `AUTO_FRAME=130`), well inside 1800.
- AUTO_CLICK_ON_PAD (30.1 fix, row 262): a Harrier parked on its pad and a Grizzly on a Service Depot are picked over the building under them (stock `Get_Selectable_Object`); the real cursor rests on each and clicks, then on the airfield beside the Harrier and the depot below the Grizzly (the stock pick ellipse must not reach them); one `PASS 10/10` / `FAIL` line at render frame 170, well inside 1800. AUTO_FORCE_FIRE_OWN now starts its steps 2-4 once Harrier 1 is home (PASS about game frame 460).
- AUTO_CLIFF_OCCLUSION (30.1-3, row 263): terrain and objects share the stock Z buffer. A GI behind the cliff at (76, 24) must show at most half of itself; a GI on flat ground and the cottage at (96, 5) must show at least 95 % (their own ground must not cut them). The smoke hides the terrain and each object in turn and takes seven captures (render frames 40-130). It logs one `[auto-cliff-occlusion] GIs on ...` line and one `PASS 3/3` / `FAIL` line at about render frame 132, well inside 1800 (recommended 140). On 30.1-3: 5 of 139, 134 of 139, 3136 of 3140.
- AUTO_ROCKETEER_SWARM: needs ~3000 frames with 4 Patriots (PASS ~38 s). At the mandatory 1800 the run ends around 18/20 kills without a PASS / FAIL line; that is not a regression.
- Visual-only smokes (no PASS / FAIL line): AUTO_DEATH_VARIANTS, AUTO_FLAMEGUY, AUTO_WRECKAGE, AUTO_VETERANCY, AUTO_ELITE, AUTO_ELITE_GI, AUTO_VFX, AUTO_VFX_CROSS, AUTO_AA_PATRIOT, AUTO_KIROV_VS_KIROV (interactive). Judge them by `Screenshot saved` and a clean log.
- AUTO_V3_4WAY / AUTO_V3_DIAG / AUTO_V3_MINRANGE / AUTO_V3_MAXRANGE: recommended `AUTO_FRAME` is shorter than 1800 (130 / 300 / 900 / 300 respectively) — running at 1800 is safe but produces ~50 s of post-impact idle. Smokes spawn launchers at frame 5, fire/impact early, and stay idle until the screenshot frame. Pass criteria: at least one `[combat impact] target=...` line per launcher and zero `[missile lifetime cap]` warnings.
- AUTO_V3_PREFIRE / AUTO_V3_TRAIL: assertion fires at frame 180 regardless of `AUTO_FRAME`, so the universal `AUTO_FRAME=1800` works without a per-smoke override (action completes ~frame 109, then idle until screenshot). Each smoke logs an explicit `PASS` / `FAIL` line — look for `[auto-v3-prefire] PASS` and `[auto-v3-trail] PASS`. Pass criteria:
  - **AUTO_V3_PREFIRE**: `peak_dwell ≥ PRE_FIRE_TICKS` (= 18) AND `dwell_window ≥ PRE_FIRE_TICKS - 1` (= 17). The `-1` accounts for the counter going 0→1 on settle frame and reaching N exactly N-1 frames later.
  - **AUTO_V3_TRAIL**: `trail_burst_count ≥ 15` (4 V3 launchers × ~7 puffs each ≈ 28; assertion floor is 15). Counts both `EmitterPreset::Smoke` and `EmitterPreset::SmokeTrail` events so the gate stays robust if V3 swaps presets. Also requires at least one `MissileTrail` component observed during flight.

### Step 3: Aggregate and Report

After all tests complete, report:

- Total: Passed N / 263, Failed N / 263
- Per-test symptom summary (only non-baseline warnings)
- Any new or unexpected symptoms not in the known list above

## Error Handling

- If `cargo build --release` returns non-zero, abort the whole run with `exit 1`. Do not run individual smokes against a stale binary.
- If any per-test cargo invocation exits without writing the `Screenshot saved` marker, classify the row as FAIL and continue to the next test -- a single failed smoke must not block the matrix.
- If the harness panics or `pkill -f openra2-rust` is required mid-matrix, record the row that triggered it AND the row that was next-up so the matrix can be resumed deterministically.
- On any hook-blocked invocation (timeout-too-short, AUTO_FRAME-without-AUTO_SCREENSHOT), surface the blocker to the user; do not paper over by retrying with looser env.

## Security

- All env vars are constants from the hard-coded matrix below. Never pass user-supplied values into the `AUTO_<NAME>=...` slot.
- Log files are written under `/tmp/auto_*.log` only. Refuse any caller request to redirect output to absolute paths outside `/tmp/`.
- The matrix is read-only intent: this command never modifies the working tree, never `git checkout`s a different ref, never amends. Any deviation is a bug.
- The kill step (`pkill -f openra2-rust`) is the only process operation. It must NOT include `-9` (SIGKILL) or pattern-match anything broader than `openra2-rust`.

## Security Checklist

- [ ] `WAYLAND_DISPLAY` validated before launch.
- [ ] Working tree clean before launch.
- [ ] All env-var names in the matrix sanitized against `[A-Z_]+`.
- [ ] No stale openra2-rust process before launch.
- [ ] Per-test output redirected only under `/tmp/auto_*`.
- [ ] No `--no-verify` / `--force` / `--no-edit` paths anywhere in the command.

## Important

- AUTO_FRAME=1800 is mandatory -- never reduce it. This gives 60 seconds at 30fps for proper validation.
- AUTO_SCREENSHOT must be set for each test -- without it, the auto_screenshot_system is never registered and the test runs forever with no exit mechanism.
- WAYLAND_DISPLAY=wayland-0 is required for GPU context in SSH/headless environments.
- Run tests one at a time -- each test spawns a full Bevy app with GPU context.
- Kill any stale openra2-rust processes before starting: `pkill -f openra2-rust || true`

---
name: ra2-render-architecture
description: Render Architecture v2 (Phase 30.1) research — stock RA2 single Z buffer (voxels blit like SHPs), Bevy 0.20 depth and batching facts, recommended one-depth design and migration order
---

# RA2 Render Architecture v2

Research for Phase 30.1 (ROADMAP "Phase 30.1: Render Architecture v2"), which follows the Bevy 0.15 to 0.20 upgrade (Phase 30.0).
Sources: a 2026-12-01 deep-research run (21 sources, 23 of 25 claims
confirmed by 3-vote verification) cross-checked against the local
gibbo101/ra2-decomp clone. Read this before designing any change to
how VXL, SHP or VFX layers are ordered.

## The Problem in This Port

- VXL units draw through `Camera3d` with a depth buffer (`VXL_LAYER`).
- SHP sprites (infantry, buildings, animals, VFX, overlays) draw through
  `Camera2d`, sorted by the painter's algorithm (`z_from`: screen Y plus
  height).
- The passes share no depth and are composited by `Camera.order` only:
  a sprite cannot occlude a voxel, a submerged hull shows over the sea,
  and depth-tested effects (sonic wave, laser, electric bolt) draw on top.

## Stock RA2 / YR Depth Model (verified)

One shared Z buffer for every draw type. Checked in the local decomp:

- `ZBuffer` class (`include/zbuffer.h`, `src/zbuffer.cpp`): 16-bit
  values, `ZBUFFER_MAX 0x8000`, scrolls with the view (`Set_Scroll`,
  `Get_Scroll_Delta`, `Pan`).
- Every blit computes Z the same way (`RLE_Blit` / `Bit_Blit` in
  `src/blowfish.cpp`): start from the screen row of the shape's bottom
  edge relative to the Z buffer scroll (`Get_Scroll_Delta`), add
  `zdepth` (the caller's zadjust), then step per row by the
  `ZGradientType` (`ZGRAD_GROUND`, `ZGRAD_90DEG`, `ZGRAD_135DEG`; table
  `ZGradients[]` is data, not decompiled), or read per-pixel values from
  a z-shape surface when one is given. Z is in screen pixels.
- `Draw_Shape(..., height_offset, zgrad, ..., z_shapefile, z_shapenum,
  z_off)` (`include/draw.h`) is the common entry. Buildings pass a
  z-shape (`BUILDNGZ`), most objects a gradient.
- Height to Z: `Tactical::Z_Lepton_To_Pixel(lepton) = lepton *
  ZPixelsPerLepton + fudge + 0.5`, with `ZPixelsPerLepton = sin(60deg)
  * 60 / CELL_LEPTON_DIAG` (`src/tactical.cpp`). Terrain objects use
  `zadjust = -Z_Lepton_To_Pixel(Height)` plus small constants
  (`src/terrain.cpp:256`).
- Voxels are NOT depth-tested per voxel against the scene. A voxel is
  rendered into an offscreen voxel bitmap (`VoxelSurface`,
  `src/voxdrsys.cpp`), cached as an RLE image, then blitted like an SHP:
  `TechnoClass::Techno_Blit_Voxel` (`src/techno.cpp:5600`) calls
  `RLE_Blit(..., Get_Z_Adjust(), Get_Z_Gradient(), ...)`; technos
  default to `ZGRAD_90DEG` (`include/techno.h:375`).
- `VoxelDrawZBuffer` / `UseBuffer=yes` (SHAD, SCHP, SCHD, HIND) is a
  private per-draw buffer for a voxel hiding its own parts, not the
  shared buffer.
- Lines test the shared buffer per pixel:
  `XSurface::Draw_Depth_Shaded_Line(cliprect, start, end, color,
  start_depth, end_depth, write_depth)` (`src/xsurface.cpp:300`).
- Community RE (YuriPlanet/vera20k PRs 4746, 3604, 2355): tests compare
  a signed candidate and store the low 16 bits; infantry pass zadjust
  -10, `DrawSHP` adds -2; matches the decomp structure above.

Consequence: the stock-faithful target is one Z model where VXL, SHP,
terrain and lines all get "bottom screen row + zadjust, stepped by a
gradient or a z-shape". Making sprites match per-voxel 3D depth would
be less faithful than making voxels write sprite-style depth.

## Stock Voxel Lighting (VPL, verified 2026-12-21)

Phase 30.1-0. Sources: meastes `techno.cpp` / `voxdrsys.cpp` /
`voxlib.cpp`, clone_ra2 `voxel.cpp` / `matrix3d.cpp`, and `game.exe`.
The decomps disagree on the light call, and `game.exe` decides.

- **`voxels.vpl`** (`local.mix`, 8976 bytes):
  - Layout: a 16-byte header (`RemapStart=16`, `RemapEnd=31`,
    `LUTCount=32`, unused), then a 256-colour 6-bit palette, then
    32 sections x 256 palette-index lookups.
  - Section 8 is the identity (199 of 256 entries map to themselves,
    1.00x brightness). Against the VPL palette, section 0 is about
    0.62x, section 16 about 1.24x and section 31 about 1.68x.
  - Remap entries 16-31 only ever map to other entries in 16-31.
- **Pipeline per voxel**: section = shade table[normal index]; index =
  VPL[section][colour index]; RGB = the owner's unit palette with the
  house remap (`ColorSchemes[House->Scheme]->Converter`, applied at
  the blit).
- **Shade table: diffuse plus specular.**
  - `game.exe` 0x6D24E0 (the techno voxel render) calls 0x7170D0, the
    specular `Precalculate_Light`, with strength 3.0f. meastes is right
    here; clone_ra2's diffuse-only call is wrong.
  - Per normal n of the layer-0 normal table:
    - `d = n.L`;
    - `h = n.normalize(L + V)`;
    - `s = h / (3 - 3h + h)`;
    - section = `(unsigned char)((max(d,0) + max(s,0)) * 16)`. The cast
      truncates; the result can reach 32, so clamp to 31.
  - Normal indices 253-255 are fixed at 16.
- **Light and viewer.**
  - Screen-space light `L = RotateY(0.785375) * (-0.70710599,
    -0.70710599, 0) = (-0.5, -0.707, 0.5)`. The angle is read from
    `game.exe` 0x79ACF0. View space has x right, y up (the screen flips
    it) and z toward the viewer.
  - The light is taken into model space by the rigid inverse of
    `IsometricViewMatrix * draw matrix`:
    - `IsometricViewMatrix = I.RotateX(-60deg).RotateZ(-45deg)`;
    - the draw matrix is `RotateZ((Dir32 - 8) * -2pi/32)` (no scale)
      from `LocomotionClass::Draw_Matrix`.
  - V is `inverse(identity) * (0,0,1)` = model +z (`0x839A70` is set to
    identity at start-up).
  - Neither L nor V uses the HVA layer matrix, so per-section HVA
    motion does not move the light.
- **Lit faces in practice**: with L in model space for a Grizzly,
  faces turned to the screen's lower left and toward the viewer are
  brightest (around section 23); tops sit around section 4 plus a
  specular rim.
- **Check**: an offline render of `gtnk` with this formula matches the
  stock Grizzly picture at four facings. The same render with diffuse
  only is clearly too dark. Script:
  `scratchpad/py/stock_render.py` (session scratch, not kept).
- **Colour check**: use the stock remap (`stock_remap_ramp`, `palette.rs`), not an invented ramp. With DarkBlue the render is still about 1.12x darker than the stock picture at every facing; that is map `[Lighting]` (palette and cell brightness), not the VPL formula (tech debt in PROJECT_STATUS).
- **Names**: `mtnk` is the Apocalypse and `gtnk` the Grizzly.
- **Our implementation (30.1-0, 2026-12-21)**:
  - The shader evaluates the formula in view space: the mesh normal and
    the model +z go through `world_from_local`, then
    `direction_world_to_view`; L is the fixed view-space light. Rigid
    transforms cancel, so no facing mapping is needed, and it carries
    over when VXL moves under a `Camera2d`.
  - The section is computed per vertex (flat) and the fragment reads a
    32 x 256 lit palette per owner (`palette[vpl[s][c]]`, built on the
    CPU by `lit_palette_rgba`); colour 0 stays transparent.
  - Storage-buffer colours must be linear: a palette sent as sRGB bytes
    is encoded a second time and draws pale.
  - The mesh keeps the VXL axes (30.1-0b): stock `Prep_For_Object` only
    negates screen Y, so the old `LIMB_AXIS_SIGN` (1,-1,1) mirrored every
    model. The mirror also flipped the face winding, so back-face culling
    dropped the outward faces and the far walls drew from inside (too
    dark). Normals use the raw table; unit tests pin the stock side and
    the outward winding.
  - Smoke `AUTO_VXL_VPL` judges real pixels against the predicted
    colours.

## OpenRA (reference only)

- release-20200503 `RenderVoxels` builds `ModelRenderable(..., 0, ...)`:
  zOffset 0, no `ZOffset` field on `RenderVoxelsInfo`; offsets come later
  through `IRenderable.WithZOffset`. Sprite depth paths were not covered.

## Bevy 0.20 Facts (checked against local 0.20.1 source, 2026-12-21)

- Sprites are meshes now: `SpriteMeshPlugin` gives every `Sprite` a
  shared unit-quad `Mesh2d` and a `MeshMaterial2d<SpriteMeshMaterial>`
  (`bevy_sprite_render/src/sprite_mesh/mod.rs`). The old sprite pipeline
  only draws `Text2d`. Custom sprite shaders use
  `SpriteMaterial<M: MaterialExtension2d>`.
- `Sprite.alpha_mode` (`SpriteAlphaMode::Opaque` / `Mask(cutoff)` /
  `Blend`, default `Blend`) picks the phase: Opaque and Mask go to the
  binned `Opaque2d` / `AlphaMask2d` phases with depth write on
  (`Depth32Float`, `GreaterEqual`); `Blend` goes to the sorted
  `Transparent2d` (sort key = z + `depth_bias`), tested, not written.
- Sprite materials are cached per distinct `Sprite` value (image, atlas
  layout and index, colour, flips, size, rect, alpha mode, anchor), so
  each animation frame or tint is its own material asset. The material
  is bindless (`#[bindless]`, up to 2048 resources a slab on Linux), and
  the binned bin key uses the slab's bind group, so different sprite
  materials still batch when bindless is supported. Check at runtime
  that bindless is on (device features) before relying on it.
- Batching needs the same pipeline, draw function, bind group (material
  or bindless slab) and mesh. In sorted phases only neighbours after
  sorting merge, so interleaved materials split batches; binned phases
  batch by key in any order. This is why 1351 per-entity materials cost
  24% average / 59% max fps in 28c-2 (Bevy 0.15, no bindless).
- `MeshTag` (a u32 per instance) works for `Mesh2d` as well as `Mesh3d`
  in 0.20; a fragment shader may write `@builtin(frag_depth)`.
- Depth is still per camera: each `Camera2d` view gets its own
  `view_depth_texture`, cleared to 0.0 every view, and `Camera3d` keeps
  its own. 2D and 3D cameras never share occlusion; `Mesh2d` draws only
  in `Core2d`, `Mesh3d` only in `Core3d`. One depth model still needs
  one camera.
- Render passes are systems in the `Core2d` / `Core3d` schedules (0.19).
  Each pass ends its own command buffer, so every extra camera costs
  fixed passes (writeback, resolve, upscale): with seven cameras this
  cost 19% of the frame rate, worked around by `Msaa::Off` (tech debt
  "30.0 MSAA", PROJECT_STATUS). Fewer cameras is also a performance fix.
- `ClusterConfig::None` on a `Camera3d` crashes 0.20 (zero-width
  clustering dummy texture); turn GPU clustering off globally with
  `GlobalClusterSettings.gpu_clustering = None` if needed.
- `bevy_sprite3d` caches materials by (image, alpha mode, tint); it does
  not give a shared 2D/3D depth pass on its own.

## Recommended Design (inference)

1. One camera and one depth target for VXL, SHP and depth-tested VFX.
   With 0.20 the lighter choice is one `Camera2d`: SHP sprites stay
   sprites (`SpriteAlphaMode::Mask`), VXL meshes become `Mesh2d` with a
   custom `Material2d` that applies the 30-degree view in the vertex
   shader. The alternative, all sprites as `Mesh3d` quads in one
   `Camera3d`, brings the 3D machinery (GPU preprocessing, clustering)
   that costs fixed time on the Iris Xe; measure both before choosing.
2. SHP sprites as alpha-cutout quads: either 0.20 sprites with a
   `SpriteMaterial` extension, or one shared atlas material with
   `MeshTag` per instance; per-instance data carries the atlas UV rect,
   the Z seed (bottom screen row), zadjust, gradient id, palette / remap
   index.
3. Fragment depth from the stock formula: seed + zadjust, stepped by the
   gradient, or a sampled z-shape (`BUILDNGZ`) for buildings.
4. VXL meshes write the same sprite-style depth (their bottom row +
   `Get_Z_Adjust()` + `ZGRAD_90DEG`) instead of per-voxel mesh depth.
5. Opaque and cutout first (binned), then true translucent effects
   sorted, depth-tested without writing; lines and waves test per pixel.

Migration order: (a) single camera, cutout quads at constant depth per
sprite; (b) instance buffer and atlas; (c) gradients and z-shapes;
(d) VXL writing stock depth; (e) depth-tested effects; (f) remove the
old workarounds (28h-3 submerged tint, VFX-layer overlays) one smoke at
a time. The Shadow System and 30a instancing build on this.

## Spike 30.1-1: VXL in the Actor Camera (2026-12-22)

Throwaway code (not committed); it passed all four gate criteria.

- **Depth encoding, candidate (a)**: VXL parts become `Mesh2d` with a
  `Material2d` port of `VxlMaterial` on `ACTOR_LAYER`; transforms stay
  in the old VXL-camera world.
  - The vertex shader rotates the world position by the old VXL
    camera's view rotation (taken from the same `looking_at`): view xy
    is the 2D world xy, view z the depth toward the viewer.
  - 2D world z = `tag + k * view z`, then `view.clip_from_world`, so
    voxels land in the sprites' depth mapping.
  - `MeshTag` carries `z_from(anchor) - k * viewdepth(anchor)` as f32
    bits. The anchor is the `GpuVxlRoot` ancestor:
    `vxl_ground_wpos(translation, TerrainHeightOffset)` and level =
    offset * cos30 / 15.
  - `k = 0.001`: a tank spans about +-0.03 z (under half a pixel row);
    the 2D depth range is 2000 units (`default_2d` near -1000, far
    1000), so one `Depth32Float` step is about 1.2e-4 and a voxel still
    covers several steps. No z-fighting was seen.
  - Normals and the model +z go through the same view rotation before
    `stock_section`; the lighting is unchanged (open-ground tanks were
    pixel-identical with the spike on and off).
  - The `Mesh2d` pipeline has `cull_mode: None`; the material sets
    `Face::Back` (the voxel faces are wound CCW outward).
  - Opaque voxels use `AlphaMode2d::Mask(0.01)` (binned, depth write).
- **Results**:
  - Map buildings, trees and rocks hide a tank behind them, and a tank
    in front hides an infantry sprite behind it.
  - Bindless sprite materials are on with Mesa on the Iris Xe.
  - AUTO_PATROL fps, interleaved: cum_avg 49.6 / 49.1 (HEAD) against
    53.2 / 53.7 (spike); part of the gain is the dropped camera, and the
    scene has few voxels.
- **Known limits**:
  - Terrain stays on its own camera, so a cliff face does not hide a
    unit behind it. Stock TMP tiles carry per-pixel Z data; this is
    30.1-3.
  - Every sprite has one flat z (its bottom row), so a tree one row in
    front hides a whole tank; stock gradients and z-shapes are 30.1-5.
  - A building's shadow sprite sits at the building's z and darkens a
    tank behind it; shadows belong on `GroundDecal`.
  - Structures built in play use z 900 (`spawn_tuner_building_at_world`)
    and would hide every voxel.
- **Scope decision (user, 2026-12-22)**: 30.1-2 moves the cameras only
  (encoding (a), coordinates unchanged); unifying the coordinate path
  (`pixel_to_vxl_3d`, `wpos_to_vxl_3d`, about 200 sites) is a separate
  later step.

## 30.1-2: VXL in the Actor Camera, Landed (2026-12-23)

Encoding (a) from the spike, in `voxels::depth_tag` and
`assets/shaders/vxl_material.wesl`; cameras 7 to 6.

- Anchors: a `GpuVxlRoot` ground unit uses its row on `ZLayer::Actor`;
  a building VXL turret uses its building's row on `ActorOverlay`
  (over its own building); a `Fly` root, `AirborneVxl` (bombs, debris)
  or `LiveProjectile` adds `AIR_BAND` (400) above every ground row.
  Stock blits aircraft (`SHAPE_NORMAL`, clone_ra2 aircraft.cpp:558)
  and VXL bullets (`SHAPE_ALPHA`, bullet.cpp:896) without reading Z,
  after the ground layer.
- Built structures sort at their footprint row (`z_from`), no longer at
  z 900.
- Voxels carry `NoFrustumCulling`: the 3D-world `Aabb` is wrong for the
  2D frustum. Compute a 2D `Aabb` when the coordinate path is unified.
- Smoke `AUTO_VXL_OCCLUSION`: a tank behind the cottage at (96,5) is
  hidden (71% of its pixels change) and a GI one row in front draws
  over a hull; HEAD before it fails both checks.
- fps (AUTO_PATROL, interleaved): cum_avg 50.7 / 50.3 to 53.5 / 54.0,
  max 94.5 / 89.3 to 132.5 / 115.7.
- Still open: SHP shadows at the object's z darken voxels behind
  (move them to `GroundDecal`); cliffs do not hide voxels (terrain,
  30.1-3); one flat z per sprite (30.1-5).

## 30.1-3: Terrain and Sprites in the Stock Z Buffer (2026-12-24)

- Terrain is in the primary camera now (cameras 5 to 4). Tiles are
  `Mesh2d` + `TerrainDepthMaterial` (`render::terrain_depth`). The RGBA
  alpha holds a depth code, `29 - zbyte + 129`, clamped to 1..254. 0
  means transparent and 255 means no Z (drawn at the far plane). The
  shader writes `world.z + (code - 129) / 15`. The tile z is
  `stock_z::tile_entity_z`. A TMP opaque Z byte is at most 150 on both
  maps, and 205 marks transparent pixels.
- Every actor-layer `Sprite` gets `SpriteMaterial<StockZSprite>` and a
  `MeshTag` (`render::sprite_stock_z`). The tag packs:
  - bits 0-1: the gradient (1 GROUND, 2 90DEG);
  - bits 2-13: `zd + 2048`;
  - bits 14-21: the image's transparent bottom rows (SHP frames are
    full-canvas images).

  The fragment shader writes the stock tie row:
  - GROUND: `r = row - 1 - zd`;
  - 90DEG: `r = ceil3(yb - zd) + floor((yb - row) / 3) - 1`.

  Then z = `(r - 0.5 + 31) / 15 - 0.005`, where `row = -world y`.
  Sprites stay in `Transparent2d`: they read depth but do not write it.
- zd per kind, before the lift (from the decomps):

  | Kind | zd |
  |---|---|
  | infantry | -12 |
  | tree | -12 |
  | shadow | -4 (GROUND) |
  | ore, bridge | -2 (GROUND) |
  | smudge | -1 (GROUND) |
  | bib | -3 (GROUND) |
  | other | -2 (90DEG) |

  The lift comes from the sprite itself, its body (shadow, anim layer,
  door), or its cell's ground.
- The 90DEG formula matches stock only when the scroll is a multiple
  of 3: stock rounds `scroll - yb + zd`.
- Trap (fixed): code that told VXL parts from sprites by `Without<MeshTag>`
  broke once sprites carry a `MeshTag`. Building turrets lost their
  body and drew at depth 0, hidden by the terrain. Filter by
  `With<Sprite>` or by the VXL material instead.
- Still open:
  - Voxels keep the old anchor depth (`z_from` scale), which does not
    match the stock scale. Stock blits a voxel with `Get_Z_Adjust()`
    and the 90DEG gradient from the image's bottom row (techno.cpp:7508
    / 7590). That is linear in the row, so the vertex shader only needs
    `z = C + v.y / 45`, with `C = (ceil3(yb - zd) + yb / 3 + 29.5) / 15 - 0.005`.
    A building turret's zd is `TurretAnimZAdjust` minus the lift
    (building.cpp:1264; CAOUTP -140).
  - No `BUILDNGZ` z-shape writes yet.
  - `RadGlow` and the sonic pass are not on the shared depth yet.
- Smoke: `AUTO_CLIFF_OCCLUSION`. FAIL 2/3 on the terrain camera, PASS
  3/3 on 30.1-3.

## Open Questions

- `ZGradients[]` values (step numerator / denominator, line increment)
  are data in `gamemd`, not in the decomp; read them from the binary.
- `BUILDNGZ` z-shape layout and how frame offsets place it.
- Cost of writing `frag_depth` (lost early-Z) on Intel Iris Xe at real
  sprite counts versus a constant depth per sprite.
- Phase 30.0 (Bevy 0.20) is done; the facts above are from 0.20.1.
  Bindless sprite materials are on with Mesa on the Iris Xe (spike
  30.1-1). Open: how a per-frame material per animated sprite costs at
  real sprite counts versus one atlas material with `MeshTag`.
- Whether a shader can read the main depth buffer without a copy (a
  claim that a copy is always required was refuted).

## Anti-Patterns

- A material, texture or bind group per entity (breaks batching).
- Per-feature alpha / timing tricks to fake occlusion (28h-3 tint): fix
  them through the shared depth model instead.
- Treating `VoxelDrawZBuffer` / `UseBuffer` as the scene depth buffer.

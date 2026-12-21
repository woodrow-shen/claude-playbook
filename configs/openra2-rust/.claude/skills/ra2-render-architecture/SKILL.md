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

## Open Questions

- `ZGradients[]` values (step numerator / denominator, line increment)
  are data in `gamemd`, not in the decomp; read them from the binary.
- `BUILDNGZ` z-shape layout and how frame offsets place it.
- Cost of writing `frag_depth` (lost early-Z) on Intel Iris Xe at real
  sprite counts versus a constant depth per sprite.
- Phase 30.0 (Bevy 0.20) is done; the facts above are from 0.20.1. Open:
  whether bindless sprite materials are on with Mesa on the Iris Xe, and
  how a per-frame material per animated sprite costs at real sprite
  counts versus one atlas material with `MeshTag`.
- Whether a shader can read the main depth buffer without a copy (a
  claim that a copy is always required was refuted).

## Anti-Patterns

- A material, texture or bind group per entity (breaks batching).
- Per-feature alpha / timing tricks to fake occlusion (28h-3 tint): fix
  them through the shared depth model instead.
- Treating `VoxelDrawZBuffer` / `UseBuffer` as the scene depth buffer.

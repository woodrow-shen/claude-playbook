---
name: bevy-upgrade
description: Bevy 0.15 to 0.20 upgrade assessment (Phase 30.0) — decision, breaking changes per version, local impact counts, step-by-step procedure, open questions
---

# Bevy Upgrade 0.15 to 0.20

Assessment behind ROADMAP "Phase 30.0: Bevy Upgrade 0.15 to 0.20".
Source: a 2026-12-01 deep-research run (20 sources, 22 of 25 claims
confirmed by 3-vote verification), mostly the official bevy.org release
notes and migration guides, with local counts from this codebase. Read
this before touching the Bevy version, writing a custom render pass, or
starting Render Architecture v2 (Phase 30.1, skill
`ra2-render-architecture`).

## Decision

- Upgrade to the newest release, 0.20 (released 2026-10-08); 0.19 at
  minimum. Do not stop at 0.16.
- Timing: Phase 30.0, after all of Phase 29 and before Render v2 (30.1)
  and 30a GPU instancing.
- Why: 0.19 removes the `RenderGraph` API and the `ViewNode` trait; render
  passes become systems. Any custom pass written on 0.15 to 0.18 (Render
  v2's instanced sprite pipeline, the laser, combat light, sonic
  distortion and voxel passes) would be rewritten twice.
- Why not 0.16 alone: its GPU-driven rendering (multi-draw indirect, GPU
  culling, bindless) covers the standard 3D mesh pipeline only, not
  sprites, 2D or custom WGSL materials (those opt in with `#[bindless]`).
  The only published benchmark is a mobile RTX 4090 (Caldera scene,
  33.55 ms to 10.16 ms); there are no Intel iGPU numbers.

## Breaking Changes per Version

From the official migration guides (bevy.org/learn/migration-guides/).

- 0.15 to 0.16:
  - `Query::single` / `single_mut` return `Result`; `get_single`
    deprecated (removed in 0.17 per verifier notes).
  - `EventWriter::send`, `send_batch`, `send_default` renamed `write`,
    `write_batch`, `write_default` (old names deprecated); `EventReader`
    unchanged; `Event` no longer requires `Component`.
  - wgpu 24; Bevy no longer enables wgpu runtime shader checks by default.
  - New: `MeshTag` (a u32 per instance, read in WGSL with
    `mesh_functions::get_tag(instance_index)`), bindless materials,
    GPU-driven rendering for standard 3D meshes (on by default on Linux
    and Windows Vulkan).
- 0.16 to 0.17:
  - Buffered events become messages: `EventReader`, `EventWriter`,
    `Events<E>` become `MessageReader`, `MessageWriter`, `Messages<M>`;
    `Message` replaces `Event` for buffered types; `Event` now means
    observer-triggered only; `send_event` becomes `write_message`.
  - `bevy_render` split: cameras to `bevy_camera`, meshes to `bevy_mesh`,
    shaders to `bevy_shader`, `Material2d` / `MeshMaterial2d` /
    `AlphaMode2d` to `bevy_sprite_render`, post-process to
    `bevy_post_process` / `bevy_anti_alias`.
  - `RenderGraphApp` renamed `RenderGraphExt`; many render resources set
    up in `RenderStartup` instead of `Plugin::finish`; material bind
    group `@group(2)` becomes `@group(#{MATERIAL_BIND_GROUP})`.
  - 2D and 3D materials are still separate types.
- 0.17 to 0.18:
  - `RenderPipelineDescriptor` / `ComputePipelineDescriptor` hold a
    `BindGroupLayoutDescriptor` (created on first use and cached, fetched
    with `pipeline_cache.get_bind_group_layout`) instead of a prebuilt
    `BindGroupLayout`.
- 0.18 to 0.19:
  - `RenderGraph` removed; `ViewNode` replaced by an ordinary system with
    a `ViewQuery` parameter and `RenderContext` as a system parameter,
    run in the `Core2d` / `Core3d` schedules. Coarse order with
    `Core3dSystems` sets (`Prepass`, `MainPass`, `EarlyPostProcess`,
    `PostProcess`); fine order with `.before()` / `.after()` on pass
    functions such as `main_opaque_pass_3d`.
- 0.19 to 0.20:
  - The sprite render backend is replaced by one that reuses the 3D
    infrastructure (PR #25432); custom sprite shaders through
    `MaterialExtension2d`, `SpriteMaterial`, `SpriteMaterialPlugin`
    (PR #25415). The release notes do not say whether sprites share the
    3D depth buffer. The 0.19 to 0.20 migration guide was not analysed.

## Local Impact

Counts from `src/` on 2026-12-01 (re-count before starting):

- `get_single` / `get_single_mut`: 65; `.single()` / `.single_mut()`: 25.
- `EventReader` / `EventWriter` types: 239; writer `.send(` calls: about
  84; `derive(Event)`: 24; `add_event`: 74; `send_event`: 16.
- Custom render code (render graph, pipelines, render app):
  `src/combat/beam.rs`, `src/render/combat_light_pass.rs`,
  `src/render/sonic_distortion.rs`, `src/voxels/bevy_vxl_material.rs`,
  `src/voxels/gpu_renderer.rs`.
- Direct wgpu use: `src/voxels/gpu_renderer.rs` (Cargo `wgpu = "23"`).
- WGSL shaders in `assets/shaders/`.
- The local `CLAUDE.md` says "Bevy 0.15 pinned version"; the user edits
  it when the upgrade lands (it is not in git).

## Upgrade Procedure

1. One-day spike on 0.16 on a branch: count compile errors and
   deprecations to calibrate the estimate.
2. Step one minor version at a time: 0.16, 0.17, 0.18, 0.19, 0.20.
   Clear each version's deprecation warnings before the next removes
   them (the project rule is a warning-free `cargo clippy`).
3. No feature work in the upgrade branch.
4. At every step: `cargo clippy`, `cargo test`, the full `/run-all-auto`
   matrix, and an fps benchmark on the Intel Iris Xe target (compare
   with the 0.15 baseline; watch GPU-driven rendering and bindless).
5. Port the custom passes at 0.19 to schedule systems.
6. After 0.20, re-check the Bevy facts in `ra2-render-architecture` and
   design Render v2 on the new API: shared-material `Mesh3d` quads with
   `MeshTag` (sprites and voxels in one depth buffer) or the 0.20
   `SpriteMaterial`, chosen by a measured depth test.

## 0.16 Results (2026-12-20)

Measured on branch `feat/30.0-bevy-0.16` (`src/` about 173k lines).

- Spike: 176 compile errors (161 in the lib), 377 deprecation
  warnings. About one working day to compile, clear the deprecations
  and pass the tests; the AUTO matrix found two runtime regressions.
- Root causes of the compile errors, largest first:
  - `OrthographicProjection` is no longer a component; 2D cameras
    carry `Projection`. About 60 errors cascade from it. We read and
    write the zoom through `render::camera::ortho_scale` /
    `set_ortho_scale`.
  - `Commands::get_entity` returns `Result` (43 sites):
    `Some(..)` becomes `Ok(..)`, `is_some` becomes `is_ok`.
  - `Children::iter` yields `Entity`, not `&Entity`; `Parent` is
    `ChildOf` with `.parent()`.
  - `Query::single` / `single_mut` return `Result` (camera systems use
    `let Ok(..) else { return }`; tests `.unwrap()`).
  - Smaller ones: `bevy::utils::HashMap` moved to
    `bevy::platform::collections`; `GizmoConfig.line_width` became
    `line: GizmoLineConfig { width }`; `SystemConfigs` became
    `ScheduleConfigs<ScheduleSystem>`; `Image::data` is
    `Option<Vec<u8>>`; `wgpu::Instance::new` takes a reference.
  - `EntityCommands::despawn` takes `&mut self` and is recursive, so
    the bindings need `mut`.
- Deprecations: renamed mechanically from the compiler's spans (JSON
  message format), so a non-Bevy `.send(` is never touched. The
  renames were `EventWriter::send` to `write` (262),
  `get_single(_mut)` to `single(_mut)` (97), `despawn_recursive` to
  `despawn` (42), `set_parent(x)` to `insert(ChildOf(x))`, and the
  wgpu `ImageCopy*` aliases. `Handle::weak_from_u128(n)` (tests, runtime
  n) became `Handle::Weak(AssetId::Uuid { uuid: Uuid::from_u128(n) })`,
  because `weak_handle!` takes only a literal.
- wgpu: Bevy 0.16 uses wgpu 24.0.5; `wgpu = "24"` shares that one copy
  (check with `cargo tree -d`), so the direct dependency stays.
- Clippy: lib warnings stayed at the 229 baseline; there are no new
  lints.
- Runtime regression 1: no VXL mesh was drawn, and the log was silent.
  0.16 culls 3D meshes on the GPU by `Aabb`. Our VXL meshes use
  `RenderAssetUsages::RENDER_WORLD`, so they have no main-world `Aabb`
  and get an infinite box (`MeshCullingData::new`). On Iris Xe that
  box is culled. Fix: `NoIndirectDrawing` on the VXL `Camera3d`.
  Drawing stays on the GPU; only culling moves back to the CPU frustum
  cull with direct draws, as on 0.15 (there GPU culling was opt-in with
  the `GpuCulling` component, which we never added). Only the VXL camera
  is affected; 2D never used the GPU-driven path. Render v2 TODO
  (decided 2026-12-20): compute a real `Aabb` from the voxel bounds at
  mesh creation and drop `NoIndirectDrawing` to get GPU culling back.
- Runtime regression 2: 0.16 reorders unconstrained `Update` systems.
  `game_tick_system` stopped running first, and systems read the
  previous frame's `GameTick::advanced`; AUTO_CHRONO's lock was off by
  up to 5 frames. Fix: the tick runs in `PreUpdate`. Any system that
  silently relied on the 0.15 order is a suspect when a timing smoke
  drifts.
- fps (AUTO_PATROL, 2 runs each): cum_avg 52.55 on 0.15 and 51.4 on
  0.16 (-2.2 %); max 98.0 and 96.5.

## 0.17 Results (2026-12-20)

- Versions: bevy 0.17.3 uses wgpu 26 (not 25 as the migration guide
  says); the direct dependency is `wgpu = "26"`.
- Spike: 747 compile errors. About 600 were "`X` is not a `Message`":
  every buffered event type changes `#[derive(Event)]` to
  `#[derive(Message)]` (no custom observers here, so no type needs
  both). Then about 140 crate moves: `RenderLayers` and
  `NoFrustumCulling` to `bevy::camera::visibility`, `ScalingMode` /
  `ClearColorConfig` / `Viewport` to `bevy::camera`, `Indices` /
  `PrimitiveTopology` / `MeshVertexBufferLayoutRef` to `bevy::mesh`,
  `RenderAssetUsages` to `bevy::asset`, `ShaderRef` to `bevy::shader`,
  `Material2d` / `AlphaMode2d` / `Material2dPlugin` to
  `bevy::sprite_render`; `Entity::from_raw(n)` to
  `Entity::from_raw_u32(n).unwrap()` (78 test sites).
- Smaller breaks: `Handle::Weak` to `Handle::Uuid(uuid, PhantomData)`;
  `QueryItem<'w, 's, D>`; `Material::specialize` takes a plain
  `&MaterialPipeline`; `Messages::iter_current_update_messages`;
  `Sprite.anchor` is now the required `Anchor(Vec2)` component;
  `Window.cursor_options` is the `CursorOptions` component;
  `BorderColor::all(c)`; `Transform::to_matrix`; window `resolution`
  takes integers; `JustifyText` to `Justify`; post passes take the
  vertex state from the render-world `FullscreenShader` resource
  (present in `Plugin::finish`), `RenderGraphApp` is `RenderGraphExt`,
  `FragmentState::entry_point` is an `Option`, color attachments need
  `depth_slice: None`; wgpu 26 `request_device(&desc)` and
  `device.poll(PollType::Wait)` returns a `Result`.
- Deprecations: 647 renames applied at the compiler's spans
  (`EventReader` / `EventWriter` / `Events` / `EventCursor` to
  `Message*`, `add_event` to `add_message`, `World::send_event` to
  `write_message`). Bevy's `AsBindGroup` and `GizmoConfigGroup`
  derives expand `feature = "webgpu"` and `target_os = "qnx"` cfgs into
  this crate: declared in `[lints.rust] unexpected_cfgs` check-cfg.
- Runtime break 1 (tests caught it): `Entity`'s `Ord` no longer follows
  spawn order. `EntityRow` wraps a `NonMaxU32` (stored as
  `index ^ u32::MAX`) and `Ord` compares `to_bits()`, so a higher index
  sorts lower. Anything that used entity order as creation order
  (stock object-array order: rally "newest factory", team select,
  type select) now sorts by `Entity::index()`.
- Runtime break 2 (wgpu validation panic on the first VXL draw): 3D
  materials bind at group 3 (`MATERIAL_BIND_GROUP_INDEX`), the mesh at
  group 2. Material WGSL must use `@group(#{MATERIAL_BIND_GROUP})`
  (also for `Material2d`); a unit test guards the three material
  shaders.
- Clippy lib 229 (baseline), lib tests 2294 + integration 32 pass.
- fps (AUTO_PATROL, 4 runs): cum_avg 46.9 vs 51.2 on 0.16 (-8.3 %,
  over the -5 % gate); max about 81-88 vs 90-99. Not yet diagnosed;
  suspect: 0.17 no longer runs systems in parallel whose signatures
  could conflict, even with no matching entities.

## 0.18 Results (2026-12-20)

- Versions: bevy 0.18.1 uses wgpu 27; the direct dependency is
  `wgpu = "27"`.
- Spike: 12 compile errors, 0 deprecations. Far smaller than 0.16
  (176) and 0.17 (747).
- `Entity::index()` returns `EntityIndex` (a `NonMaxU32` newtype)
  instead of `u32`: use `Entity::index_u32()` for seeds, hashes, map
  keys and creation-order sorts. `EntityIndex` is `Ord`, so the 0.17
  `sort_by_key(|e| e.index())` sites still compile: change them to
  `index_u32()` by hand; the compiler will not point at them.
- `RenderPipelineDescriptor::layout` takes `BindGroupLayoutDescriptor`
  (`BindGroupLayoutDescriptor::new(label, &entries)`); the pass node
  gets the cached layout with
  `pipeline_cache.get_bind_group_layout(&descriptor)` when it builds
  the bind group. `RenderDevice` is no longer needed in `FromWorld`.
- wgpu 27: `PollType::Wait` is a struct variant; use
  `PollType::wait_indefinitely()`.
- No runtime regression in tests (lib 2294, integration 32), clippy
  229, 8-row spot check PASS, screenshots within 0.6% of 0.15.
- fps (AUTO_PATROL, 4 runs): cum_avg 48.6, max 97.1 (0.17: 46.9 /
  85.8; 0.16: 51.2 / 94.9). Most of the 0.17 drop is gone.
- Matrix: four rows failed, none a game regression. The game's first
  second holds a frame over 0.25 s on both 0.17 and 0.18 (clamped by
  `Time<Virtual>` to 7 game frames); a version bump moves the first
  shot by a frame relative to it. Unordered smoke systems that stamp
  `GameTick` when they read an event, or sample a turret between aim
  and turn, then measure 7 frames off. Fix: order the smoke `.after()`
  the system it samples (CRITTER_BITE, TESLA_BOLT, AA_TRACKING).
  GC_PLANT is real frame-rate sensitivity (ballistic collision steps
  per render frame): tech debt, not an upgrade bug.
- Check a new FAIL by logging frames over 50 ms in
  `game_tick_system` on both versions before blaming the upgrade.

## 0.19 and 0.20 Results (2026-12-21)

Details of the code changes are in PROJECT_STATUS rows 30.0d / 30.0e.

- 0.19: 10 compile errors (imports only); `ShaderStorageBuffer` became
  `ShaderBuffer`; `RenderGraph` / `ViewNode` removed, so the combat
  light and sonic distortion passes became systems in the `Core2d`
  schedule. Toolchain moved from Rust 1.94 to 1.100.1 (MSRV).
- 0.20: 26 compile errors; shaders moved to WESL (integer varyings need
  `@interpolate(flat)`); `ExtractComponent` needs
  `#[extract_app(RenderApp)]`; `Material2d::specialize` takes
  `&Material2dPipeline`. Camera2d tonemapping defaults to `Linear`,
  `TextFont` to 1 rem.

## FPS Across Versions (interleaved, 2026-12-21)

The per-version fps figures above were measured hours apart and do not
reproduce (the 0.17 "-8 %" and a 0.20 run at 55 fps). Measure versions
in one session, interleaved: build each version into its own worktree
and target dir, then run rounds of 0.15, 0.16, ... 0.20 so machine
drift spreads over every version. AUTO_PATROL, 4 rounds, steady-state
`window_avg` of frames 900-1800:

- 0.15 55.2, 0.16 53.9, 0.17 53.6, 0.18 53.8, 0.19 48.6, 0.20 44.6.
- 0.16 to 0.18 are within 2-3 % (noise). 0.19 is the first real drop
  (-12 %, max -22 %), 0.20 adds -8 %.
- `bevy/trace_chrome` (build with `--features bevy/trace_chrome`, a
  1800-frame trace is about 3 GB, so stream it line by line) on 0.18
  vs 0.19: the main schedule is unchanged (14.3 vs 14.7 ms), the render
  thread grows from 20.8 to 26.3 ms. From 0.19 every pass ends its own
  command buffer (24 a frame), and each of our seven cameras pays an
  MSAA writeback, resolve and upscale pass.
- Workaround: `Msaa::Off` on every camera brings 0.20 to 55.4 (the 0.15
  level). Turning GPU clustering off adds about 1 fps;
  `ClusterConfig::None` on the `Camera3d` crashes 0.20. The real fix is
  fewer cameras (Render v2).

## Open Questions

- GPU-driven rendering and bindless performance on Intel Iris Xe with
  Mesa Vulkan, and any denylisted Intel drivers (0.16: VXL opted out,
  see above).
- Answered 2026-12-21 (see `ra2-render-architecture`): the 0.20 sprite
  backend draws `Mesh2d` in `Core2d` with its own per-camera depth; it
  does not share depth with `Camera3d` meshes.

## Refuted Claims (do not rely on them)

- 0.16 forces custom phase items to fill the new indirect-draw buffers.
- `Mesh2d` depth makes `Transform` z control occlusion (test it before
  relying on `Mesh2d` depth; the render skill's cutout-phase finding is
  narrower).
- 0.18 removes `dummy_white_gpu_image` and adds `Aabb` automatically,
  affecting custom sprite pipelines.

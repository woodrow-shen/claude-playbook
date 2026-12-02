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

## Open Questions

- GPU-driven rendering and bindless performance on Intel Iris Xe with
  Mesa Vulkan, and any denylisted Intel drivers.
- Whether the 0.20 sprite backend writes and tests the same depth as
  `Camera3d` meshes.
- What else breaks in 0.19 to 0.20; whether deprecated aliases for
  `EventReader` / `EventWriter` remain in 0.17.
- Real effort in engineer-days for about 125k lines (the spike answers
  this).

## Refuted Claims (do not rely on them)

- 0.16 forces custom phase items to fill the new indirect-draw buffers.
- `Mesh2d` depth makes `Transform` z control occlusion (test it before
  relying on `Mesh2d` depth; the render skill's cutout-phase finding is
  narrower).
- 0.18 removes `dummy_white_gpu_image` and adds `Aabb` automatically,
  affecting custom sprite pipelines.

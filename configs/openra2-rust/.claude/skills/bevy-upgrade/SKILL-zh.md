---
name: bevy-upgrade
description: Bevy 0.15 → 0.20 升級評估（Phase 30.0）— 決定、各版本破壞性變更、本機影響數量、逐步流程、待解問題
---

# Bevy 升級 0.15 → 0.20

ROADMAP「Phase 30.0: Bevy Upgrade 0.15 to 0.20」背後的評估。
來源：2026-12-01 deep-research（20 個來源，25 個論點中 22 個通過 3 票驗證），
主要是 bevy.org 官方發布說明與遷移指南，加上本機程式碼的數量統計。
改 Bevy 版本、寫自訂 render pass，或開始 Render Architecture v2
（Phase 30.1，skill `ra2-render-architecture`）之前先讀這份。

## 決定

- 升到最新版 0.20（2026-10-08 發布），最低 0.19。不要只升到 0.16。
- 時機：Phase 30.0，Phase 29 全部完成之後、Render v2（30.1）與 30a GPU instancing 之前。
- 理由：0.19 移除 `RenderGraph` API 與 `ViewNode` trait，render pass 改成 system。
  在 0.15～0.18 寫的自訂 pass（Render v2 的 instanced sprite pipeline、雷射、命中閃光、
  聲波扭曲、voxel pass）都會被重寫兩次。
- 為什麼不只升 0.16：它的 GPU-driven 渲染（multi-draw indirect、GPU culling、bindless）
  只涵蓋標準 3D mesh，不含 sprite、2D 與自訂 WGSL material（後者要用 `#[bindless]` 自行開啟）。
  唯一公開的數據是行動版 RTX 4090（Caldera 場景，33.55 ms → 10.16 ms），沒有 Intel 內顯數據。

## 各版本破壞性變更

出自官方遷移指南（bevy.org/learn/migration-guides/）。

- 0.15 → 0.16：
  - `Query::single` / `single_mut` 回傳 `Result`；`get_single` 棄用（驗證者註記 0.17 移除）。
  - `EventWriter::send`、`send_batch`、`send_default` 改名 `write`、`write_batch`、
    `write_default`（舊名棄用）；`EventReader` 不變；`Event` 不再需要 `Component`。
  - wgpu 24；Bevy 預設不再開 wgpu 的 runtime shader 檢查。
  - 新增：`MeshTag`（每個 instance 一個 u32，WGSL 用 `mesh_functions::get_tag(instance_index)` 讀）、
    bindless material、標準 3D mesh 的 GPU-driven 渲染（Linux 與 Windows Vulkan 預設開啟）。
- 0.16 → 0.17：
  - 緩衝事件改名 message：`EventReader`、`EventWriter`、`Events<E>` 改成 `MessageReader`、
    `MessageWriter`、`Messages<M>`；緩衝型別用 `Message` 取代 `Event`；`Event` 只指 observer
    觸發的事件；`send_event` 改成 `write_message`。
  - `bevy_render` 拆分：camera 到 `bevy_camera`、mesh 到 `bevy_mesh`、shader 到 `bevy_shader`、
    `Material2d` / `MeshMaterial2d` / `AlphaMode2d` 到 `bevy_sprite_render`、後製到
    `bevy_post_process` / `bevy_anti_alias`。
  - `RenderGraphApp` 改名 `RenderGraphExt`；很多 render 資源改在 `RenderStartup` 初始化，
    不再是 `Plugin::finish`；material bind group `@group(2)` 改成 `@group(#{MATERIAL_BIND_GROUP})`。
  - 2D 與 3D material 仍是不同型別。
- 0.17 → 0.18：
  - `RenderPipelineDescriptor` / `ComputePipelineDescriptor` 改持有 `BindGroupLayoutDescriptor`
    （第一次用時建立並快取，用 `pipeline_cache.get_bind_group_layout` 取得），不再是預先建好的
    `BindGroupLayout`。
- 0.18 → 0.19：
  - 移除 `RenderGraph`；`ViewNode` 改成一般 system，帶 `ViewQuery` 參數、`RenderContext` 為
    system 參數，在 `Core2d` / `Core3d` 排程中執行。粗略順序用 `Core3dSystems` set
    （`Prepass`、`MainPass`、`EarlyPostProcess`、`PostProcess`），細部用 `.before()` / `.after()`
    指向 `main_opaque_pass_3d` 等 pass 函式。
- 0.19 → 0.20：
  - sprite 渲染後端換成重用 3D 基礎設施的新版（PR #25432）；以 `MaterialExtension2d`、
    `SpriteMaterial`、`SpriteMaterialPlugin` 支援自訂 sprite shader（PR #25415）。發布說明沒說
    sprite 是否與 3D 共用深度。0.19 → 0.20 的遷移指南沒有分析。

## 本機影響

2026-12-01 `src/` 的數量（開始前重新統計）：

- `get_single` / `get_single_mut`：65；`.single()` / `.single_mut()`：25。
- `EventReader` / `EventWriter` 型別：239；writer `.send(` 呼叫約 84；`derive(Event)`：24；
  `add_event`：74；`send_event`：16。
- 自訂渲染程式（render graph、pipeline、render app）：`src/combat/beam.rs`、
  `src/render/combat_light_pass.rs`、`src/render/sonic_distortion.rs`、
  `src/voxels/bevy_vxl_material.rs`、`src/voxels/gpu_renderer.rs`。
- 直接使用 wgpu：`src/voxels/gpu_renderer.rs`（Cargo `wgpu = "23"`）。
- `assets/shaders/` 裡的 WGSL shader。
- 本機 `CLAUDE.md` 寫「Bevy 0.15 pinned version」；升級完成時由使用者修改（不進 git）。

## 升級流程

1. 開分支在 0.16 上做一天試編譯：數編譯錯誤與棄用警告，校準工時估計。
2. 一次升一版：0.16、0.17、0.18、0.19、0.20。下一版移除舊 API 之前，先清掉這一版的
   棄用警告（專案規則是 `cargo clippy` 零警告）。
3. 升級分支不混進功能開發。
4. 每一步都跑 `cargo clippy`、`cargo test`、全套 `/run-all-auto`，並在 Intel Iris Xe 上量 FPS
   （與 0.15 基準比較；注意 GPU-driven 渲染與 bindless）。
5. 在 0.19 把自訂 pass 改寫成排程 system。
6. 升到 0.20 後，重新確認 `ra2-render-architecture` 裡的 Bevy 事實，再以新 API 設計 Render v2：
   共用 material、帶 `MeshTag` 的 `Mesh3d` 四邊形（sprite 與 voxel 同一個深度緩衝），
   或 0.20 的 `SpriteMaterial`，以實測的深度測試決定。

## 待解問題

- GPU-driven 渲染與 bindless 在 Intel Iris Xe + Mesa Vulkan 上的效能，以及有沒有被列入黑名單的 Intel 驅動。
- 0.20 的 sprite 後端是否與 `Camera3d` mesh 寫入、測試同一份深度。
- 0.19 → 0.20 還有什麼破壞性變更；0.17 是否保留 `EventReader` / `EventWriter` 的棄用別名。
- 約 12.5 萬行程式的實際工時（試編譯可以回答）。

## 已駁回的論點（不要依賴）

- 0.16 強制自訂 phase item 填寫新的 indirect-draw 緩衝。
- `Mesh2d` 深度讓 `Transform` z 決定遮擋（依賴 `Mesh2d` 深度前先實測；render skill 的
  cutout 階段結論範圍較窄）。
- 0.18 移除 `dummy_white_gpu_image` 並自動加 `Aabb`，影響自訂 sprite pipeline。

---
name: ra2-render-architecture
description: Render Architecture v2（Phase 30.1）研究 — 原版 RA2 單一 Z 緩衝（voxel 跟 SHP 一樣貼圖）、Bevy 0.20 深度與批次事實、建議的單一深度設計與遷移順序
---

# RA2 Render Architecture v2

Phase 30.1（ROADMAP「Phase 30.1: Render Architecture v2」）的研究，排在 Bevy 0.15 → 0.20 升級（Phase 30.0）之後。
來源：2026-12-01 deep-research（21 個來源，25 個論點中 23 個通過 3 票驗證），
再對照本機 gibbo101/ra2-decomp。修改 VXL、SHP、VFX 圖層的前後順序之前先讀這份。

## 本專案的問題

- VXL 單位經 `Camera3d` 加深度緩衝繪製（`VXL_LAYER`）。
- SHP sprite（步兵、建築、動物、VFX、覆蓋物）經 `Camera2d`，依畫家演算法排序
  （`z_from`：螢幕 Y 加高度）。
- 兩者不共用深度，只靠 `Camera.order` 疊合：sprite 擋不住 voxel、水下船身畫在海面上、
  有深度判定的效果（聲波、雷射、電弧）一律畫在最上面。

## 原版 RA2 / YR 深度模型（已查證）

所有繪製共用一個 Z 緩衝。本機 decomp 查證：

- `ZBuffer` 類別（`include/zbuffer.h`、`src/zbuffer.cpp`）：16 位元值，`ZBUFFER_MAX 0x8000`，
  隨畫面捲動（`Set_Scroll`、`Get_Scroll_Delta`、`Pan`）。
- 每次貼圖算 Z 的方式相同（`src/blowfish.cpp` 的 `RLE_Blit` / `Bit_Blit`）：以圖形底邊那一列
  相對 Z 緩衝捲動位置的螢幕列（`Get_Scroll_Delta`）為起點，加上 `zdepth`（呼叫端的 zadjust），
  再依 `ZGradientType`（`ZGRAD_GROUND`、`ZGRAD_90DEG`、`ZGRAD_135DEG`；`ZGradients[]` 表是資料、
  未反編譯）逐列遞減；有 z-shape 時改讀逐像素值。Z 的單位是螢幕像素。
- 共同入口是 `Draw_Shape(..., height_offset, zgrad, ..., z_shapefile, z_shapenum, z_off)`
  （`include/draw.h`）。建築傳 z-shape（`BUILDNGZ`），大多數物件用漸層。
- 高度換 Z：`Tactical::Z_Lepton_To_Pixel(lepton) = lepton * ZPixelsPerLepton + fudge + 0.5`，
  `ZPixelsPerLepton = sin(60°) * 60 / CELL_LEPTON_DIAG`（`src/tactical.cpp`）。地形物件用
  `zadjust = -Z_Lepton_To_Pixel(Height)` 加小常數（`src/terrain.cpp:256`）。
- voxel 不是逐 voxel 跟場景比深度。voxel 先算繪到離屏 voxel 點陣圖（`VoxelSurface`，
  `src/voxdrsys.cpp`），快取成 RLE 圖片，再像 SHP 一樣貼上：
  `TechnoClass::Techno_Blit_Voxel`（`src/techno.cpp:5600`）呼叫
  `RLE_Blit(..., Get_Z_Adjust(), Get_Z_Gradient(), ...)`；Techno 預設 `ZGRAD_90DEG`
  （`include/techno.h:375`）。
- `VoxelDrawZBuffer` / `UseBuffer=yes`（SHAD、SCHP、SCHD、HIND）是單次繪製專用的緩衝，
  只處理 voxel 自己的部件遮擋，不是共用緩衝。
- 線條逐像素比對共用緩衝：`XSurface::Draw_Depth_Shaded_Line(cliprect, start, end, color,
  start_depth, end_depth, write_depth)`（`src/xsurface.cpp:300`）。
- 社群逆向（YuriPlanet/vera20k PR 4746、3604、2355）：以有號值比較、存低 16 位元；步兵傳
  zadjust -10，`DrawSHP` 再加 -2；與上述 decomp 結構一致。

結論：忠於原版的目標是單一 Z 模型，VXL、SHP、地形、線條都用「底邊螢幕列 + zadjust，
依漸層或 z-shape 變化」。讓 sprite 去配合逐 voxel 的 3D 深度，反而比讓 voxel 寫 sprite 式
深度更不像原版。

## OpenRA（僅供參考）

- release-20200503 `RenderVoxels` 建 `ModelRenderable(..., 0, ...)`：zOffset 為 0，
  `RenderVoxelsInfo` 沒有 `ZOffset` 欄位；偏移之後經 `IRenderable.WithZOffset` 加上。
  sprite 的深度路徑沒有查到。

## Bevy 0.20 事實（對照本機 0.20.1 原始碼，2026-12-21）

- sprite 現在是 mesh：`SpriteMeshPlugin` 給每個 `Sprite` 一個共用的單位四邊形 `Mesh2d` 與
  `MeshMaterial2d<SpriteMeshMaterial>`（`bevy_sprite_render/src/sprite_mesh/mod.rs`）。舊的
  sprite pipeline 只畫 `Text2d`。自訂 sprite shader 用 `SpriteMaterial<M: MaterialExtension2d>`。
- `Sprite.alpha_mode`（`SpriteAlphaMode::Opaque` / `Mask(cutoff)` / `Blend`，預設 `Blend`）決定階段：
  Opaque 與 Mask 進分箱的 `Opaque2d` / `AlphaMask2d`，寫深度（`Depth32Float`、`GreaterEqual`）；
  `Blend` 進排序的 `Transparent2d`（排序鍵 = z + `depth_bias`），只測不寫。
- sprite material 依不同的 `Sprite` 值快取（圖片、atlas layout 與 index、顏色、翻轉、尺寸、rect、
  alpha 模式、anchor），所以每個動畫格或 tint 都是一個 material asset。這個 material 是 bindless
  （`#[bindless]`，Linux 每個 slab 最多 2048 個資源），分箱的 bin key 用 slab 的 bind group，
  所以支援 bindless 時不同 sprite material 仍能合批。依賴之前要在執行時確認 bindless 有開（裝置 features）。
- 批次需要相同 pipeline、draw function、bind group（material 或 bindless slab）與 mesh。排序階段只有
  排序後相鄰的項目能合併，material 交錯就斷批；分箱階段不論順序都依 key 合併。這就是 28c-2
  1351 個獨立 material 平均掉 24%、最差掉 59% FPS 的原因（Bevy 0.15，沒有 bindless）。
- 0.20 的 `MeshTag`（每個 instance 一個 u32）`Mesh2d` 與 `Mesh3d` 都能用；fragment shader 可以寫
  `@builtin(frag_depth)`。
- 深度仍是每台相機各自一份：每個 `Camera2d` view 有自己的 `view_depth_texture`，每個 view 清成 0.0；
  `Camera3d` 也有自己的。2D 與 3D 相機永遠不共用遮擋；`Mesh2d` 只在 `Core2d` 畫，`Mesh3d` 只在
  `Core3d` 畫。單一深度模型仍然需要單一相機。
- render pass 是 `Core2d` / `Core3d` schedule 裡的 system（0.19）。每個 pass 各自結束一個 command
  buffer，所以每多一台相機就多付固定的 pass（writeback、resolve、upscale）：七台相機吃掉 19% fps，
  暫時以 `Msaa::Off` 解決（PROJECT_STATUS 技術債「30.0 MSAA」）。減少相機本身也是效能修正。
- 在 `Camera3d` 加 `ClusterConfig::None` 會讓 0.20 崩潰（寬 0 的 clustering dummy texture）；
  需要時改用全域 `GlobalClusterSettings.gpu_clustering = None` 關掉 GPU clustering。
- `bevy_sprite3d` 依（圖片、alpha 模式、tint）快取 material，本身不提供 2D/3D 共用深度。

## 建議設計（推論）

1. VXL、SHP、要測深度的 VFX 共用一台相機、一個深度目標。0.20 比較輕的選擇是單一 `Camera2d`：
   SHP 維持 sprite（`SpriteAlphaMode::Mask`），VXL mesh 改成 `Mesh2d` 加自訂 `Material2d`，
   在 vertex shader 套 30 度視角。另一條路是所有 sprite 改成單一 `Camera3d` 裡的 `Mesh3d` 四邊形，
   會帶進 3D 機制（GPU preprocessing、clustering），在 Iris Xe 上有固定成本；兩條都先實測再選。
2. SHP sprite 以 alpha-cutout 四邊形繪製：用 0.20 sprite 加 `SpriteMaterial` 擴充，或共用一個 atlas
   material 加每個 instance 的 `MeshTag`；逐 instance 資料帶 atlas UV、Z 起點（底邊螢幕列）、
   zadjust、漸層編號、色盤 / remap。
3. fragment 深度照原版公式：起點 + zadjust 依漸層變化，建築取樣 z-shape（`BUILDNGZ`）。
4. VXL mesh 改寫同樣的 sprite 式深度（底邊列 + `Get_Z_Adjust()` + `ZGRAD_90DEG`），
   不用逐 voxel 的 mesh 深度。
5. 先畫不透明與 cutout（分箱），再畫真正半透明的效果（排序、只測不寫）；線條與聲波逐像素測試。

遷移順序：(a) 單一相機、每個 sprite 固定深度的 cutout 四邊形；(b) instance buffer 與 atlas；
(c) 漸層與 z-shape；(d) VXL 寫原版深度；(e) 有深度判定的效果；(f) 每次一支 smoke 移除舊
workaround（28h-3 水下 tint、VFX 圖層覆蓋物）。陰影系統與 30a instancing 建在這之上。

## 待解問題

- `ZGradients[]` 的數值（step 分子 / 分母、line increment）是 `gamemd` 的資料，decomp 沒有，
  要從執行檔讀。
- `BUILDNGZ` z-shape 的格式，以及 frame offset 怎麼定位它。
- 在 Intel Iris Xe 上以實際 sprite 數量寫 `frag_depth`（失去 early-Z）的成本，
  對比每個 sprite 固定深度。
- Phase 30.0（Bevy 0.20）已完成，上面的事實來自 0.20.1。待查：Iris Xe 的 Mesa 上 bindless sprite
  material 是否有開；動畫 sprite 每格一個 material 在實際 sprite 數量下的成本，對比單一 atlas material 加 `MeshTag`。
- shader 能否不複製就讀主深度緩衝（「一定要複製」的論點已被駁回）。

## 反模式

- 每個實體一份 material、貼圖或 bind group（破壞批次）。
- 用 alpha / 時序之類的個別技巧假裝遮擋（28h-3 tint）：改由共用深度模型處理。
- 把 `VoxelDrawZBuffer` / `UseBuffer` 當成場景深度緩衝。

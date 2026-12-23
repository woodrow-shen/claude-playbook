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

## 原版 voxel 打光（VPL，已查證 2026-12-21）

Phase 30.1-0。來源：meastes `techno.cpp` / `voxdrsys.cpp` / `voxlib.cpp`、clone_ra2 `voxel.cpp` / `matrix3d.cpp`、`game.exe`。兩份 decomp 對打光呼叫的說法不一致，以 `game.exe` 為準。

- **`voxels.vpl`**（`local.mix`，8976 bytes）：
  - 格式：16 byte 標頭（`RemapStart=16`、`RemapEnd=31`、`LUTCount=32`、未用），接著 256 色 6-bit 調色盤，再接著 32 段 x 256 個調色盤 index 查表。
  - 第 8 段是原色（256 個 index 中有 199 個對應到自己，1.00 倍亮度）。用 VPL 自己的調色盤量，第 0 段約 0.62 倍、第 16 段約 1.24 倍、第 31 段約 1.68 倍。
  - 陣營色 16-31 只會對應到 16-31 之內的 index。
- **每個 voxel 的流程**：段號 = 打光表[法線 index]；index = VPL[段號][顏色 index]；RGB = 擁有者的單位調色盤加陣營色（`ColorSchemes[House->Scheme]->Converter`，在 blit 時套用）。
- **打光表：漫射加 specular。**
  - `game.exe` 0x6D24E0（techno 的 voxel 繪製）呼叫 0x7170D0，也就是帶 specular 的 `Precalculate_Light`，強度 3.0f。這裡 meastes 是對的，clone_ra2 寫成只有漫射是錯的。
  - 對第 0 層法線表裡的每個法線 n：
    - `d = n·L`；
    - `h = n·normalize(L + V)`；
    - `s = h / (3 - 3h + h)`；
    - 段號 = `(unsigned char)((max(d,0) + max(s,0)) * 16)`。轉型會無條件捨去；結果可能到 32，所以要限制在 31 以內。
  - 法線 index 253-255 固定是 16。
- **光源與視點。**
  - 畫面空間的光 `L = RotateY(0.785375) * (-0.70710599, -0.70710599, 0) = (-0.5, -0.707, 0.5)`。角度從 `game.exe` 0x79ACF0 讀出。view 空間的 x 朝右、y 朝上（畫面會翻轉 y）、z 朝向觀看者。
  - 光用 `IsometricViewMatrix * 繪製矩陣` 的剛體反矩陣轉進模型空間：
    - `IsometricViewMatrix = I.RotateX(-60°).RotateZ(-45°)`；
    - 繪製矩陣是 `LocomotionClass::Draw_Matrix` 的 `RotateZ((Dir32 - 8) * -2π/32)`，沒有縮放。
  - V 是 `inverse(單位矩陣) * (0,0,1)`，也就是模型的 +z（`0x839A70` 在啟動時設成單位矩陣）。
  - L 和 V 都不經過 HVA 的分段矩陣，所以 HVA 的分段動作不會改變光的方向。
- **實際上哪些面亮**：以灰熊坦克為例，L 轉進模型空間後，朝畫面左下、朝向觀看者的面最亮（約第 23 段）；車頂約第 4 段，邊緣有 specular 亮點。
- **驗證**：用這個公式離線渲染 `gtnk`，四個朝向都和原版灰熊的圖一致。同一個渲染器只用漫射時，整體明顯太暗。腳本是 `scratchpad/py/stock_render.py`（暫存，不保留）。
- **顏色比對**：要用原版陣營色（`palette.rs` 的 `stock_remap_ramp`），不能自己編色階。用 DarkBlue 渲染後，每個朝向仍比原版圖暗約 1.12 倍，這是地圖 `[Lighting]`（調色盤與每格亮度）造成的，不是 VPL 公式的問題（已記入 PROJECT_STATUS 技術債）。
- **名稱**：`mtnk` 是天啟坦克，`gtnk` 才是灰熊。

- **我們的實作（30.1-0，2026-12-21）**：
  - shader 在 view space 算：mesh 法線與模型 +z 經 `world_from_local` 再 `direction_world_to_view`，L 是固定的 view-space 光；剛體變換互相抵消，不需要朝向換算，之後 VXL 改到 `Camera2d` 也照樣成立。
  - 段號在 vertex 階段算（flat），fragment 讀每個擁有者一張 32 x 256 的合成調色盤（`palette[vpl[s][c]]`，CPU 端 `lit_palette_rgba` 建）；顏色 0 維持透明。
  - storage buffer 的顏色必須是線性值：以 sRGB 位元組送進去會被再編碼一次，顏色偏淺。
  - mesh 保持 VXL 原本座標軸（30.1-0b）：原版 `Prep_For_Object` 只把螢幕 Y 取負號，舊的 `LIMB_AXIS_SIGN` (1,-1,1) 讓每個模型左右鏡像；鏡像也讓面的頂點順序反過來，背面剔除把朝外的面丟掉，畫出遠端牆面的內側（偏暗）。法線直接用原始表；單元測試固定原版那一側與朝外的頂點順序。
  - smoke `AUTO_VXL_VPL` 用實際像素對照預測顏色判定。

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

## Spike 30.1-1：VXL 進 actor camera（2026-12-22）

丟棄式程式碼（未 commit），四個門檻全過。

- **深度編碼，候選 (a)**：VXL part 改成 `Mesh2d`，材質是 `VxlMaterial` 的 `Material2d` 移植，放在 `ACTOR_LAYER`；transform 保留舊 VXL camera 的世界座標。
  - vertex shader 用舊 VXL camera 的視角旋轉（取自同一個 `looking_at`）轉換世界座標：view xy 就是 2D 世界 xy，view z 是朝向觀者的深度。
  - 2D 世界 z = `tag + k * view z`，再乘 `view.clip_from_world`，voxel 就落在 sprite 的深度映射裡。
  - `MeshTag` 以 f32 bits 帶 `z_from(錨點) - k * viewdepth(錨點)`。錨點是 `GpuVxlRoot` 祖先：`vxl_ground_wpos(translation, TerrainHeightOffset)`，level = offset * cos30 / 15。
  - `k = 0.001`：一輛坦克約占 +-0.03 z（不到半個像素列）；2D 深度範圍 2000（`default_2d` near -1000、far 1000），`Depth32Float` 一步約 1.2e-4，一個 voxel 仍有好幾步。沒看到 z-fighting。
  - 法線和模型 +z 先過同一個視角旋轉再算 `stock_section`；光照不變（空地坦克 spike 開／關像素完全相同）。
  - `Mesh2d` pipeline 是 `cull_mode: None`；材質要設 `Face::Back`（voxel 面是 CCW 朝外）。
  - 不透明 voxel 用 `AlphaMode2d::Mask(0.01)`（binned、寫深度）。
- **結果**：
  - 地圖建築、樹、石頭會擋住後面的坦克；坦克在前會擋住後面的步兵 sprite。
  - Iris Xe + Mesa 上 sprite material 是 bindless。
  - AUTO_PATROL fps 交錯量：cum_avg 49.6 / 49.1（HEAD）對 53.2 / 53.7（spike）；一部分來自少一台 camera，場景 voxel 也少。
- **已知限制**：
  - 地形仍在自己的 camera，崖面不會擋住後方的單位。原版 TMP tile 帶每像素 Z 資料；這是 30.1-3。
  - 每個 sprite 只有一個平的 z（底部那列），前一排的樹會整個蓋住坦克；原版 gradient 和 z-shape 是 30.1-5。
  - 建築陰影 sprite 用建築的 z，會壓暗後面的坦克；陰影應放 `GroundDecal`。
  - 遊戲中蓋的建築 z 固定 900（`spawn_tuner_building_at_world`），會蓋過所有 voxel。
- **範圍決定（使用者，2026-12-22）**：30.1-2 只換 camera（編碼 (a)，座標不動）；統一座標路徑（`pixel_to_vxl_3d`、`wpos_to_vxl_3d`，約 200 處）之後另開一步。

## 30.1-2：VXL 進 actor camera 落地（2026-12-23）

採用 spike 的編碼 (a)，程式在 `voxels::depth_tag` 與 `assets/shaders/vxl_material.wesl`；camera 7 → 6。

- 錨點：`GpuVxlRoot` 地面單位用自己的列（`ZLayer::Actor`）；建築 VXL 砲塔用建築的列（`ActorOverlay`，畫在自己建築之上）；`Fly` 單位、`AirborneVxl`（炸彈、碎片）、`LiveProjectile` 加 `AIR_BAND`（400），在所有地面列之上。原版飛機（`SHAPE_NORMAL`，clone_ra2 aircraft.cpp:558）與 VXL 子彈（`SHAPE_ALPHA`，bullet.cpp:896）不讀 Z，在地面層之後畫。
- 遊戲中蓋的建築用地基的列（`z_from`），不再固定 z 900。
- voxel 加 `NoFrustumCulling`：3D 世界的 `Aabb` 對 2D 視錐不對；統一座標路徑時再算 2D `Aabb`。
- smoke `AUTO_VXL_OCCLUSION`：小屋 (96,5) 後的坦克被擋（71% 像素改變），前一排的 GI 畫在車身上；改之前兩項都 FAIL。
- fps（AUTO_PATROL 交錯量）：cum_avg 50.7 / 50.3 → 53.5 / 54.0，max 94.5 / 89.3 → 132.5 / 115.7。
- 仍待處理：SHP 影子跟物體同一個 z，會壓暗後面的 voxel（改放 `GroundDecal`）；懸崖不擋 voxel（地形，30.1-3）；每個 sprite 只有一個平的 z（30.1-5）。

## 30.1-3：地形與 sprite 進原版 Z buffer（2026-12-24）

- 地形進主 camera（camera 5 → 4）。tile 是 `Mesh2d` + `TerrainDepthMaterial`。
  - alpha 存深度碼 `29 - zbyte + 129`（clamp 到 1..254）；0 代表透明，255 代表沒有 Z（畫在最遠處）。
  - shader 寫 `world.z + (code - 129) / 15`。
- 每個 actor layer sprite 用 `SpriteMaterial<StockZSprite>` + `MeshTag`（斜率、`zd + 2048`、底部透明列數）。
  - shader 照原版 tie row 寫深度；sprite 只讀不寫深度。
  - zd 依種類：步兵與樹 -12、影子 -4、礦與橋 -2、彈坑 -1、bib -3、其他 -2，再減高度。
- 陷阱（已修）：用 `Without<MeshTag>` 分辨 VXL 和 sprite，在 sprite 也帶 `MeshTag` 後就失效，建築 turret 找不到本體、深度變 0、被地形蓋住。
  - 改用 `With<Sprite>` 或 VXL material 過濾。
- 未完成：
  - voxel 仍是舊刻度。原版從圖像底列起算 90DEG 斜率（techno.cpp:7508 / 7590），vertex shader 只要 `z = C + v.y / 45`。
  - 建築 turret 的 zd 是 `TurretAnimZAdjust` 減高度（building.cpp:1264；CAOUTP -140）。
  - `BUILDNGZ` z-shape、`RadGlow`、sonic 都還沒接上。
- smoke：`AUTO_CLIFF_OCCLUSION`，地形還在自己的 camera 時 FAIL 2/3，30.1-3 PASS 3/3。

## 待解問題

- `ZGradients[]` 的數值（step 分子 / 分母、line increment）是 `gamemd` 的資料，decomp 沒有，
  要從執行檔讀。
- `BUILDNGZ` z-shape 的格式，以及 frame offset 怎麼定位它。
- 在 Intel Iris Xe 上以實際 sprite 數量寫 `frag_depth`（失去 early-Z）的成本，
  對比每個 sprite 固定深度。
- Phase 30.0（Bevy 0.20）已完成，上面的事實來自 0.20.1。Iris Xe 的 Mesa 上 bindless sprite material
  有開（spike 30.1-1）。待查：動畫 sprite 每格一個 material 在實際 sprite 數量下的成本，對比單一 atlas material 加 `MeshTag`。
- shader 能否不複製就讀主深度緩衝（「一定要複製」的論點已被駁回）。

## 反模式

- 每個實體一份 material、貼圖或 bind group（破壞批次）。
- 用 alpha / 時序之類的個別技巧假裝遮擋（28h-3 tint）：改由共用深度模型處理。
- 把 `VoxelDrawZBuffer` / `UseBuffer` 當成場景深度緩衝。

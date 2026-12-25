# pixel45 / v4 美术原型：45° 俯视 + 屏幕空间 1:1 像素管线

> 2026-12-25。按 `../diorama45/REVIEW.md` 审查结论重建的 960×540 原型，**独立切片分支 `art/pixel45-v4-slice`（基于 main 的附加提交，不合并进 main 主轴；本地工作副本仍在被忽略的 `docs/_local/`）**。
> 目标：45° 俯视（云顶之弈棋盘角度）、棋盘与环境自然过渡、像素清晰明显、四周无虚空、物体尺度统一、延续 Git 现有 Rika 的暖奶油沙/黄绿/深青绿基调，并吸收八方旅人2 的「3D 环境 + 2D 像素立牌/插片」层次。
> 切片自包含说明：`reference_v3/` 放了 v3 对照基线 4 张图（`bg_safe_960 / bg_dusk_960 / hud_mock_safe_960 / hud_matte_960`），`make_compare.py` / `compute_metrics.py` 在找不到 `../diorama45/` 时自动回退到该快照；v3 完整目录仍只保留在本地。

## 1. 交付物（`out/`）

| 文件 | 说明 |
|---|---|
| `bg_day_960.png` / `bg_dusk_960.png` | 正式 960×540 背景（safe 机位，master64 严格 49 / 54 色），含屏幕空间 1:1 像素棋盘叠层 |
| `hud_mock_day_960.png` / `hud_mock_dusk_960.png` / `hud_mock_safe_960.png` | 干净 HUD matte + 12 个 64px 单位 + 透视高亮 mock（`safe` 为 day 别名） |
| `showcase_units_day_960.png` / `showcase_units_dusk_960.png` | 无 HUD 展示图（单位/阴影/Y-sort/悬停青框/选中金框） |
| `board_overlay_day.png` / `board_overlay_dusk.png` (+ `_preview.png`) | 透明棋盘叠层源（RGBA 960×540，全部 master64，14/15 色）与透明底预览 |
| `grid_overlay_day_960.png` | 格线 + `c,r` 编号校验图（8×4，32 格） |
| `grid_projection_safe.json` | safe 相机投影数据（`out_godot/`、`pixel45/` 根、`out/` 三处一致） |
| `hud_matte_clean.png` | HUD-only 子场景黑/白差分 matte（可玩区 alpha=0；x=767 为右栏自身描边） |
| `pixel_feel_zoom.png` | 3× 最近邻放大对照：v3 发软 vs v4 喷泉/拱门/旗与棋盘硬边像素 |
| `compare_git_vs_pixel45.png` | Git 现状 `a2_12b_960` vs v4 背景 |
| `compare_v3_vs_v4_bg.png` / `compare_v3_vs_v4_hud.png` | v3 vs v4 背景 / HUD mock 对照 |
| `compare_day_dusk_960.png` / `compare_showcase_vs_dusk.png` | day/dusk HUD mock 对照；单位展示 vs 黄昏背景 |
| `metrics.json` / `metrics_print.txt` / `perspective_board_test.txt` | 机器可读验收指标、打印值、投影自测输出 |
| `evidence/` | `zoom_board_day/dusk.png`、`zoom_mock_units_day.png`、`zoom_mock_top_day.png` 放大图；`hud_matte_v3_vs_v4.png` 泄漏对照；`hud_matte_v4_on_light.png` |

源码/管线全部在本目录：

- `gen_sprites.py`（5 个新 Rika 植被母版：`tree_round_b` / `conifer_b` / `hedge_b` / `bush_flower_b` / `ivy_b`）、`gen_props.py`（长椅、木桶木箱）→ 母版保存在 `ai_candidates/`（重跑会消耗 Rika 积分，母版不可重放请保留）。
- `make_assets.py`：master64 索引贴图（32px/m，`paver/grass/wall/ruin/roof/bark/leaves`）、清理后的 day/dusk 1:1 植被/道具 sprite（去背、BOX 缩采样、去 <8px 碎块、去内部平色背景袋、master64 量化）、新像素旗（中央 42×74、侧旗 28×54，日/黄昏）、Bayer 椭圆阴影 `shadow_dither.png`、远景林墙 `forest_wall.png`（960×150，1:1 屏幕像素）。输出到 `src/`。
- `out_godot/`：Godot 4.7 Forward+ 离线烘焙工程（**自包含**；`diorama.gd`、`project.godot` MSAA=0、`textures/`、`units/`）。两份原图 `shots/raw_day_960.png` / `raw_dusk_960.png`。
- `hud_capture/`：`hud_only_960.gd`（本地子类 `battle_960.gd`，固定 RNG seed=20261225、停 timer、隐藏 BoardView/Units、只画 HUD，不改主工程）+ `hud_only_960.tscn` + `capture_hud_matte.gd`（4.5.1 非 headless 采黑/白帧）+ `build_hud_matte.py`。
- `make_board_overlay.py`：逐屏幕像素射线-地面求交，在屏幕网格上直接绘制棋盘/草缘/步道/碎石/草丛/花（1:1 像素，不用重采样）。
- `build_final.py`：3D 原图 → master64 最近色量化 → 叠棋盘层 → 最终背景。
- `make_mock.py`：透视高亮（master 色硬像素填充/描边，位于单位下层）、单位像素点阵阴影、Y-sort 64px 单位、HUD matte 合成。
- `perspective_board_view.gd` + `test_perspective.gd`：加固后的透视棋盘映射工具与自测（坏 JSON/缺字段/非数值/越界 cell 安全返回）。
- `make_compare.py`、`compute_metrics.py`：对照图与验收指标。

## 2. 关键结果（对应 v3 REVIEW）

| 项目 | v3 `diorama45/` | v4 `pixel45/` | 证据 |
|---|---|---|---|
| 最终颜色数 / 调色板 | day 82,956 / dusk 128,381；`shallow_rich` 44 色仅 10/44 在 master64 | **day 49 / dusk 54，全部属于 `assets/palette.gpl` 64 色**（脚本断言） | `metrics.json`、`build_final.py` |
| 像素密度 | 32px/m 贴图但 MSAA 4×、连续光照渐变、sprite 被压扁/旗 0.44× | **MSAA=0、Nearest、3D 贴图 32px/m；billboard 按深度补偿，1 源像素 = 1 屏幕像素**；侧旗 28×54 贴图在屏幕上即 28×54px | `pixel_feel_zoom.png`、`out_godot/diorama.gd` `_add_billboard` |
| 棋盘 | 3D 平面 + 贴图，中心细节梯度 1.16 vs 拱门 14.29（倒挂），草边直缝 | **屏幕空间 1:1 逐像素重绘**：8×4 轻棋盘 + 2×2 硬边色簇、沙纹短划、碎石、草丛/花、格角小簇、外圈草缘 + 台阶步道；125,471 px 叠层，14/15 色；2px 步长转义密度 棋盘/拱门 = 0.36（day）/0.33（dusk），v3 为 0.22；格间平均亮度差 11.1（day）/ 7.7（dusk） | `board_overlay_*.png`、`evidence/zoom_board_*.png`、`metrics.json` |
| 色板/绿色过渡 | 草地→棋盘直切 | 顶部露台改为紧凑布局（y≈70..190）；台阶正下方接 1.4m 草缘 + 中轴石板步道再入沙地；左右/底部草缘为不规则像素边界 + 稀疏花/草外溢；避开 3D 水池/灯柱/花盆（道具已外移） | `bg_day_960.png`、`evidence/zoom_board_day.png` |
| 虚空/背景 | 平面 `leaves` 色块或森林露缝，镜像树重复 | 960×150 **1:1 远景林墙**（从新 sprite 生成、master64、无光照、深度 52 的相机平行面），两层远近树 + 左右大树 + 紧凑露台；底部/两侧由草缘、灌木、水池、长椅、木桶、雕像填满，无纯色虚空 | `compare_git_vs_pixel45.png`、`bg_day_960.png` |
| 建筑几何 | 柱顶悬空 0.33m、长椅靠背错轴、金字塔法线朝内、~120 行死代码 | 拱门重排：柱础→柱身 1.75m→柱头→楣梁底 = 柱头顶（**无悬空**，拱顶屏幕 y≈70，落在 HUD 顶栏 y=60 以下完整可见）；长椅/木桶/雕像改 2.5D sprite；删除 `_add_pyramid`、`mats.backdrop`、未用 RNG 等死代码；新增拱门内暗龛让喷泉/青晶更跳 | `evidence/zoom_mock_top_day.png`、`out_godot/diorama.gd` |
| HUD matte | 含旧棋盘白框、4 个旧单位影子、商店跨帧随机；可玩区泄漏 4,497px | **HUD-only 子类**固定 RNG + 停 timer + 隐藏 BoardView/Units，只画 HUD；黑/白差：white<black 像素 0；**可玩区 x192..766, y60..383 alpha>0.02 = 0px**（x=767 有 313px 为右栏外框描边，非泄漏）；商店区跨帧不一致 0px | `evidence/hud_matte_v3_vs_v4.png`、`metrics.json` |
| 透视映射工具 | 越界/坏 JSON 会抛错 | `perspective_board_view.gd` 全量校验 corners/centers/board/数值有限性，越界 polygon 返回空、center 返回零、`cell_at` 界外/NaN 返回 (-1,-1)，`draw_highlight` 空 canvas/越界安全 | `out/perspective_board_test.txt`：**PASS 32/32 centers、256/256 nudged corners、坏输入 10 项、界外/排序** |

投影（safe 机位：pitch 43° / FOV 28° / dist 36.5 / target (0,-0.8,-1.7)，960×540）：
- 棋盘世界：x∈[-8,8]、z∈[-4,4]、y=0.165，格 2m；屏幕四角 TL(249.13,204.36) TR(710.87,204.36) BL(206.48,378.78) BR(753.52,378.78)，完整落在 HUD 可玩区（y60..383）内。
- 1:1 原理：离屏烘一张 960×540；贴图 32px/m（棋盘中心屏幕密度 29–34px/m ≈ 1:1）；billboard 用 `depth=(base-cam)·fwd` 与 `world_px=tex_px/focal*depth` 并按 pitch 倾斜到与相机轴垂直；最终整图用 CIELAB 最近色量化到 master64（3D 部分无抖动，棋盘沙地仅用 2×2 块状色簇保持硬边像素簇）。

## 3. 尺度与风格口径

- 2m 格 / 中心 ~30px/m；64px 单位立牌（内容约 52px，≈1.8–1.9m）；长椅 48px 高（≈1.6m）、木桶木箱 46px、石像 76px、灯柱 2.9m、绿篱 56px；树屏高 168–196px（≈6–8m）；侧旗 28×54px、中央旗 42×74px；建筑层高按 32px/m 材质 + 2m 格反推，不再出现旗 0.44× 或 3D 道具糊成一团。
- 参考取舍：Git `a2_12b_960` 的暖沙/黄绿/深青绿与 64 色规范 + 低饱和 Rika 植被；八方旅人2 的「3D 光影环境承托 2D 像素立牌 + 远景密林/空气雾」；云顶之弈的 43° 透视棋盘、满画幅场景与格高亮。没有做 TFT 的现代街道/霓虹，也不改旧 960 HUD 布局。
- 仍有限制：离线烘焙为固定机位；billboard 不能运行时转镜头；3D 建筑仍为几何组合（靠 32px/m 索引贴图 + 像素化呈现）；水池/材质/灯光在 4.7 Forward+ 烘焙；运行时接入仍需主工程改造（透视 BoardView 用 `perspective_board_view.gd`、Units Y-sort、HUD z 层序、Boss 128/256px 尺度、高亮在单位下层），本轮未动主工程。

## 4. 复现步骤（PowerShell，工作目录 `docs/_local/hd2d-board-960/pixel45`）

```powershell
cd docs\_local\hd2d-board-960\pixel45

# 0) 可选：重新生成 Rika 母版（消耗积分；已有母版时不必跑）
python gen_sprites.py
python gen_props.py

# 1) 生成贴图/sprite/旗/阴影/林墙 -> src/
python make_assets.py
New-Item -ItemType Directory -Force out_godot\textures\foliage,out_godot\textures\foliage_dusk | Out-Null
Copy-Item src\textures\* out_godot\textures\ -Force
Copy-Item src\sprites\* out_godot\textures\foliage\ -Force
Copy-Item src\sprites_dusk\* out_godot\textures\foliage_dusk\ -Force

# 2) Godot 4.7 离线烘焙（--path 相对当前目录；repo 根的 tools/godot）
$g47 = "..\..\..\..\tools\godot\Godot_v4.7-stable_win64_console.exe"
Remove-Item -Recurse -Force out_godot\.godot -ErrorAction SilentlyContinue
& $g47 --headless --path out_godot --import
& $g47 --path out_godot --write-movie shots/p45_day.png  --fixed-fps 30 --quit-after 2 -- dump
& $g47 --path out_godot --write-movie shots/p45_dusk.png --fixed-fps 30 --quit-after 2 -- dusk
Copy-Item out_godot\shots\p45_day00000001.png  out_godot\shots\raw_day_960.png  -Force
Copy-Item out_godot\shots\p45_dusk00000001.png out_godot\shots\raw_dusk_960.png -Force
Copy-Item out_godot\grid_projection_safe.json out\grid_projection_safe.json -Force
Copy-Item out_godot\grid_projection_safe.json grid_projection_safe.json -Force

# 3) 棋盘叠层 + 最终背景（输出到 out/）
python make_board_overlay.py
python build_final.py

# 4) 干净 HUD matte（必须 4.5.1 非 headless；--path 为 repo 根）
$g45 = "..\..\..\..\tools\godot\Godot_v4.5.1-stable_win64_console.exe"
$hudcap = "res://docs/_local/hd2d-board-960/pixel45/hud_capture"
& $g45 --path ..\..\..\.. --script "$hudcap/capture_hud_matte.gd" -- black "$hudcap/hud_black.png"
& $g45 --path ..\..\..\.. --script "$hudcap/capture_hud_matte.gd" -- white "$hudcap/hud_white.png"
python hud_capture\build_hud_matte.py

# 5) 展示/mock、对照图、指标、映射自测
python make_mock.py
python make_compare.py
python compute_metrics.py
& $g45 --headless --path ..\..\..\.. -s docs/_local/hd2d-board-960/pixel45/test_perspective.gd
```

注意：Godot 4.7 的 `--write-movie` 会同时写 `.wav` 与两帧 PNG；`build_final.py` 读取 `raw_day_960.png` / `raw_dusk_960.png`（缺失时回退 `p45_*00000001.png`）。若重导贴图后画面未更新，删掉 `out_godot/.godot` 再 `--import`。`out_godot/.godot` 与 `out_godot/shots/*.import` 为本地缓存，不入库；`tools/godot` 的编辑器 exe 已在主工程忽略，本机自带 4.5.1 / 4.7 console 可直接使用。

## 5. 对照结论（详见 `out/compare_*.png` 与 `pixel_feel_zoom.png`）

1. **相对 Git 现状**：保留暖奶油沙、黄绿植被、深青绿阴影与 64 色索引规范；视角从 90° 正交改为 43° 透视，棋盘嵌入有露台/喷泉/拱门/密林/水池/长椅/木桶/石像的完整庭院，格子投影/高亮/单位 Y-sort 已用 32 点自测验证。
2. **相对八方旅人2**：3D 光照环境 + 2D 像素立牌/插片 + 远景密林/雾/SSAO 的 HD-2D 层次保留；但像素最终锁 64 色、1:1 硬边，不追求 3D 写实材质或景深。
3. **相对云顶之弈参考**：取 43° 透视棋盘、满画幅场景、棋盘四周自然过渡与选中/悬停高亮；不做现代霓虹街道，棋盘保持 8×4 与现有 960 HUD 安全区。

> 已按约定只上传独立切片分支 `art/pixel45-v4-slice`（基于 `main` 的附加提交，不改主工程代码、不合并进 `main`）；`main` 停在 `f5e2007`，主工程工作树与 tracked 文件未动。

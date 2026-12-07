# 美术相关改造清单（Art TODO）

> 建立：2026-12-02。勾选式清单，逐条完成后打勾。
> 决策依据：`docs/art_decisions.md`。评审图：`docs/battle_board_128_1920_mock.png`、`docs/art/company_identity_v1.png`。
> 标记：触发条件 `[H]` 1920 确认后 / `[I]` 徽记确认后 / `[T]` 随时。

---

## A. 代码：128 / 1920 切换 `[H]`

- [x] `project.godot`：`viewport_width/height` 1600×900 → **1920×1080**；`window_width_override/height_override` 同步。
- [x] `scripts/scenes/battle.gd`：`CELL 96→128`、`ORIGIN (416,258)→(328,242)`、注释与 HUD 文案。
- [x] `scripts/scenes/battle.gd`：删掉 `_add_monster(..., scale_f, feet_y)` 的 `scale_f/feet_y`，改为**内容包围盒对齐**（`get_used_rect`，缓存）。
- [x] `scripts/dev/map_layer_test.gd`：同上；`feet_y 211/183/101` 全部删除。
- [x] `scripts/dev/map_layer_test.gd`：HUD 文案 `cell 96` → `cell 128`；`draw_string` 坐标标注。
- [x] `scripts/scenes/art_test.gd`：`draw_rect(1600,900)` → 1920×1080；标注文案。
- [x] `scenes/battle/battle.tscn`：`Board.position → (328,242)`；背景 ext_resource 换成新占位图。
- [x] `scenes/dev/map_layer_test.tscn`：同上。
- [x] `scripts/scenes/battle.gd`：删除 `_paint_board()` / 占位 TileMap；新增 `scripts/battle/board_view.gd` 覆盖层，只画 hover/选中/不可放置描边，不画 tile 图片。
- [x] `scripts/scenes/battle.gd`：UnitView 单位的阴影改由 `UnitHud` 画 72×24 定量椭圆；`battle.gd` 跳过 UnitView，避免双阴影。旧 Sprite2D 怪物仍用原 `draw_circle`（待统一）。
- [x] `scripts/battle/battle_unit.gd`：`footprint: int = 1`（N×N 格，Boss 2/3）；矩形距离、边界内移动、占位碰撞（2026-12-07）。

## B. 代码：表现层缺口（与美术直接相关） `[T]`

- [x] `scripts/battle/unit_view.gd`：补 `Shadow / HpBar / StarPips / StatusIcons`（`UnitHud` 单脚本绘制；状态图标目前只有占位数量，等状态系统接真实列表）。
- [x] 1px 网格统一第一版：`FOOT_Y=120` 整数化、像素阴影 `assets/sprites/fx/shadow_ellipse_72x24.png`、UI 字体 `assets/fonts/pixel_ui_font.tres`（无 AA 占位）。
- [ ] UI 换正式中文像素字体（Ark Pixel / Fusion Pixel），替换 SystemFont 占位。
- [ ] 像素网格决策：`docs/pixel_grid_analysis.md`（背景 1px 细节簇约 2px；待选“A 保留背景 + 角色/UI 2px”或“B 全部 2px”）。
- [ ] `scripts/battle/unit_view.gd`：读 manifest 决定 `pivot/scale`，不再依赖场景里手填。
- [ ] `scripts/battle/unit_view.gd`：`walk` 缺失时用 idle + tween 位移；`cast` 缺失时已有 attack 回退，需补 `hit` 缺失时走 shader。
- [x] `scenes/battle/unit_view.tscn`：`visual_scene` 改为 `res://assets/sprites/units/paladin/paladin_view.tscn`，帧/tres 一并迁入。
- [ ] 新增 hit flash shader（`表现方案 §5.9` 已给代码）+ 挂到 UnitView。

## C. 资源：128 棋盘与占位 `[H]`

- [x] 新建 `assets/sprites/maps/placeholder/board_tiles_128.png`（512×128，4 变体）。
- [x] `assets/sprites/maps/placeholder/board_tileset.tres`：`texture_region_size`/`tile_size` 96→128，贴图换新。
- [x] 新建占位背景 `assets/sprites/maps/placeholder/bg_1920x1080.png`（石台 1024×512 @ 328,242）。
- [x] 1920×1080 灰盒：`docs/battle_map_1920_layout.png` + 无边界草/泥土地两版，脚本 `tools/art/make_graybox_1920.py`。
- [x] 无边界灰盒：`battle_map_1920_seamless_graybox.png`（草空地）+ `battle_map_1920_seamless_dirt_graybox.png`（泥土地，推荐），供 try2 规避“凸起平台”。
- [x] 清理过期资产：删除 96/1600 灰盒与背景、try1 失败图、`bg_1600x900.png`、`board_tiles_96.png`。
- [x] 当前背景终稿：`docs/rika-test/battle_map_1920_v3_{0,final,preview}.png`（泥土地 + 人间尺度道具）。
- [x] 样板：paladin/golem 118（1px + 2px 变体），`docs/rika-test/samples/`。
- [x] ground-only 背景 `battle_map_1920_ground_{1px,2px}64.png`；箱子/齿轮/矮墙/树拆为 `assets/sprites/props/`。
- [x] 合成预览 `docs/rika-test/props_preview_1px.png`。
- [x] 道具总表：`docs/rika-test/props_sheet_64_src.png`；本地提取脚本 `tools/art/extract_props.py`；64 props 已出。
- [ ] 树需要专门的简单树源图/手绘（Rika 按树冠结构会画成树屋）。
- [ ] 按新尺度表正式归一化：普通单位 112–120、Boss 180–220；道具正式重绘（当前为 0.5×/邻近缩放样本）。
- [ ] 单位资源按命名规范迁移：`hero_sheet.png` → `assets/sprites/units/<faction>/<unit>/...`（`chr_` / `mon_` 前缀）。
- [ ] 怪物尺寸复核：golem/hydra/dragon 是否重出 128（普通）或保留 256（Boss），按 D6 定。
- [ ] `assets/fonts/`：放 Ark Pixel 12px（OFL）+ 许可证文件。
- [ ] 新目录：`assets/sprites/props/`、`assets/sprites/ui/`、`assets/fx/`。
- [ ] `icon.svg`：换成公司徽记（A）做应用图标 `[I]`。

## C1. 地图审美返工（高优先）

- [ ] 地图重做：当前 `ground-only` / v3 地图**难看**，不是换 prompt 能解决，需要按参考板重新做一版。
- [x] 第一轮参考板：`docs/reference/map_reference_board.png` + `docs/map_reference_review.md`（4 张主参考 + 2 个付费 benchmark）。
- [x] 风格 brief：`docs/map_style_brief_hyke_eastward.md` + `docs/reference/map_style_board_hyke_eastward.png`（HYKE × 风来之国）。
- [x] A2-01 构图 + 色彩灰盒：`battle_map_1920_a2_01_gate_graybox.png`、`battle_map_1920_a2_01_color_graybox.png`（新 64 色母板，无秋色红橙）。
- [x] A2 失败复盘：`docs/map_prompt_diff_topdown_vs_a2.md`；早期 topdown 成功原因是路网/地标/纯俯视，A2 失败原因是硬矩形+高墙+3/4+低细节中心。
- [x] A2-02 彩色灰盒 + Rika 首测：`docs/battle_map_1920_a2_02_color_graybox.png` → `docs/rika-test/a2_02_a_0.png`；硬矩形/高墙/长阴影消失。
- [x] **灰盒规则改为纯灰阶区域框**：`docs/map_graybox_rule.md`；不再画草/泥/石/水材质色、纹理、小物件。
- [x] A2-02 pure 纯灰阶首测：`docs/battle_map_1920_a2_02_pure_graybox.png` → `docs/rika-test/a2_pure_a_0.png`；Rika 不再照抄灰盒颜色，方向验证通过。
- [x] A2-06 16 色锚点 + 多色相 prompt：`docs/rika-test/a2_06_raw_2752.png`；拱门/断墙/花/水池/齿轮完整，有描边美术参考（细节最多，不再主流程）。
- [x] A2-06 后处理对比：`docs/a2_06_postprocess_compare.md`；旧 finalize 最稳；新 pixelize_pro 用全局母板会把沙地变粉，补 `#EFD9A5` 后修复。
- [x] A2-07 无描边/平涂测试：9 次成功 Rika；`a2_07h bright`（07f 尺度 + 8–24px 小石/苔藓 + 提亮）是当前最平衡样本，sat 0.410 / val 0.568 / hues 7。
- [x] A2-07g 色块过大，像迷彩；A2-07i 色彩最足但边缘花丛偏多。
- [x] 07h bright 景深：轻/平滑/强三档；平滑 r=6、清晰带 16%–80%、过渡 14% 最稳，强档糊掉顶部破拱。
- [x] **无描边方案定为后续工作流**：`docs/no_outline_workflow.md`；主候选 `a2_07h_flat_1px64_bright.png`。
- [x] 运行时 DOF shader + 双层背景已接入 `battle.tscn`；先只启用 DOF，不接 BoardShade；引擎截图 `docs/rika-test/engine_dof_shade_compare.png`，DOF 顶部边缘 3.26→2.68。
- [x] 删除深色占位 Board；背景直接作为棋盘视觉，BoardView 只负责 hover/选中描边；棋盘压暗暂缓。
- [x] A2-08 墙贴棋盘外缘首测：墙框约在棋盘外 28–48px，右墙落入 RIGHT UI；对位明显改善，但画面更封闭/矩形，**待确认是否采用**。
- [x] 美术硬门槛：`tools/art/check_map_quality.py`；val>=0.52 / 色相族>=7 / 主色相<=40% / 采样色数>=17,000；不过门槛不进候选。
- [x] A2-09 居中布局首测：`a2_09c` PASS（val .573 / hues 7 / top 24% / colors 26,822）；棋盘坐标已居中，但预览脚本仍用旧 328/240/1392，且背景墙左近右远。
- [x] A2-10 对称墙 + 360 居中：`a2_10c` 比例对但偏整；`a2_10e`（不规则墙 + 4–16px 草石细节）PASS（val .574 / hues 9 / top 29% / colors 29,516）。
- [x] A2-10i/j 随机遗迹：10i 太灰 FAIL；10j PASS（sat .284 / val .554 / hues 7 / top 25% / colors 25,422），更像遗迹但偏灰、墙砖有暗缝。
- [x] A2-10k 结构化遗迹：10j 骨架 + 10e 色彩 + 石块 3–4 阶/草 4–12px/泥 8–24px；视觉最接近遗迹，但 hues 6/7 差 1（sat .417 / val .591 / top 30% / colors 25,445）。
- [x] A2-10m：补冷灰蓝石/角色密度元指令 → 过暗过灰（sat .300 / val .491），不采用。
- [x] A2-10n：大块石头体灰盒 + sunlit + 两水池/大花簇，PASS（sat .410 / val .571 / hues 8 / top 20% / colors 30,815）。
- [x] A2-10o/p 开放地景：10o 构图对但 hues 6/色数 16.8k；10p（无墙框 + 10n 色彩）PASS（sat .384 / val .588 / hues 7 / top 29% / colors 21,905），当时候选。
- [x] 去描边：`tools/art/deoutline.py`（threshold 30）接入流程；10p deoutline 版去掉石墙/拱/碎石的黑轮廓，门槛仍通过。
- [x] 07h 原背景按 360 居中叠加预览通过（`docs/rika-test/a2_07h_centered_preview.png`）；构图不调，直接采用。
- [x] 360 居中布局已接入运行时：`scripts/scenes/battle.gd` + `scripts/battle/board_view.gd` → `ORIGIN (448,242)`；`battle.tscn` 用 07h 背景 + DOF（后换 a2_12）；1:1 截图 `docs/rika-test/runtime_360_boardview.png`。
- [x] A2-12 接入运行时：灰盒空地外扩 40px、破拱上移；`battle.tscn` 换 `a2_12/bg_sharp.png` + `bg_blur.png`。
- [x] A2-12b：Rika 生成版 b1 围合、b2 6 族且碎点多；改用 `hue_shift_band.py` 对 A2-12 做青绿偏移，PASS（sat .403 / val .649 / hues 7 / top 40% / colors 33,996），**已接入运行时**。
- [x] A2-13 重跑：成功出图（hues 7）但 top hue 47% FAIL，构图仍围合；不采用，装饰改独立 sprite。
- [x] 成功配方复盘：`docs/map_success_recipe.md`（07h / A2-12 的灰盒、prompt、后处理、失败模式与复刻 checklist）。
- [x] A2-14 关卡前庭：苔石广场 + 售票亭/检票栏杆/绿幡/封条；PASS（sat .372 / val .595 / hues 7 / top 35% / colors 32,695），**选定，保留原版**。
- [x] A2-14b 关卡前庭（07h 式强无描边）：轮廓 2–3px → 1px，PASS（sat .400 / val .555 / hues 7 / top 32% / colors 24,159）；**实验，不替换原版**。
- [x] A2-15 采石场：浅砾石 + 矿架/铁轨/矿车/岩壁；首版 ochre 导致 top 60% FAIL，修正后 PASS（sat .339 / val .605 / hues 7 / top 21% / colors 36,895），**选定原版**。
- [x] A2-15b2 采石场（07h 式）：去近黑锚点 + 平色块 silhouette；色彩保留，PASS（sat .364 / val .619 / hues 7 / top 29% / colors 38,377），**实验，不替换原版**。
- [x] A2-16 菌菇湿地：根结土 + 巨根/菌簇/远角水池；首版过暗 FAIL，提亮后 PASS（sat .390 / val .563 / hues 7 / top 35% / colors 40,835），**选定原版**。
- [x] A2-16b2 菌菇（07h 式）：轮廓干净但色彩被压掉（sat .370 / val .477 / hues 5）→ FAIL。
- [x] A2-16b3 菌菇：补紫/品红/青菌簇 + 放大水池、分两次提亮；PASS（sat .380 / val .564 / hues 7 / top 30% / colors 43,365），**实验，不替换原版**。
- [x] 浅层三地形对比图：`docs/rika-test/shallow_terrains_v4.png`（选定原版）；v1–v3 为历史/实验。
- [ ] 若 A2-08/A2-09/A2-10 都不采用：回到 ground-only 背景 + 独立墙/遗迹 props；不要移动棋盘或改 128 格。
- [ ] A2-07j（可选）：07h bright 减少边缘花量/再压一点棋盘对比，做最终候选。
- [ ] A2-06 精修：保留为有描边美术参考，不再作为后续工作流。
- [ ] 后处理切换：母板补 `#EFD9A5`，用 A2-06 / A2-05 / topdown_map_0 三张回归后再考虑新管线默认。
- [ ] 构图：棋盘居中；中心低对比而非空；边缘用植被/遗迹/地形分层，避免“一大块平泥地 + 零散草”。
- [ ] 地表：泥/草/石过渡自然，增加小径、苔藓、裂缝、水洼、碎石等低矮细节，但不遮格。
- [ ] 色感：统一 48–64 色盘；暖左上光 + 冷阴影；提高环境层次，避免脏灰/荧光绿。
- [ ] 像素：1px @1920；清理 AI 噪点/软边；地面纹理不要和棋盘格打架。
- [ ] 生成/筛选：至少 3 张候选，按参考板对比，选 1 张再精修；不要直接拿第一张当终稿。
- [ ] 验收：角色/道具放上去不抢戏；中心可读；边缘有景深；UI 区不空也不脏。
- [ ] 现有 `battle_map_1920_ground_*`、`battle_map_1920_v3_*` 标记为 experimental，不再作为最终背景。

## D. 配置与仓库卫生 `[T]`

- [x] `.gitignore`：加 `docs/_local/`（已加；`docs/rika-test/*_frames/` 待批量迁移时再加）。
- [ ] `.gitignore`：`docs/art/` 的评审图入库策略（只留终稿对比图）。
- [ ] `.gitattributes`：确认新目录 png 仍走 LFS（已有通配，无需改）。
- [ ] `export_presets.cfg`（不入库）：导出窗口默认 1920×1080。

## E. 数据与清单 `[T]`

- [x] `assets/palette.gpl`（母板 64 色）+ `assets/palette_layers.json`（浅/中/深子集）：底层色板 + 黄铜 + 公司绿；详见 `docs/palette_layers.md`。
- [ ] `assets/manifest.json`：7 条现有资产 + `bbox/pivot/actions/source/validation`。
- [ ] `data/characters.json` / `data/monsters.json`：`icon` 字段填路径（现在全空）。
- [ ] `data/characters.json`：`class/race/rarity` 先有值，否则立绘/图标无法排优先级。
- [ ] `docs/art_log.csv`：表头 `date,unit,action,gen_id,credits,seconds,validate,promote`。

## F. 工具 `[T]`

- [x] `tools/art/finalize_map.py`：BOX 缩放 + 限色 + 强边缘压暗 + NEAREST 整数放大，解决背景边缘发糊。
- [x] PerfectPixel 评估：`docs/perfectpixel_evaluation.md`。能清理网格畸变/噪声，自动检测 AI 网格 ≈4px；不能做 1px。
- [x] PerfectPixel CLI 接入：`tools/art/perfect_pixel_tool.py`；A2-14 实测 2px/4px 对比（`docs/rika-test/perfectpixel_a2_14_compare.png`），正式 1px 管线不接入。
- [x] 960 垂直切片：64 格 / 180 UI 栏 / 960 viewport + 2× NEAREST；64px 画布单位（内容 52 / Boss 88，24/32 色，清孤立点）已重导出；`docs/native_960_slice.md`。
- [x] **正式运行时定为 960**（2026-12-07）：`project.godot` viewport 960×540 + 窗口 1920、`stretch=viewport/keep`；`scenes/main.tscn` → `battle_960.tscn`；1920 场景降为历史对照。自检 `scenes/dev/runtime_probe.tscn`（render 960×540）；`docs/native_960_slice.md §9`。
- [x] 正式场景角色切到 **units64 新 64 批次**（knight / ranger / mage）；旧 `hero_sheet2_64`、`paladin_64` 废弃。
- [x] 正式场景 `anim_mode=true`（knight/ranger/mage 动画）；怪物改用**原始** `monster_*.png`（128/256，不降采样）。
- [x] 怪物原始资产 + Boss 占位：龙 2×2（碰撞）/ 九头蛇 2×2 / 魔像 1×1；**拍板碰撞 2×2、贴图 1:1 溢出**；`BattleSim.can_occupy` 占位碰撞、`BattleSim.bounds` 边界、占位感知距离/脚底锚点/阴影；`battle_960_boss.tscn` 演示；单测 `test_battle.gd`。
- [x] Boss HUD 面板：棋盘下方、备战席上方按行显示存活 Boss 的名字 / 状态 / 血条 / `hp/max_hp`，仅 footprint ≥2；截图 `battle_960_boss_2x.png`。
- [x] Boss 占位引擎验证（Godot 4.7.2）：单测 17/17；截图 `docs/rika-test/battle_960_boss_native.png` / `_2x.png`；`battle_960.tscn` 连续 8 帧无报错。
- [x] 攻击射程/移动按占位矩形计算；`show_footprints` 占位框 + `pause_sim` 静止演示。
- [x] 地图 960 切片 4 张：a2_12b / a2_14 / a2_15 / a2_16；**固定管线 raw→PerfectPixel median→pad 480×270→64色→2×**（`make_map_960.py`）；a2_12b 追加 hue 145–180 +30；blur LANCZOS。场景 `battle_960_a2_12b/15/16`，四联 `maps_960_contact.png`。
- [x] 攻速→动画速度：`AnimTiming` + `UnitView`/`battle_960 anim_mode` 设置 `speed_scale = clamp(clip/interval, 0.5, 2.5)`，idle 重置 1.0；演示 `battle_960_speed.tscn`（1.5s→1.00×、1.0s→1.50×）；`docs/anim_speed.md`。
- [x] `atk_speed`/`atk_cd` 改 float（`atk_cd += atk_speed` 保留小数）；装备 +30% 实时演示 `battle_960_equip.tscn`（1.50s→1.15s，speed 1.00→1.30）。
- [x] Rika 直出 64 角色测试：image-to-image 成功（1 积分），128/2px=64 art；形状/细节更好但 54 色/33% 孤立，24 色清理后 16 色；已放到 960 棋盘确认（`battle_960_rika.tscn`），高度一致、略窄；`docs/rika_unit64_test.md`。
- [x] 用户 Rika 骑士 64 上棋盘：native 内容 33×35 偏小；fit 52 高度合适、略宽；对比 `knight64_board_compare.png`；场景 `battle_960_knight_fit.tscn`。
- [x] Rika 128 两接入方式四角色对比：画满→块级2× 稳定 52–54 高 / 15–19 色 / 1px art（`*_fill_64.png`）；小体型 prompt 不可靠（128 内容 63–97，64 后 27–48、2px art 更块）。对比 `docs/rika-test/rika128_batch/compare_128_modes.png`；脚本 `tools/art/compare_128_modes.py`、`tools/rika/batch_compare.py`。
- [x] Rika API vs 网页端 64：API `--size 64` 实际 `output_params.pixel_size=128`（2×2 仅 79–84%），128→64 压缩会碎，**停止用 API 压缩**；网页端 角色→像素尺寸 64 输出真 64。网页法师内容 23×33 → fit 52，场景 `battle_960_mage.tscn`；90% 约束仅到 37 高（`battle_960_mage2.tscn`）。**Rika 128 本质 2px art**：128 小体型 1:1 = ~26 art 高（太块）；改为“128 画满 → 块级精确 2× 降采样”得 64 画布 23×54 / 1px art / 无放大（`battle_960_magefill.tscn`、`rika_mage_fill_vs_all.png`）。
- [x] 道具一致性分析：`docs/prop_pipeline_analysis.md`。推荐“道具总表 + 纯色背景 + 网格拆分”，FrameRonin 做色度键/拆分，不做语义分割。
- [x] 64/960 示意图：`docs/rika-test/mock_64_960_{native,2x}.png`、`mock_64_vs_128_crop.png`，脚本 `tools/art/make_mock_64_960.py`。
- [x] `docs/art_scale_guide.md`：道具/角色/Boss 尺度表、棋盘外扩规则、视觉层级与 prompt 尺度词。
- [x] `tools/pixart/pixelize_pro.py`：probe 网格/缩放检测 + prop 去背/defringe/median/硬 alpha/tidy/1px 外轮廓/项目色板 remap。
- [x] `tools/art/extract_props_1px.py` + `assets/sprites/props/1px/` v2：crate 44×58 / gear 33×34 / wall 110×66 / tree 248×260，二值 alpha semi=0；材质子色板 `assets/palette_prop_*.gpl`。
- [~] 阶段 3：`pixelize_pro map` 已做 A2-01 对比试验；`finalize_map.py`/GUI 尚未接入。A2 首测构图失败（硬阴影/硬矩形泥地），后处理无法修复。
- [ ] `tools/art/validate_assets.py`：尺寸/色数/半透明/纯黑纯白/**2px 网格**/命名/manifest/包围盒。
- [ ] `tools/art/promote.py`：校验通过 → 复制到 `assets/` → 写 manifest。
- [ ] `tools/art/gen_unit.py`：一条命令生成→校验→晋升→建 SpriteFrames。
- [ ] `tools/rika/generate_sprite_frames.gd`：读 manifest；输出到 `assets/`；按 A/B/C 档建动画。
- [ ] `tools/rika/rika_client.py`：`--out` 默认 `docs/_local`；`--record` 写 `art_log.csv`。
- [ ] `tools/art/make_battle_map_layouts.py`：5 变体 → 保留 128@1920 单套（其余归档）。
- [ ] `tools/art/make_art_review_v1.py`：参数化分辨率/选定徽记，便于重出。

## G. 文档 `[H][I]`

- [x] `AGENTS.md`：分辨率/地砖两行改为 1920×1080 / 128。
- [x] `docs/art_style_guide.md`：重写到 150 行（v0.3；1920×1080/128、三档、内容高度带、色板、可校验项）。
- [x] `docs/battle_map_spec.md`：重写为单布局（128@1920），删 5 变体与 1600 讨论。
- [ ] `docs/像素自走棋美术参考/像素自走棋美术表现方案.md`：降级为可读性 checklist。
- [ ] `docs/art_tileset_pipeline.md`：定稿（AI 材质裁切 + Tilesetter/SpriteLab + Aseprite 修缝）。
- [x] `docs/map_generation_workflow.md`：重写为 C 方案单布局（1920×1080 / 128），旧 1600 流程标为参考。
- [ ] `docs/像素风格参考/像素美术风格参考.md`：换成「公会朋克」参考板（8–12 张）。
- [ ] `docs/schedule.md`：P2B/P3A 动画口径改为三档（732 帧），与美术预算一致。
- [ ] 飞书「工作日志」：每次 commit + push 后按日期追加。

## H. 流程 `[T]`

- [ ] Rika 预算按 ~1050 积分规划（当前 614；1920 try1/try2/v3 共消耗 10）。
- [ ] 外包风格锁定包：参考板 + 色板 + 3 张样图 + 5 张拒样 + 命名/导出 preset。
- [ ] 审核节奏：每 3 个单位做一次 64px 剪影 + 10 秒静音可读性测试。
- [ ] 双设备：切机前 `commit + push`；不在两端同时开 MCP 改同一场景。

## I. 已知问题（2026-12-03 复盘）

> 不改变已定方向，只记录需要拍板/修复的点；按优先级排列。

### P0 规范与成品冲突

- [x] **遗迹是否允许烘焙** → 2026-12-03 决定：**允许烘焙**（拱门/断墙/水池/碎石/树冠可进背景；独立 props 只用于需要 y-sort/交互/复用的物件）。D3 / `battle_map_spec` §3.2 已同步。
- [x] **最终背景已拍板** → 2026-12-04：运行时 = **a2_12b**（hues 7 PASS）；a2_12 为上一版；07h 为备选。
- [ ] **尺寸规范冲突**：D6 写普通单位内容高 96–112；`AGENTS.md` / `workflow_current` 写 112–120。D6.1 实测 93/81/77/126/169，均未归一化。
- [x] **地砖规范过期** → 2026-12-03 已改：D3 / `battle_map_spec` §3–§4 改为「背景直用 + BoardView 覆盖层」；`board_tiles_128.png` / `board_tileset.tres` 标 legacy（见 `assets/sprites/maps/placeholder/README.md`）。

### P0 运行时与验收

- [x] **07h 非 448 布局生成** → A2-12 已按 448 布局生成并接入；07h 仅留备选。
- [ ] **棋盘可放置区不可见**：运行时无格线/边界，仅 hover/选中；新玩家可读性未验证。
- [ ] **预览与运行时不一致**：`make_preview_1920.py` 仍加 34 alpha 压暗 + 黄格线；运行时均无，评审会误判。
- [ ] **质量门槛指标失真**：`colors` 对 480×270 BICUBIC 重采样统计，64 色平涂图报 18,832–21,895；测的是边缘密度，不是色板/细节。
- [ ] **`deoutline` 副作用**：旧版 10p 从 64 色变 85 色；新版只对 1px 线有效，2–3px 烘焙轮廓仍保留（见 `no_outline_workflow §2.6`）。继续加强会吃窗洞/阴影。
- [x] **道具轮廓源头** → 2026-12-04：07h 式强 prompt + 去近黑锚点可把 2–3px 压到 1px；A2-15b2 / A2-16b3 已验证；关卡前庭保留原版。
- [ ] **1px 未验证**：Rika 2752×1536 → 1920×1080 非整数缩放；无网格检测。

### P1 玩法接入

- [ ] `battle.gd` 仍是硬编码 5 单位 demo + 2s 自动重开；未接 DataLoader/阵容。
- [ ] `main.tscn` 只有 Label，`prepare` / `meta` 只有骨架；battle 无正常入口。
- [ ] `BoardView` 点击只 print；`set_blocked()` 无调用；无上阵/交换/禁用格。
- [x] `BattleSim` 寻路：BFS（8 方向、footprint、8×4）+ 8 方向贪心回退；2×2 可绕行；3×3 在 4 行棋盘遇到 row 1 blocker 仍无解（几何），见 `docs/pathfinding.md`。
- [ ] BENCH / 商店 / 左右 UI 只有坐标，无节点/脚本。

### P2 残留与工具

- [ ] `map_layer_test` Board 已到 448，但占位背景石台仍烘焙在 328（差 120px）。
- [ ] placeholder tileset / v3 / ground / props 未标 experimental；C1 的 fallback 条目与现状矛盾。
- [ ] 资产管线工具（manifest / validate_assets / promote / gen_unit / SpriteFrames / art_log）未建。

---

## 先别做（避免返工）

- 不要重写 LFS 历史（S12，等量产前再评估）。
- Boss 2×2 占位逻辑已在 2026-12-07 实现（`footprint` + 矩形距离 + 占位碰撞）；绕路寻路（BFS + 8 方向）也已实现；3×3 的 4 行棋盘死角待 Boss 规则（推挤/加高/改 2×2），见 `docs/pathfinding.md`。
- 不要现在给 76 个单位铺动画（等 S5 黄金路径跑通）。
- 不要在分辨率未定时重画任何 96 资产。

---

*2026-12-02 建立。*

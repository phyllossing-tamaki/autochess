# 美术决策记录（Art Decision Log）

> 状态：**进行中**。每条决策定稿后写死，后续文档以此为准。
> 评审图：`docs/battle_board_128_1920_mock.png`、`docs/battle_board_128_compare.png`、
> `docs/art/company_identity_v1.png`、`docs/art/company_fade_v1.png`
> 生成脚本：`tools/art/make_art_review_v1.py`

---

## D1 棋盘尺寸 — 已定：8×4×128 @ 1920×1080

- 逻辑分辨率：**1920×1080**（已确认；1080p 下 1:1，4K 下 2×）。
- 布局：TOP `24,24 1872×96`；LEFT `24,144 360×912`；BOARD `448,242 1024×512`；
  BENCH `448,876 1024×180`；RIGHT `1536,144 360×912`。
- 地砖 **128 原生 1:1**，角色 **128 画布 1:1**；Boss 256。
- 已落地（2026-12-02）：
  - `project.godot` → 1920×1080；`battle.gd`/`map_layer_test.gd` → `CELL 128`、`ORIGIN (328,242)`（当时）；
  - `battle.tscn`/`map_layer_test.tscn` → Board 位置与 `bg_1920x1080.png`；
  - `board_tileset.tres` + `board_tiles_128.png`（4 变体，占位）；
  - 怪物脚底对齐改为**内容包围盒**（`get_used_rect()`），`feet_y 211/183/101` 已删除。
- 2026-12-03：左右 UI 改为各 360，棋盘/备战席居中到 `448,242 / 448,876`；a2_12 背景 + DOF 接入运行时（07h 为上一版）。

## D2 商店 — 已定：separate（独立面板）

背景不预留商店条；商店为可开关面板，放在 RIGHT 区域或全屏覆盖层。

## D3 背景做法 — 已定：背景直用 + BoardView 覆盖层（原 C 方案由 D9 取代）

- **背景图直接作为棋盘视觉**：不铺 TileMap、不烘焙格子；`BoardView` 只负责 hover/选中/不可放置描边与 `cell_clicked`。
- **AI 图负责地表/氛围**，约束：
  1. prompt 明确 `no raised platform / no slab seams / no grid lines / continuous ground`；
  2. 量化到项目色板（48–64 色），禁止平滑径向渐变，光用像素化加色贴图；
  3. 允许 2px 网格（远景），棋盘区不做 1px tile 层。
- **允许烘焙**：拱门、断墙、水池、碎石、树冠都可以进背景（2026-12-03 决定）。
  独立 props 只用于需要 y-sort、交互、复用或风摆的物件；接触阴影仍单独一层。
- **tileset 已标 legacy**：`board_tiles_128.png` / `board_tileset.tres` 只服务 `map_layer_test`，
  正式战斗不使用；见 `assets/sprites/maps/placeholder/README.md`。

### D3.1 AI 地图裁切 → tileset（legacy，仅在需要随机地图时启用）

1. 从 AI 地图里裁**尽量干净、无透视**的一块材质（128 或 64 的整数倍）。
2. offset-wrap 检查：四边平移半张图，接缝必须在 1–2px 内可修。
3. 量化到 `palette.gpl`，补 1px 噪声/苔藓，修接缝。
4. 用 Tilesetter / SpriteLab 生成 **15 片 corner autotile**，导 Godot TileSet。
5. 预算：每种地形约 2–4 小时；9 张图约需 6–9 种地形。
   > 当前正式战斗是“背景直用”，本流程不再执行；仅当改做程序化/随机地图时再启用。

## D4 动作预算 — 已定：三档

| 档 | 谁 | 动画集 | 帧 |
|---|---|---|---:|
| A | 3 Boss + 8 主力 | idle / walk / attack / cast / die | 32/单位 |
| B | 其余英雄 27 | idle / attack（hit 用 shader，cast 复用 attack + VFX） | 8/单位 |
| C | 41 怪物 | 2 帧 idle + 2 帧 attack（+ 闪白/溶解） | 4/单位 |

合计约 109 套 / 732 帧（全量为 456 套 / 4560 帧）。
注意：Rika 按“套”计费（6–8 积分），档位省的是**套数**与**人工返修**，不是帧数。

## D5 世界观 — 已定：西幻地城 + 垄断出入口的公司

- 地城是**西幻原生、神秘、未知、驱动探索**（《来自深渊》式的深渊），**不是公司建造的**。
- 公司垄断的是**地城出入口**（关卡、票务、通行证、编号、收税、保险），不是地城内部。
- 公司名：**迷宫探索有限公司** / `MAZE EXPLORATION CO., LTD.`
- 语气：**表面服务冒险者，实际垄断牟利**——服务话术客气，细则冷硬（收益七成归公司、死亡不退、独占勘探权）。
- 已确认细节（2026-12-02）：抽成 **七成**；分公司编号 **第 07 号**；票价为**金币**（单次 12 / 月票 30）。
- 主识别：**圆形公章**（弧排公司名 + 五角星 + 第 07 号），印泥红 `#A8322A`；
  品牌色深绿 `#2F5D4A`（制服/布幡）+ 黄铜 `#C08A4A`（牌匾/机关）。
- 徽记只跟着**人、货、门**走：
  - 浅层 1–3：关卡、售票、告示、入场券、封条、铜牌、布幡——“强”。
  - 中层 4–6：锈牌、废弃营地、旧编号——“弱”。
  - 深层 7+：**无公司痕迹**，只有地城本身与前人的遗物。
- 评审图：`docs/art/company_identity_v2.png`、`docs/art/company_fade_v2.png`
  （`v1` 的黄铜徽记系列作废，仅留档）。

## D6 单位尺寸与足迹 — 已定（待实现）

- 普通单位：128 画布，**内容高 96–112px**，脚底 y=120。
- Boss：256 画布，内容高 160–200px，脚底 y=240。
- 逻辑足迹：先按 **1 格**实现，`BattleUnit` 预留 `footprint` 字段，后续再开 2×2。

### D6.1 实测内容高度（当前素材不合规）

| 素材 | 画布 | 内容包围盒 | 内容高 |
|---|---|---:|---:|
| paladin frame_00 | 128 | 80×93 | 93 |
| hero_sheet 帧 0 | 128 | 50×81 | 81 |
| monster_golem | 128 | 75×77 | 77 |
| monster_hydra | 256 | 119×126 | 126 |
| monster_stone_dragon | 256 | 195×169 | 169 |

结论：同屏比例不可控（golem 只有 paladin 的 0.83 倍高），必须导出时归一化并写入 manifest。

## D7 资产管线 — 已定（待实现）

- 目录/命名/manifest/palette 契约（见 S2）。
- 校验器：画布尺寸、色数、半透明边缘、纯黑纯白、**2px 网格检测**、命名、manifest、内容包围盒。
- 过程图与运行时资产分离：`docs/_local/` 不入库，`docs/review/` 只放评审图。
- 积分账本：`docs/art_log.csv`（gen_id / 积分 / 耗时 / 校验结果）。

---

## D8 地图渲染风格 — 已定：无描边/平涂 + 平滑景深

- 背景采用**无描边、平涂色块**：不画 1px 轮廓线；深色只做平面阴影块/裂缝。
- 每个材质 3–4 阶平涂；无渐变/软阴影/抗锯齿；细节簇 8–24px，避免大块迷彩/马赛克。
- 色板：64 色；色相约 7 族、主色相 ~30%、sat ~0.41、val ~0.57（deoutline 后实际唯一色会多于 64，A2-12 为 368）。
- 当前运行时：`assets/sprites/maps/a2_12/`（hues 6/12，未过门槛）。
- 门槛通过候选：`docs/rika-test/a2_12b_hue30.png`（A2-12 + 青绿色相偏移，hues 7 PASS）；07h、10p 留作备选。
- 景深：平滑档 `r=6`、清晰带 `16%–80%`、过渡 `14%`；运行时预烘焙 sharp/blur + shader。
- 运行时先只启用 DOF，**棋盘压暗暂缓**；BoardShade 参数保留为备选。
- 美术硬门槛：`val >= 0.52`、色相族 `>= 7`、主色相 `<= 40%`、采样色数 `>= 17,000`；用 `tools/art/check_map_quality.py` 检查，不过门槛不进候选。
- 单位/道具保留自身轮廓；只要求**背景**无描边。
- 正式规格：`docs/no_outline_workflow.md`。

## D9 棋盘视觉/交互 — 已定：背景直用 + BoardView 覆盖层

- 删除深色占位 TileMap，背景图直接作为棋盘视觉。
- `BoardView`（Node2D）只负责：
  - 8×4 / 128 / ORIGIN `448,242`；
  - 鼠标 hover 1–2px 描边；
  - 选中/不可放置高亮；
  - `cell_clicked` 信号。
- 不画 tile 图片，不做永久网格；格子数据用数组/字典。
- 背景不烘焙围墙/石墙边框；墙、遗迹、树用独立 sprite，按 BoardView 边界摆放，避免被误读成棋盘边界。
- 未来如需地形/寻路，再加透明数据层；视觉仍由背景 + BoardView 负责。

## 待确认

1. ~~主分辨率~~ → **已定 1920×1080**。
2. ~~徽记~~ → **已定公章**（`company_identity_v2.png`）。
3. ~~公司名~~ → **已定「迷宫探索有限公司」**。

## 下一批（不阻塞）

- 运行时棋盘层 `board_view.gd`（从 `battle.gd` 抽出）。
- 单位阴影/血条/星级/状态图标（`UnitView` 缺口）。
- `palette.gpl` + `manifest.json` + `validate_assets.py`。

---

*2026-12-02 建立。*

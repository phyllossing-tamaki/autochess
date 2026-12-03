# Rika AI 像素生成接入（V2-only）

> 官方文档：https://rika-ai.com/zh/api/
> 密钥：仓库根 `.env` 的 `RIKA_API_KEY`（`.env` 已 gitignore，不要提交）。
> 当前余额：**718 积分**（测试前 829，共消耗 111）。
> **动画统一用 V2**；V1 已停用，旧素材在 `docs/rika-v1-archive/`。

## 已验证（V2）

| 动作 | gen_id | 帧数 | 结论 |
|---|---|---|---|
| idle | `345a4269-3f5c-48b5-a0ad-4912196253e7` | 16 | 稳定，轻微呼吸 |
| walk | `da5fb1f9-d64c-429f-8c9a-c708d0b6ace7` | 16 | 比 V1 好，腿部有交替；仍可手修 |
| attack | `57aa2b40-da75-4eea-b42c-fee34ea8bc05` | 16 | 干净突刺，无白色圆弧伪影 |
| hit | `d1ae96fa-7998-420e-a63d-28391b1696b1` | 16 | 后仰/举盾/回位，干净 |
| die | `d7239ae5-c730-433b-a7e8-6abce3fab646` | 16 | 后仰→跪地→倒下 |

对照表：`docs/rika-test/paladin_v2_contact_sheet.jpg`
预览：`docs/rika-test/paladin_{idle,walk,attack,hit,die}_v2_preview.gif`

### V2 稳定配方（重要）

V2 直接用透明背景容易出白色伪影/重复头。实测稳定配方：

1. 起始图合成到**纯色背景**（`#384354`）：
   ```bash
   python tools/rika/make_flat_bg.py docs/rika-test/paladin_0.png docs/rika-test/paladin_flat.png --color 384354
   ```
2. 起始 + 结尾都给同一张 guard pose（die 除外）。
3. `--no-expand`、`--colors 32`、`--frames 16`。
4. 生成后再 `--cutout` 去背景、`--split` 拆帧。

这样 5 套动作都干净；`ai_expand` 开启 + 透明背景是伪影的主要来源。

## 地图 / 道具确认（2026-12-01）

| 接口 | 结果 | 结论 |
|---|---|---|
| `/generate-map`（横板） | ✅ 成功，2 积分，59s | 输出 **2730×1536 整张横板地图**；输入需要灰盒结构图；不是 tileset/autotile，不能直接拆 96px 地砖 |
| `/generate-map`（俯视） | ✅ 成功，2 积分，51s | 给俯视灰盒 + `bg_style=Flat` + 强俯视 prompt，输出 **2048×2048 俯视地图**；结构图里的十字路/四个遗迹/水池/树丛都跟上了；仍不是 tileset |
| `/generate-map`（战斗灰盒 + 风格参考） | ✅ 成功，2 积分，76s | 输出 2048×2048 俯视概念图，**忽略 1600×900 的 UI 分区**；风格参考压过结构图 |
| `/generate-map`（战斗灰盒，无风格参考） | ✅ 成功，2 积分，79s | 输出 2730×1536，**尊重 1600×900 布局**：左侧棋盘石台、右侧/顶部/底部暗色留白；棋盘没有 8×4 网格（正常，由 Godot TileMap 叠） |
| `/generate-map`（128 separate @1600 新灰盒） | ✅ 成功，2 积分，56s | 输出 **2730×1536**；中央石台与 8×4 棋盘矩形基本对位，四周 UI 区压暗；石台内草/苔藓/红植偏多，需 clean prompt 或 TileMap 覆盖 |
| `/generate-map`（128 @1600 纯背景版） | ✅ 成功，2 积分，51s | 输出 **2730×1536**；无 UI 压暗、无网格；平台内有苔藓/小石块/草/泥，无柱子/大石/树 |
| `/generate-map`（128 @1600 平地石板版） | ✅ 成功，2 积分，57s | 输出 **2730×1536**；8×4 块 128px 石板，1 块 1 格；平地无凸起/无侧面；柱子都在战斗区外 |
| `/generate-map`（128 @1600 平地软地形版） | ✅ 成功，2 积分，187s | 输出 **2730×1536**；草地/泥地平地，无石板、无网格；矮墙在战斗区外；首次超时失败，重试成功 |
| `/generate-map`（128 @1600 复杂石板版） | ✅ 成功，2 积分，69s | 输出 **2730×1536**；8×4 石板 + 遗迹墙/拱门/藤蔓/蕨类/红植/碎石，复杂度接近参考图；战斗区平地，柱子都在区外 |
| `/generate-map`（128 @1600 复杂石板·无 UI 版） | ✅ 成功，2 积分，65s | 输出 **2730×1536**；无 UI 压暗/无暗带；8×4 石板 + 密集遗迹/拱门/藤蔓/蕨类；战斗区平地 |
| `/generate-map`（128 @1600 复杂软地形版） | ✅ 成功，2 积分，55s | 输出 **2730×1536**；草地/泥地无网格 + 密集遗迹/拱门/藤蔓/蕨类/红植；复杂度接近参考图 |
| `/generate-map`（1920 try1 软地形灰盒） | ⚠️ 成功，2 积分，65s | **被读成凸起石台**：有厚边、侧面、外围挡墙；已清理 |
| `/generate-map`（1920 try2 无边界泥土地） | ✅ 成功，2 积分，54s | 正交俯视、平地泥土地、无平台/边框/侧面；**当前推荐** |
| `/generate-map`（1920 try2 无边界草地） | ✅ 成功，2 积分，110s | 平地草地、无平台；中心偏空、整体偏亮 |
| `/generate-map`（1920 v3 泥土地 + 尺度约束） | ✅ 成功，2 积分，63s | 平地泥土地、无平台；齿轮/木箱/矮墙按人间尺度（历史） |
| `/generate-map`（A2-02 中性灰盒） | ✅ 成功，2 积分，46–59s | 输出 2752×1536；硬矩形/高墙/长阴影消失；A 版选中，中心仍偏大 |
| `/generate-map`（A2-02 pure 纯灰阶） | ✅ 成功，2 积分，47s | 输出 2752×1536；不再照抄灰盒颜色；门/矮墙/水池/树成立 |
| `/generate-map`（A2-06 16 色锚点） | ✅ 成功，2 积分，58s | 输出 2752×1536；拱门/断墙/花/水池/齿轮完整，**当前美术最强**；中心沙地偏亮 |
| `/generate-item` | ❌ 连续 3 次 `failed / error` | 无参考图、带参考图、64/128 都失败；积分已退回；当前无法确认可用 |

测试文件（当前 1920 流程）：

- 布局标注：`docs/battle_map_1920_layout.png`
- 灰盒（推荐）：`docs/battle_map_1920_seamless_dirt_graybox.png`
- 灰盒（草地）：`docs/battle_map_1920_seamless_graybox.png`
- try2 泥土地原图：`docs/rika-test/battle_map_1920_try2_dirt_0.png`
- try2 泥土地终稿：`docs/rika-test/battle_map_1920_try2_dirt_final.png`
- try2 泥土地预览：`docs/rika-test/battle_map_1920_try2_dirt_preview.png`
- try2 草地原图/终稿/预览：`docs/rika-test/battle_map_1920_try2_grass_{0,final,preview}.png`
- **v3 原图/终稿/预览**：`docs/rika-test/battle_map_1920_v3_{0,final,preview}.png`
- v3 轻描边/无描边：`battle_map_1920_v3_final_soft.png` / `battle_map_1920_v3_final_no_outline.png`
- v3 1px：`battle_map_1920_v3_final_1px48.png` / `..._1px64.png` / `..._preview_1px64.png`
- 1px vs 2px：`docs/rika-test/v3_1px_vs_2px.png`
- DOF 对比：`docs/rika-test/dof_compare.png`；推荐预览：`battle_map_1920_v3_preview_dof_smooth.png`（1px/64 + 平滑 DOF）
- 尺度对比：`docs/rika-test/scale_compare_try2_vs_v3.png`
- 118 样板：`docs/rika-test/samples/paladin_118_{1px,2px}.png` / `golem_118_{1px,2px}.png`
- ground-only 背景：`docs/rika-test/battle_map_1920_ground_{1px,2px}64.png`
- 独立 props：`assets/sprites/props/{crate,gear,low_wall,tree}.png`
- 合成预览：`docs/rika-test/props_preview_1px.png`
- 道具总表：`docs/rika-test/props_sheet_64_src.png`；64 props：`assets/sprites/props/64/`
- 64/960 预览：`docs/rika-test/mock_64_960_2x.png`
- 边缘对比：`docs/rika-test/v3_edge_compare.png`
- 去模糊：`python tools/art/finalize_map.py in.png out.png --colors 32 --outline 40`
- 预览：`python tools/art/make_preview_1920.py`
- 道具参考图：`docs/rika-test/item_ref_potion.png`

**地图集/道具集判断**：

- “地图集”= tileset/autotile：**不支持**。`/generate-map` 是一整张场景，没有 tile size、seamless、15/47 片等参数；地砖仍走 `docs/art_tileset_pipeline.md`。
- “地图集”= 多张地图：可以多次调用，每张都要结构图；一致性靠 prompt + style reference + domain_color。
- “道具集”= 图集/sheet：**不支持一次出图集**。`/generate-item` 文档定义为单个道具（1 积分/个），没有 count/grid 参数；即使恢复，也只能多次生成后人工拼图集。

## 接口

基础地址：`https://api.rika-ai.com/v1/api`
请求头：`X-API-Key: <RIKA_API_KEY>`、`Content-Type: application/json`

| 接口 | 作用 | 积分 |
|---|---|---:|
| `GET /credits` | 查余额 | 0 |
| `POST /generate-v2` | 动画（16–32 帧，长边 256 为 8） | 6–8 |
| `POST /generate-character` | 像素角色 | 1 |
| `POST /generate-item` | 像素道具 | 1 |
| `POST /generate-map` | 横板像素地图（必须给结构图） | 2 |
| `GET /jobs/{gen_id}` | 轮询状态 / 取结果 | 0 |

> `/generate`（V1）保留在 API 里，但本项目不再使用。

## 客户端

```bash
python tools/rika/rika_client.py credits

# 角色
python tools/rika/rika_client.py character \
  --prompt "chibi paladin in cream and teal armor, side view, strong silhouette" \
  --size 128 --style Retro --color "#FFF2D8" "#7FE3C4" \
  --cutout --out docs/rika-test --prefix paladin

# V2 动画（推荐：flat 起始图 + 结尾图 + no-expand + 32 色）
python tools/rika/rika_client.py animate \
  --start docs/rika-test/paladin_flat.png \
  --end docs/rika-test/paladin_flat.png \
  --prompt "fixed side view, spear thrust: windup, step forward, clean thrust, recover to guard; no circular smear" \
  --size 128x128 --frames 16 --colors 32 --no-expand \
  --cutout --split --out docs/rika-test --prefix paladin_attack
```

V2 输出 16 帧实测为 **6×3**（18 格，2 空格）；`--split` 会按 `--frames` 自动裁掉空帧。

## Godot：自动生成 SpriteFrames + 场景

- `tools/rika/generate_sprite_frames.gd`：EditorScript。
- `tools/rika/sprite_frames_builder.gd`：扫描/解析/生成逻辑。
- `tools/rika/test_builder.gd`：headless 验证。

### 用法

1. 新 PNG 先让 Godot 导入：
   ```bash
   godot --headless --path . --import
   ```
2. 在 Script 编辑器打开 `generate_sprite_frames.gd`，Run（Ctrl+Shift+X）。
3. 或 headless 验证：
   ```bash
   godot --headless --path . -s tools/rika/test_builder.gd
   ```

目录命名：

```
paladin_idle_v2_frames/
paladin_walk_v2_frames/
paladin_attack_v2_frames/
paladin_hit_v2_frames/
paladin_die_v2_frames/
```

输出（过程目录，验证后再晋升）：

```
docs/rika-test/generated/paladin_sprite_frames.tres
docs/rika-test/generated/paladin_view.tscn
```

paladin 已晋升为运行时资产：

```
assets/sprites/units/paladin/{idle,walk,attack,hit,die}/frame_00..15.png
assets/sprites/units/paladin/paladin_sprite_frames.tres
assets/sprites/units/paladin/paladin_view.tscn
```

- 5 个动作，各 16 帧。
- 每动作 FPS：idle 12 / walk 16 / attack 20 / cast 20 / hit 24 / die 12。
- idle/walk 循环；attack/cast/hit/die 不循环。
- `offset.y = -64`，`texture_filter = Nearest`，`autoplay = idle`。

无头测试输出：

```
animations=["attack", "die", "hit", "idle", "walk"]
offset=(0.0, -64.0) fps=12.0
PASS
```

> Godot 4.7 headless 退出时可能打印 RID/ObjectDB leak 警告，这是纹理缓存清理提示，不影响 PASS；编辑器运行不会有。

## 接入 UnitView

`scenes/battle/unit_view.tscn` 已把 `assets/sprites/units/paladin/paladin_view.tscn` 作为可视化子场景。

- `UnitView.bind(unit)` 初始化。
- 每 tick 调 `sync_from_unit(unit)`。
- 动画名由 `SpriteFrames` 决定：idle / walk / attack / cast / hit / die。
- 掉血播 hit；`attack_seq`/`move_seq`/`cast_seq` 变化触发对应动画；死亡播 die。
- 没有 cast 动画时回退到 attack。
- `Hud`（`scripts/battle/unit_hud.gd`）画脚下阴影、血条、星级、状态图标；`battle.gd` 不再给 UnitView 画第二层阴影。

调试动画切换：把 `unit_view.tscn` 的 `debug_anim` 设为 `true`，日志会打印 `[UnitView] PaladinView -> attack`。

## 踩过的坑

1. **CDN 403**：`output_images[].url` 拒绝 Python-urllib 默认 UA，必须带浏览器 UA + `Referer: https://rika-ai.com/`；客户端已处理。
2. **结果不持久**：轮询成功后立刻下载。
3. **V2 伪影**：透明背景 + `ai_expand` 容易出白色圆弧/重复头；用 flat 背景 + `--no-expand` + 32 色。
4. **V2 网格不固定**：16 帧实测 6×3；`animate` 会按像素尺寸自动推断，`job` 需要手动 `--grid 6x3 --frame-count 16`。
5. **新帧先导入**：新 PNG 必须先 `godot --headless --path . --import`，否则 builder 报“无法加载”。
6. **失败返还积分**：失败/超时会返还，但仍建议记录 `gen_id` 对账。
7. **商用许可**：生成结果可用于游戏项目；作为独立素材二次销售需注明由 Rika AI 生成。

## 归档

- V1 素材：`docs/rika-v1-archive/`
- 第一版 V2（有伪影）也在归档里，仅作对比。
- 正式使用：`assets/sprites/units/paladin/`（帧 + `paladin_view.tscn`）。

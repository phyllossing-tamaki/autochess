# 地图像素化 A/B：ASF hibit_plate vs pixelcore

> 日期：2026-12-06 · 对标：Cecilia（GBC 风格：低分辨率、强限色、块状、可读性优先）
> 预览（gitignored）：`docs/_local/map_ab/all_scenes.html`

## 1. 做法

### ASF `hibit_plate`（一条命令）

```bash
python <asf>/skills/generate2dmap/scripts/hibit_plate.py plate \
  --input assets/sprites/maps/<scene>/bg_sharp.png \
  --output-dir <out> --size 960x540 --colors 24 --preview-scale 2
```

原理：裁切 → k-means++ 学 14/24 色 → 每格多数投票降采样（不混色）→ 去孤立点 → 3×3 多数平滑。

### pixelcore（写场景）

- `new-project --kind still --size 960x540` + `refkit plan` 起步，再按
  `plane / shape / form / material / light` 手写场景；
- 36 色、1 个 key + 3 个火把、`bakeOcclusion` 接触阴影、`bakeCast` 长投影；
- 源码与复现步骤：`tools/art/pixelcore_courtyard/`。

## 2. 六个现有场景的结果

| 场景 | 960/24 ASF | 判断 |
|---|---|---|
| a2_12b | 石板、拱门、旗帜都还在 | ✅ 可用 |
| a2_14_checkpoint | 大块面多，压完更干净 | ✅ 可用 |
| a2_15_quarry | 岩壁/碎石结构清楚 | ✅ 可用 |
| a2_07h | 细草/栅栏断线 | ⚠️ 需人工补簇 |
| a2_12 | 碎石/草细节被揉 | ⚠️ 需人工补簇 |
| a2_16_fungal | 菌类/发光点高频，24 色后成噪点 | ❌ 不适合整图压 |

- 480×270 / 14 色：**淘汰**——拱门、草石、花丛全糊成块，只适合整屏 480×270 的小游戏。
- ASF 附带 `palette.json` + `shade-maps.json`（每色深/浅一阶），可直接做运行时受击闪白/明暗，不新增颜色。

## 3. pixelcore 同构图版本

- 960×540 / 36 色；草地、石板院、土路、墙、门楼、拱洞、旗帜、树群、木箱、火盆、侧柱、断柱、碎石、花坛、中央圆盘。
- 火把有真实光池、接触阴影、长投影；`light` 视图能单独检查光结构。
- 结论：**结构是搭出来的**，可以单独改一块地砖/一盏灯；ASF 改一个箱子要重跑整张。

### 实做中踩到的坑

1. 俯视深度栈要反过来（地面在道具后面），否则草从石板里穿出来。
2. 大平地 `formRelief` 几乎不产生法线，要 `formPlane` + `bakeCast`。
3. 俯视投影长度不是物理的，要手调 `perByte/gap/length`。
4. 拱门只能做 2.5D 折中（参考图本身就是“地面俯视 + 立面”）。
5. 48 色很紧，不在 ramp 上的颜色会 snap 到别的材质（裂缝一度变蓝线）。
6. 火把光池在 `light` 视图会 hatch，需要 dither/ramp 压。

## 4. 选型建议

| 需求 | 选 |
|---|---|
| 30 秒把现有背景压成像素、保留原画细节 | **ASF 960/24** |
| 要改布局/换灯/复用场地模板 | **pixelcore** |
| GBC 那种极简块面 | 两边都要再压：ASF 14 色，pixelcore 24 色 + 关纹理 |
| 战斗格区域 | 都不要整图压；背景做 plate，格子单独用 64 地砖拼 |

## 5. 下一步

- 用 a2_14_checkpoint 做一张“背景 plate + 64 地砖战斗格”的合成图，验证单位可读性。
- pixelcore 把庭院场景抽成模板（换层/换灯），评估做 3–4 个场地变体的时间。
- a2_16_fungal 单独处理：只压背景，发光菌保留原色或单独发光层。

# Rika 直接生成 64 角色测试（2026-12-04）

> 目标：不用 128 降采样，直接让 Rika 出 64 角色，看看形状/细节是否更好。
> 结论：形状和细节更好，但原图偏碎；24 色清理后接近可用。

---

## 1. 调用

直接文生图连续 2 次 `output_moderation`：

```bash
python tools/rika/rika_client.py character \
  --prompt "pixel art chibi paladin, cream and teal plate armor, round shield, short staff, ..." \
  --size 64 --style Retro --cutout
# → failed: output_moderation
```

改为**用当前 64 帧做参考图**，1 次成功：

```bash
python tools/rika/rika_client.py character \
  --image assets/sprites/units/paladin_64/idle/frame_00.png \
  --prompt "64x64 pixel art character sprite, flat color blocks, no outlines, side view, centered, plain background" \
  --size 64 --style Retro \
  --color "#FFF2D8" "#7FE3C4" "#2B3A67" "#C08A4A" \
  --cutout --out docs/_local --prefix rika_paladin64
```

- 消耗：1 积分（失败不计）。
- 输出：`docs/_local/rika_paladin64_0.png`，**128×128**。
- 128 图内部是 **2px 块**，等价于 **64×64 art**；下采样 2× 得到原生 64。

## 2. 结果

| 版本 | 颜色数 | 孤立像素 |
|---|---:|---:|
| 当前 128→64 降采样（52/24） | 14 | 0.3% |
| Rika 64 原图 | 54 | 33.1% |
| Rika 64 + 24 色清理 | 16 | 清孤立点 |

![Rika 64 vs 降采样](rika-test/rika_paladin64_compare.png)

- 形状/细节更好：盾牌徽记、脸、长矛、甲片分层更清楚。
- 原图偏碎：54 色、33% 孤立像素；用同一套 `make_unit_64` 的 24 色 + 清孤立点后明显改善。
- 轮廓仍偏重：Rika 没完全遵守 `no outlines`；单位允许保留轮廓，暂可接受。

## 3. 文件

- 原图 128：`docs/rika-test/rika_paladin64_raw.png`
- 64 原生：`docs/rika-test/rika_paladin64_64.png`
- 24 色清理：`docs/rika-test/rika_paladin64_clean.png`
- 对比：`docs/rika-test/rika_paladin64_compare.png`

## 4. 棋盘尺寸确认

把 Rika 64 放到 960 棋盘的 (1,1) 格：

- 场景：`scenes/battle/battle_960_rika.tscn`（`paladin_override` 静态贴图）。
- 截图：`docs/rika-test/battle_960_rika_2x.png`。
- 对比：`docs/rika-test/rika64_board_compare.png`。

结果：

| 版本 | 内容高 | 内容宽 | 格内表现 |
|---|---:|---:|---|
| 当前 64（52/24） | 52 | ~50 | 填满格高，略宽 |
| Rika 64（清理） | 52 | 44 | 格高一致，略窄 |

结论：**高度一致，Rika 版略窄**；放在 64 格棋盘上大小可接受。  
若想更大，需要 56 内容（非整数缩放）或重新生成更大尺寸；不建议直接拉伸。

## 5. 用户提供的 Rika 骑士

源图：`Downloads/rika_459935e5.png`（64×64，深绿底 `#495839`）。
处理：颜色距离 >20 抠底 → 内容 bbox **33×35**。

| 版本 | 内容 | 处理 | 棋盘表现 |
|---|---:|---|---|
| native | 33×35 | 直接放 64 画布 | 明显偏小 |
| fit 52 | 49×52 | NEAREST 放大 1.49× | 高度与当前 52 一致，略宽 |

- 场景：`battle_960_knight.tscn` / `battle_960_knight_fit.tscn`。
- 对比：`docs/rika-test/knight64_board_compare.png`。
- 颜色：59 色；native 31% 孤立，fit 3.6%（放大填补了空隙）。
- 结论：**native 太小；fit 52 高度合适**，但 1.49× 非整数缩放会让像素略不匀。
- 建议：要么接受 fit 52，要么让 Rika 生成时角色填满画布（减少空白），避免二次放大。

## 6. API 128 vs 网页端 64（2026-12-04）

- **API 的 `--size 64` 不是真 64**：job `output_params.pixel_size = 128`；128 图只有 79–84% 严格 2×2 块，再压 64 会丢亚像素、轮廓碎。**停止用 API 128→64 做角色。**
- **网页端是另一条路径**：`创作 → 角色 → 像素尺寸 64` 输出 **真 64×64（1px art）**。需要登录。
- 网页端实测法师：64×64，内容 **23×33**；抠底后 fit 52（36×52），24 色清理，上 960 棋盘尺寸正常。
- 场景：`battle_960_mage.tscn`；截图 `docs/rika-test/battle_960_mage_2x.png`。
- **90% 约束测试**：prompt 写“角色占画面90%以上” + 用骑士 fit 52 做参考图；内容只从 33 提到 **37** 高（约 58%），仍未到 90%。fit 52 为 1.40×，18 色，比 v1 干净但细节更简。
- 场景：`battle_960_mage2.tscn`；对比 `docs/rika-test/rika_mage_web64_compare.png`。

结论：**新角色走网页端 64；API 只用于 128/非 64 用途。Rika 64 的“占画面90%”不完全可控。**

## 7. 结论与下一步

- 网页端 64 是当前正确路线；API `--size 64` 固定 128，不再用于角色。
- 网页端 64 角色内容常只有 33–37；fit 52 约 1.4–1.6×，会有轻微不匀；**“占画面90%”约束不完全生效**（实测 37/64）。
- 下一步：
  1. 在网页端生成 3–5 个 64 角色（同一风格/色板）；
  2. 用现有抠底 + fit 52 + 24 色清理流程；
  3. 再决定是否做 64 动画（网页端动画尺寸也需选 64）。
- 当前 960 切片仍用降采样 64 单位；网页 64 法师仅实验。

---

*2026-12-04 建立。*

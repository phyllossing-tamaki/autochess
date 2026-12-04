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

## 7. 128 小体型 1:1 vs 128 填满 + 精确 2× 降采样（2026-12-04）

背景：网页/API 的 64 输出只填到 33–37 高，用户提出“生成稍小 128 角色直接接入，不做缩放”。

**关键测量：Rika 128 输出本质是 2px art（模型内部 ~64 art 网格放大 2×）**：

| 源 | 尺寸 | 2×2 严格块 | 内容 |
|---|---:|---:|---:|
| 网页 64 v1 | 64 | 54.5% | 23×33 |
| 网页 64 + 90% | 64 | 77.2% | 25×37 |
| 128 小体型 | 128 | 94.2% | 32×53（=16×26 art） |
| 128 填满 | 128 | 83.3% | 45×106（=22×53 art） |

- **128 小体型 1:1**：画面 53 高，但 2px art → 2× 显示后是 **4px 大块**，细节只有 ~26 art 高，明显比现有 64 单位块大、粗糙。**不推荐。**
- **128 填满 + 精确 2×2 块降采样**：内容 54 高 → 64 画布 **23×54、1px art、18 色**，**无放大**（2× 是整数、块级精确）。
  - 实现：每 2×2 块取多数色（majority vote）再降采样；顺带修掉亚像素噪点，轮廓不碎。
  - 资产：`assets/sprites/units/mage_64_fill.png`；场景：`battle_960_magefill.tscn`。
  - 对比：`docs/rika-test/rika_mage_fill_vs_all.png`；完整棋盘 `battle_960_magefill_2x.png`。

**结论：想要“52 高 + 1px art + 不放大”，唯一稳定路径是“128 画满 → 块级精确 2× 降采样”。** 128 小体型 native 会得到 ~26 art 高的块状角色。

### 7.1 四角色批量对比（战士/游侠/盗贼/骷髅兵）

同一 prompt 模板、Retro + Humanoid + Blue-Pink，每角色生成“画满”和“小体型”各一张：

| 角色 | 画满 128 内容 | 块级 2× → 64 | 色数 | 小体型 128 内容 | 小体型 → 64 |
|---|---:|---:|---:|---:|---:|
| 战士 | 102×105 | **52×53** | 17 | 65×63 | 32×31 |
| 游侠 | 69×106 | **35×54** | 16 | 70×97 | 35×48 |
| 盗贼 | 66×106 | **34×54** | 15 | 55×71 | 27×35 |
| 骷髅兵 | 93×106 | **47×54** | 19 | 86×72 | 43×36 |

- 对比图：`docs/rika-test/rika128_batch/compare_128_modes.png`（上排画满+块级2×，下排小体型 native，同一 64 画布 4×）。
- 资产：`assets/sprites/units/{warrior,ranger,rogue,skeleton}_fill_64.png`；原始 128 在 `docs/rika-test/rika128_batch/`。
- 战士棋盘：`battle_960_warriorfill.tscn` / `battle_960_warriorfill_2x.png`。
- 观察：
  - “画满”四角色高度稳定在 52–54，1px art，15–19 色，轮廓干净。
  - “小体型/40%” prompt **不能可靠缩小**：128 内容仍有 63–97 高；降到 64 后 27–48，仍是 2px art，自然更块。
  - 战士第一次“画满”被 `output_moderation` 拒（疑似误判），换措辞重试成功。
- 生成脚本：`tools/rika/batch_compare.py`（5 并发队列、manifest 断点续跑）；对比脚本 `tools/art/compare_128_modes.py`。

## 8. 其它可选方向（分析）

1. **降低单位规格**：把 960 普通单位内容从 52 降到 ~36–40，网页 64 native（33–37）即可 0 缩放；但需重导全部单位与 Boss 比例。
2. **128 画满 + 块级 2×**（本页 §7）：52+ 高、1px art、不放大，推荐。
3. **手修 native 64**：保留 1px art，手工补腿/帽到 48–52；每单位成本高。
4. **换工具**：PixelLab 等支持 64px/体型比控制；或本地 SD + pixel LoRA；Aseprite 手工像素。
5. **继续 prompt 逼填充**：实测 90% 只到 37，不稳定，不作为主路径。

## 9. 结论与下一步

- 新角色推荐：**128 画满 + 块级精确 2× 降采样**，得到 52–54 高、1px art 的 64 单位（示例见 §7）。
- 网页端 64 native 仅适合接受 ~36 高的小体型单位。
- 下一步：
  1. 用同一方法生成 3–5 个角色（战士/游侠/盗贼），确认风格一致；
  2. 抽 `tools/art/block_downsample_64.py` 固化“填满→块级 2×→24 色”流程；
  3. 再决定 64 动画（同法从 128 动画块级降采样）。
- 当前 960 正式单位未替换；`mage_64_fill` 为方法验证资产。

---

*2026-12-04 建立。*

# 音效素材（第一批）

程序化合成的像素风自走棋音效，**已接入游戏（2026-12-29）**，实现见下面“接入方式”。
所有文件位于 `assets/audio/sfx/`，由 `tools/audio/generate_sfx.py` 生成（numpy + 标准库
`wave`，不依赖外部采样或付费 API）。

## 规格

| 项目 | 值 |
| --- | --- |
| 采样率 | 44100 Hz |
| 声道 | 单声道（Mono） |
| 位深 | 16-bit PCM WAV |
| 峰值 | 约 -1.0 dBFS（统一归一化，不削波） |
| 首尾淡入淡出 | 3–5 ms（短音 3 ms，长音 5 ms） |
| 去 DC | 生成时统一去除 |
| 总时长 / 文件数 | 7.538 s / 23 个（约 650 KB） |

## 音效表

### UI（9 个）

| id | 文件 | 时长 | 用途 |
| --- | --- | --- | --- |
| `ui_click` | `ui_click.wav` | 75 ms | 通用按钮点击 |
| `ui_hover` | `ui_hover.wav` | 48 ms | 鼠标悬停 / 焦点移动的轻 tick（建议限流） |
| `ui_tab` | `ui_tab.wav` | 60 ms | 标签页 / 分页切换 |
| `ui_buy` | `ui_buy.wav` | 190 ms | 购买成功（金币上行的双音） |
| `ui_sell` | `ui_sell.wav` | 190 ms | 出售单位 / 返还金币（下行） |
| `ui_reroll` | `ui_reroll.wav` | 250 ms | 刷新商店（洗牌 whoosh） |
| `ui_lock` | `ui_lock.wav` | 130 ms | 锁定 / 解锁商店（卡扣） |
| `ui_error` | `ui_error.wav` | 185 ms | 金币不足 / 非法操作（低频短 buzz） |
| `ui_level_up` | `ui_level_up.wav` | 560 ms | 玩家升级（C 大调上行琶音） |

### 战斗（11 个）

| id | 文件 | 时长 | 用途 |
| --- | --- | --- | --- |
| `attack_melee_01` | `attack_melee_01.wav` | 185 ms | 近战挥砍变体 1（whoosh + 轻冲击） |
| `attack_melee_02` | `attack_melee_02.wav` | 200 ms | 近战挥砍变体 2（更低沉） |
| `attack_ranged` | `attack_ranged.wav` | 165 ms | 远程 / 法术弹道发射 |
| `hit_01` | `hit_01.wav` | 105 ms | 受击变体 1（低沉闷响） |
| `hit_02` | `hit_02.wav` | 115 ms | 受击变体 2 |
| `hit_03` | `hit_03.wav` | 125 ms | 受击变体 3（更脆） |
| `crit` | `crit.wav` | 245 ms | 暴击 / 重击（冲击 + 金属尾音） |
| `cast` | `cast.wav` | 490 ms | 施法 / 技能前摇（上行魔法感） |
| `death` | `death.wav` | 620 ms | 单位死亡（下行消散） |
| `heal` | `heal.wav` | 370 ms | 治疗 / 回复（柔和上行 + 闪光） |
| `shield` | `shield.wav` | 300 ms | 护盾 / 格挡（金属玻璃质感） |

### 回合（3 个）

| id | 文件 | 时长 | 用途 |
| --- | --- | --- | --- |
| `battle_start` | `battle_start.wav` | 780 ms | 战斗开始（底鼓 + 军鼓 + 号角） |
| `victory` | `victory.wav` | 1150 ms | 战斗胜利 fanfare |
| `defeat` | `defeat.wav` | 1000 ms | 战斗失败（下行动机） |

## 建议触发点

| 游戏事件 | 建议音效 | 备注 |
| --- | --- | --- |
| 通用按钮点击 | `ui_click` | 所有确认类按钮 |
| 悬停 / 选择框移动 | `ui_hover` | 至少 50–80 ms 限流，避免连续噪声 |
| 标签页切换 | `ui_tab` | 商店 / 阵容 / 羁绊页签 |
| 商店购买成功 | `ui_buy` | 与扣金币同一帧 |
| 金币不足 / 购买失败 | `ui_error` | 不要与 `ui_click` 同时播 |
| 出售单位 | `ui_sell` | 返还金币时 |
| 刷新商店 | `ui_reroll` | 与刷新动画同步 |
| 锁定 / 解锁商店 | `ui_lock` | 用 `AudioStreamPlayer` 播放 |
| 玩家升级 | `ui_level_up` | 可延后 80–120 ms 等 UI 动画 |
| 近战攻击 | `attack_melee_01` / `_02` 随机 | 同一单位连续攻击可交替 |
| 远程攻击 | `attack_ranged` | 发射瞬间 |
| 受击 | `hit_01` / `hit_02` / `hit_03` 随机 | 建议限制同帧并发数（2–3） |
| 暴击 | `crit` | 替换普通受击，或与 `hit_*` 叠放并压低后者 |
| 施法 | `cast` | 技能前摇开始 |
| 死亡 | `death` | 单位移除时；大量同时死亡建议降音量 / 限流 |
| 治疗 | `heal` | 治疗结算时 |
| 护盾获得 / 格挡 | `shield` | 护盾值变化时 |
| 战斗开始 | `battle_start` | 回合倒计时结束、单位入场后 |
| 胜利 | `victory` | 结算界面出现时 |
| 失败 | `defeat` | 结算界面出现时 |

接入时建议单独建 `SFX` 总线（`Master → SFX`），对受击、死亡这类高频音效做并发上限；
短音效统一用 `AudioStreamPlayer`（非循环），避免同时创建大量播放器。

## 接入方式

| 文件 | 管什么 |
| --- | --- |
| `scripts/autoload/sfx.gd`（autoload `Sfx`） | `SFX` 声道和限幅器、12 个播放器轮流用、每个音效的音量表 `VOLUME_DB`、声音开关 |
| `scripts/battle/battle_sfx.gd` | 战斗音效：一拍（0.1 秒）里只记数，拍末统一播放；每拍上限和最小间隔都在文件顶部 |
| `scripts/scenes/battle_960.gd` | 开战、胜负、买卖等操作。被拒绝的操作用 `_error_hint()`，会提示并响 `ui_error` |
| `scripts/ui/pixel_canvas_960.gd` | 悬停音：各界面覆盖 `_hover_index()` |

- **每拍上限〔占位〕：** 受击 2、死亡 2，其余各 1。暴击顶掉 1 声受击。
- **最小间隔〔占位〕：** 近战、远程、施法 0.2 秒，治疗、护盾 0.4 秒（有人每拍回血，不限会一直响）。
- 治疗和护盾没有事件，靠每拍比较血量和护盾。只涨生命上限不算治疗；诅咒的持续掉血不响受击。
- 同一帧最多 1 个界面音效，悬停音让位给点击音。
- 开关存在 `user://settings.cfg`，不进存档。`--settings-path=` 可换位置，测试和截图都要换。
- 无窗口运行时不加载、不播放，只记账（`Sfx.log`、信号 `requested`），测试靠它检查。需要开窗口的脚本加 `--audio-driver Dummy` 就不会出声。
- 选变体用 `Sfx` 自己的随机数，不碰战斗和商店的随机数，也不用全局 `randi()`。
- 带 `class_name` 的脚本不要直接写 `Sfx.`，用 `_sfx_ui()`：`-s` 脚本会在 autoload 注册前编译它们。
- 新增音效要在 `SFX_IDS` 和 `VOLUME_DB` 里各加一行。测试是 `scripts/dev/test_sfx.gd`。

## Manifest

`assets/audio/sfx/manifest.json` 结构：

```json
{
  "generator": "tools/audio/generate_sfx.py",
  "sample_rate": 44100,
  "channels": 1,
  "bit_depth": 16,
  "peak_target_dbfs": -1.0,
  "summary": {
    "count": 23,
    "total_duration_ms": 7538.0,
    "total_duration_s": 7.538,
    "by_category": { "ui": 9, "combat": 11, "round": 3 }
  },
  "sfx": [
    {
      "id": "ui_click",
      "file": "ui_click.wav",
      "category": "ui",
      "duration_ms": 75.0,
      "peak_dbfs": -1.0,
      "description": "按钮点击：短促的上扬点击音。",
      "tags": ["ui", "click", "short"],
      "seed": 20261210
    }
  ]
}
```

- `sfx` 是逐个音效的数组；`summary` 汇总文件数与总时长。
- `seed` 由固定主种子 `20261210` + 音效在 `SOUNDS` 中的序号推导，保证同一版本可重复生成。
- `duration_ms` / `peak_dbfs` 是写盘后重新读回 WAV 实测的值。

## 重新生成

```powershell
# 全量生成（会重写 manifest.json）
python tools/audio/generate_sfx.py

# 只生成某几个，便于调参（不会改写 manifest）
python tools/audio/generate_sfx.py --only ui_click,hit_01

# 输出到临时目录做 A/B
python tools/audio/generate_sfx.py --out $env:TEMP\sfx_test
```

脚本会逐文件做自检：采样率 44100、单声道、16-bit、时长在设定区间内、峰值在
(-6, -0.5] dBFS；任一不满足会直接报错退出。

## 新增音效

1. 在 `tools/audio/generate_sfx.py` 中写一个返回 `np.ndarray`（float，约 ±1）的函数；
   可复用 `sine / triangle / square / saw / white / onepole_lp / svf_band / env_ad /
   env_ar / bell / delay_fb / soft_clip` 等工具。
2. 在 `SOUNDS` 列表**末尾**追加一条：

   ```python
   dict(id="ui_confirm", category="ui", dur=0.120, fn=ui_confirm,
        min_ms=90, max_ms=160, tags=["ui", "confirm"],
        desc="确认：短促上行双音。"),
   ```

3. 先 `--only ui_confirm` 快速试听，满意后跑一次全量生成刷新 manifest。
4. `id` 必须等于文件名（不含 `.wav`），使用小写 snake_case；`category` 仅用
   `ui` / `combat` / `round`。

> 注意：seed 由列表序号推导。**请追加到末尾**；若在中间插入，后面所有音效的 seed
> 会变化，已有 WAV 的噪声细节也会随之改变。

## Godot 导入注意事项

- 运行 `tools\godot\godot.bat --headless --path . --import`（或 `tools\godot\import.bat`）
  后，Godot 会为每个 WAV 生成 `*.wav.import`。运行时的 `.import` 需要和 WAV 一起提交。
- 本批已用 Godot 4.7 实际导入验证：23 个 WAV 全部成功，生成的默认参数为
  `compress/mode=2`（QOA，有损但体积小）、`edit/loop_mode=0`（不循环）、
  `edit/normalize=false`（素材已归一化，避免二次改变动态）、`force/8_bit=false`、
  `force/mono=false`。WAV 本身是单声道，`force/mono` 留 false 不会改变声道数。
- 若希望短音效零压缩（PCM，最低延迟、最大体积），可把对应 `.import` 的
  `compress/mode` 改为 `0` 后重新导入；不建议在导入时开启 `edit/normalize`。
- 全部为单声道，2D 场景可用 `AudioStreamPlayer2D` 做位置衰减；UI 用普通
  `AudioStreamPlayer` 即可。
- 不需要在导入时重采样；工程音频设置保持 44100 Hz 可避免额外转换。
- 文件走 Git LFS（`*.wav` 已在 `.gitattributes` 中配置），不要手动改 LFS 指针。

## 已知限制

- 当前只有 WAV，没有 OGG/MP3 编码器；23 个文件约 650 KB，作为短音效可以接受，
  后续 BGM 建议用 OGG。
- Godot 默认以 QOA（`compress/mode=2`）导入 WAV，属于有损压缩；对瞬态极敏感的
  UI 点击如听出瑕疵，可单独改为 PCM。
- 合成为程序化波形 + 噪声，听感偏 8-bit / lo-fi；没有真实乐器采样与混响空间感。
- **用户试听结论（2026-12-29）：出现时机对，音色难听。** 现在这 23 个文件先占位，以后统一换；换的时候保持文件名不变，代码不用动，再顺手调音量。没有背景音乐。

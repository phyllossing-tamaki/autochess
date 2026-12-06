# ASF × Rika：一条 Rika 路由 + 成本对比

> 日期：2026-12-06 · 仓库：`0x0funky/agent-sprite-forge`（MIT）· 本机验证
> 补丁：`tools/art/asf_rika_route.patch`（288 行新增，不重排原文件）
> 生成器：`tools/art/patch_asf_rika.py`

## 1. 结论先说

- **ASF 里加 Rika 路由是可行的**，而且不需要改 `route_media.py`：ASF 的 provider 路由表在
  `media_providers.py`（`ORDER` / `ADAPTER_CLASSES` / `Adapter` 子类）和
  `references/capabilities.json`、`prices.json`、`media_config.py`，加完 `--route rika` 自动生效。
  改 `route_media.py` 反而会绕开它的能力门、账本和 `--dry-run`。
- **已经跑通两条真调用**：1 张角色（1 积分）和 1 段 16 帧 V2（7 积分），都由 ASF 记账。
- **钱上路由到 ASF 不增加成本**：Rika 的积分照付，ASF 的后处理是本地 Python（免费）。
  多出来的只有“重试/重拍”的积分和本地 CPU 时间。
- **Rika 比 ASF 原生视频路由贵一点**：Rika 一个动作 ≈ $0.19，Grok lite 480p 6s ≈ $0.12。
  但 Rika 是单供应商、角色/地图都能出，差 7 美分不值得换线。

## 2. 加了什么

| 文件 | 改动 |
|---|---|
| `scripts/media_config.py` | `PROVIDER_KEYS["rika"] = RIKA_API_KEY`；`rika-image` / `rika-video` 默认模型 |
| `scripts/media_providers.py` | `ORDER` 加 `rika`；新增 `RikaAdapter`（+160 行） |
| `references/capabilities.json` | `rika` provider + 4 个模型：`rika-character` / `rika-item` / `rika-map` / `rika-animate` |
| `references/prices.json` | 4 条价格行：图片 $0.0278，V2 一段 $0.1944 |

`RikaAdapter` 做的事：

1. `build`：把 ASF 的 `image` 请求映射成 `/generate-character`、`/generate-item`、`/generate-map`；
   `video` 映射成 `/generate-v2`（`pixel_size`、`output_frames`、`use_end_image`）。
2. `read_submit` / `status_url` / `status`：轮询 `/jobs/{gen_id}`，拿 `output_images[0].url`。
3. Rika 的 CDN 拒绝普通客户端（要浏览器 UA + `Referer: https://rika-ai.com/`），适配器自己下载。
4. **视频路由**：Rika 给的是 spritesheet，不是 mp4。适配器按 128×128 切帧，再用
   `ffmpeg -c:v libx264rgb -qp 0` **无损**编码成 mp4 交给 ASF 的 `video2dsprite`。
   这样 ASF 的选帧/抠像/注册/循环/重定时/导出全部原样可用，像素不被重采样。

## 3. 本机实测

```text
$ route_media.py image --route rika --size 128x128 ...
{"status":"ok","route":"api:rika","artifact":".../generated.png","estimateUsd":0.0278}

$ route_media.py video --route rika --reference .../generated.png --duration 6 ...
{"status":"ok","route":"api:rika","artifact":".../generated.mp4",
 "durationReported":1.333,"estimateUsd":0.1944}
```

产物：`docs/_local/asf_rika_test/out1/generated.png`、`anim1/generated.mp4`（16 帧 @12fps，94 KB）。

### 已发现的一个坑：Rika 的底色不是 chroma key

ASF 的软抠像要求“强/弱通道差”的键色（品红/纯绿/纯蓝）。Rika 默认给的平底色是
`#4c6054`（去饱和的灰绿），`video2dsprite.py process` 会直接拒绝：

```text
error: Key [76.0, 96.0, 84.0] is not a chroma colour; it needs both strong and weak channels.
```

两条路：

1. **给 Rika 的 prompt 要求品红底**（`solid magenta #FF00FF background`），走 ASF 原生抠像；
2. 先用我们自己的 cutout（阈值 14）把帧抠好，再喂 ASF 的
   `video2dsprite.py clean --raw-dir <frames>`——这条路不需要 chroma 底。

## 4. 成本对比（1 积分 = ¥0.2 = $0.0278，按 7.2 汇率）

“一个单位”= 1 张确认静帧 + 6 个动作（idle/walk/run/attack/hurt/cast）。

| 路线 | 静帧 | 单个动作 | 一个单位 | 76 单位 | 3 次重试后 76 单位 |
|---|---:|---:|---:|---:|---:|
| **Rika 直出（现状）** | 1c / ¥0.2 | 7c / ¥1.4（16 帧） | **¥8.6 / $1.19** | **¥654 / $91** | ¥1962 / $273 |
| **ASF 路由 Rika** | 1c | 7c + 本地后处理 $0 | **¥8.6 / $1.19** | **¥654 / $91** | ¥1962 / $273 |
| ASF + Grok lite 480p | $0.02 | $0.12 | $0.74 | $56 | $168 |
| ASF + Grok lite 720p | $0.02 | $0.18 | $1.10 | $84 | $251 |
| ASF + Kling std | $0.02 | $0.50 | $3.04 | $231 | $693 |
| ASF + Veo fast | $0.02 | $0.60 | $3.62 | $275 | $825 |

要点：

- **Rika 与 ASF-Rika 金额完全一样**；ASF 只增加“重拍”成本（每重拍一次 +7c）和本地时间。
- Rika 单动作 $0.19 vs Grok lite $0.12：Rika 贵 58%，但 76 单位只差 $35。
- **ASF 的价值不在便宜**，在于 QC 门、软抠像、注册、循环/重定时、Godot/WebP 导出、账本；
  这些本地步骤 $0。
- 本次实测花费：新增 8 个单位静帧 = 8 积分（¥1.6）；
  ASF 路由验证 = 1 张图 + 1 段 V2（实测 **6 积分**，按 128×128/16 帧）= 7 积分（¥1.4）；
  合计 15 积分（¥3.0），余额 554 → 539。

## 5. 怎么用

在 ASF 仓库里：

```bash
git apply tools/art/asf_rika_route.patch     # 或 python tools/art/patch_asf_rika.py
export RIKA_API_KEY=...
python skills/generate2dmedia/scripts/route_media.py image --route rika \
  --prompt-file p.txt --size 128x128 --out-dir out
python skills/generate2dmedia/scripts/media_providers.py list   # rika: configured true
```

依赖：`ffmpeg`（本机已装 `Gyan.FFmpeg 9.1`，`libx264rgb` 可用）、Pillow、numpy、scipy。

## 6. 动画实测（2026-12-06，3 角色）

用已有的 128 画布静帧做 reference，各跑一次 Rika V2 16 帧，再抠底 + QC 选循环。

| 角色 | 第一次（攻击） | 第二次（待机 + 首尾同帧） | 可用循环 |
|---|---|---|---|
| knight | 16 帧只有 2 帧干净 | `ai_expand=true` | **12 帧** |
| ranger | 8 帧白斑 | `ai_expand=false`（补跑） | **10 帧 + ping-pong = 18** |
| mage | 后半段崩 | `ai_expand=false`（补跑） | **15 帧（丢 1 帧）** |

结论：

- **待机 + `--last-frame` 同帧 = 可用**；**快速攻击动作在 16 帧下不可用**（模型会重画角色/加白斑）。
- `ai_expand` 要按角色试：游侠/法师关掉才稳，骑士开着反而干净。
- 抠底后要清 **8px 外圈**（视频压缩杂边），否则包围盒会跳到整张画布。
- QC 规则：不在第 0 帧调色板 40 距离内的像素数（阈值 60）+ 包围盒四边差 ≤3px；
  最长循环窗口允许跳过 1 个坏帧；≤10 帧做 ping-pong。
- 帧尺寸 128 画布、内容 46–50px，和 960/64 单位同一套放置规则，不用缩放。

脚本：`tools/art/gen_anim3.py`、`gen_anim3_idle.py`、`process_anim3.py`、`pick_anim_loop.py`。
产物（gitignored）：`docs/_local/anim3b/<name>/loop/`（骑士/法师）、`docs/_local/anim3c/<name>/loop/`（游侠/法师）。

成本：5 次 V2 × 6 积分 = **30 积分（¥6）**；如果第一轮就按待机 + 首尾同帧，3 次 18 积分（¥3.6）就够。

## 7. 网页 vs API：为什么网页不崩（2026-12-06 抓包对比）

同一张骑士静帧、同一句提示词、128×128 / 24 帧 / 128 色 / ai_expand=true：

| 输出 | 帧数 | 瑕疵均值 | 最大 | 坏帧(>60) |
|---|---:|---:|---:|---:|
| 网页 · 待机 | 24 | 0.8 | 3 | 0 |
| 网页 · 攻击 | 24 | 0.2 | 2 | 0 |
| API · 16f / 64 色 / 服务器 seed | 16 | 69.4 | 734 | 3 |
| API · 24f / 128 色 / 服务器 seed | 24 | 451.7 | 792 | 19 |
| API · 24f / 128 色 / 6 位小 seed | 24 | 39.1 | 728 | 2 |

抓包结果：

- 网页：`POST https://api.rika-ai.com/v1/generate-v2`，`Authorization: Bearer <session>`；
  `params` 带 `padding`、`seed`（6 位，如 692102）、`output_frames: 24`，`color_count` 由服务端补 128。
- API key：只能走 `https://api.rika-ai.com/v1/api/generate-v2`，`X-API-Key`；用 API key 调 `/v1` 直接 **403**。
- 两个入口的 `animation_version` 都是 2，但输出质量不在一个档：**参数对齐也复现不了网页的画质**。
- seed 影响很大：API 省略 seed 时服务器给 19 位大整数（1346474404950336375），坏帧率明显更高；
  改成 6 位小 seed 后从 19 个坏帧降到 2 个。
- 网页在生成前还有一步服务端「优化提示词」（AI 扩写）；API 的 `ai_expand` 是否走同一个扩写器无法确认。

适配器已改为默认 **24 帧 / 128 色 / 随机 6 位 seed / padding 0**（比原来的 16 帧 / 64 色好很多），
但**仍然达不到网页入口的画质**。动画要干净，现阶段优先走网页导出序列帧，或向 Rika 确认 `/v1` 能否开放给 API key。

对照页（gitignored）：`docs/_local/rika_web/compare.html`。

**决定（2026-12-06）**：角色动画固定走网页；网页导出 → 入库 → 960 的流程见
`docs/rika_web_animation.md`（`tools/art/ingest_rika_web.py`）。

## 8. 还没做的

- `rika-item` / `rika-map` 只做了能力记录，没有实跑（item 1 积分、map 2 积分，结构图要求与 character 不同）。
- ASF 的 `sprite_set.py` 全自动流程还没拿 Rika 跑完整 6 动作（本次只验证了单段 video + 下游入口）。
- Rika 的 `seed`、`ai_expand`、`color_count` 还没暴露成 `--provider-option`（目前固定 64 色、expand 开）。

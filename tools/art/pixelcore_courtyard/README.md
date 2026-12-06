# pixelcore 俯视庭院（对比用场景）

2026-12-06，用于和 ASF `hibit_plate` 的地图像素化结果对比。原图参考：
`assets/sprites/maps/a2_12/bg_sharp.png`（1920×1080 废墟庭院）。

- 引擎：`xikhar/pixelcore` v0.2.0（MIT，Agent Skill，零依赖 WebGL2）
- 规格：960×540 原生、1 像素 = 1 内部像素、36 色、16 组主体块
- 光照：1 个暖 key（az 122°, el 46°, 1.68）+ 3 个火把点光；
  `bakeOcclusion` 接触阴影、`bakeCast` 长投影、火焰只用 bloom
- 产出（gitignored）：`docs/_local/pixelcore/courtyard/shots/final_960.png`、`final_light.png`

## 怎么重建

```bash
S=<pixelcore skill 目录>
node $S/scripts/new-project.mjs <工作目录> --kind still --size 960x540
# 把本目录的 main.js / plan.json / palette-spec.mjs 覆盖进去
cd <工作目录>
CHROME=... node $S/scripts/shot.mjs index.html --out shots/final.png \
  --view final,prelut,light --scale 2 --gpu swiftshader
```

本机注意：

- `--gpu swiftshader` 必须加；Intel GPU 下 composite shader 会 link 失败。
- `CHROME` 指向 Chrome/Edge 可执行文件。

## 实做结论（pixelcore 对俯视的适配性）

1. 俯视的深度栈要反过来：地面在道具后面；`formRelief` 的 ±6 深度字节会让草从石板里穿出来。
2. 大平地 `formRelief` 几乎不产生法线，要用 `formPlane`（pitch/yaw）再配 `bakeCast`。
3. 俯视投影不是物理的：`bakeCast` 把深度字节当高度，`perByte/gap/length` 要手调。
4. 拱门是 2.5D 折中：参考图本身是“地面俯视 + 墙/拱立面”，按这个约定画才能同构图。
5. 48 色很紧：不在 ramp 上的颜色会 snap 到别的材质（裂缝一度变蓝线）。
6. 火把光池在 `light` 视图会过曝/hatch，需要 `lights.wobble`、dither .02 和 torch ramp 压住。

## 和 ASF 的分工

| | ASF hibit_plate | pixelcore |
|---|---|---|
| 输入 | 一张画好的图 | 计划/参考 + 场景代码 |
| 产出 | 整图降采样（960/24） | 分层、可打光、可改 |
| 成本 | 30 秒/张，$0 | 约 1.5 小时/张，$0 |
| 适合 | 快速把现有背景压成像素 | 需要改布局/换灯/复用模板的场地 |

完整 A/B 页面：`docs/_local/map_ab/all_scenes.html`（gitignored）。

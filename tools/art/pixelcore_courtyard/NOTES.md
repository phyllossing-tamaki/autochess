# 俯视像素庭院 — pixelcore 对比图

## 交付
- `docs/_local/pixelcore/courtyard/shots/final.png` — 1920×1080（内部 960×540，nearest 2×）
- `docs/_local/pixelcore/courtyard/shots/final_960.png` — 960×540 原生 1:1
- `docs/_local/pixelcore/courtyard/shots/final_prelut.png` — 调色板前的光照结果
- `docs/_local/pixelcore/courtyard/shots/final_light.png` — 光结构视图（key + 3 个火把 + 阴影）
- `docs/_local/pixelcore/courtyard/shots/compare_ref.png` — 参考图 / 程序化版上下对照
- 页面与源：`main.js`、`palette-spec.mjs`、`plan.json`、`DECISIONS.md`

内部 960×540，1 像素 = 1 内部像素；`shot.mjs --scale 2` 输出 1920×1080。

## 用了什么
- 原语：`bakeScene` / `layerStack`（bg 森林 + play + fore 近景叶），地面/石板/墙体用
  `formPlane` / `formRelief` / `formRound` / `formBevel` / `formRidged` / `formFlat`；
  形状用 `shapeRect / shapeEllipse / shapePoly / shapeBlob / shapeLobes / shapeProfile /
  shapeCurve / shapeFn / shapeOp / shapeEdge / shapeInset`；材质 `patternOf('courses' |
  'grain' | 'clumps' | 'marks' | 'streaks' | 'boards')` + `wear` + `vary` + `emis`。
- 光照：`keyLight` 1 个（az 122°, el 46°, 暖白 1.68）+ 3 个 `addLight` 火把点光（色 0xff9a4e，
  半径 ~S.px(120)）+ `bakeOcclusion` 接触阴影 + `bakeCast` 长投影 + `bloom` 只给火焰（halo 0），
  没有画光晕、没有把阳光画进 albedo。
- 调色板：预算 48 色（8 条材质 ramp：石 6 / 草 6 / 木 5 / 沙 4 / 红 4 / 青 4 / 金属 2 / 火焰 4；
  + 12 个火把暖光对石/木/草的混色；+ 1 个冷天光作为金属高光）。用 `paletteBudget` 计数；
  `refkit info` 数最终图实际用了 36 色（其余是备用/未落到的暖光步）。
- 形状：主要体块 16 组（草地、石院、土路、墙、门楼、拱洞、旗帜、树群、树冠、木箱、火盆、
  侧柱、断柱、碎石/倒柱、花坛、中央圆盘）；细节有草丛、裂纹、断板、苔藓、卵石、落叶。
- 输出：0 console errors / 0 exceptions / 0 failed requests / 0 GL errors（swiftshader）。

## 遇到的问题（pixelcore 做俯视时的适配性）
1. **深度方向反了会「穿帮」**：引擎的 play band 默认让 SURFACE 比 PROP 更近（侧视地面挡在道具前面）。
   俯视时地面应在道具后面，我把 ground 放到 z .556、铺装 .508、墙 .467–.485、道具 .43–.48。
   一开始两者只差 0.007，`formRelief` 的 ±6 深度字节让地表的草从铺装里穿出来，变成绿色斑块；
   把整个深度栈拉开后解决。
2. **大地面的 `formRelief` 几乎不产生法线**：`bumps` 的高度×频率不到 ~0.2 时，只有轮廓一圈在转，
   平视的地面只剩 `sun.face` 一个值，最终画面是平的。解决办法：石院/草地改用 `formPlane`
   (pitch 25 / yaw 9) 让 key 有明确朝向；长投影交给 `bakeCast`，接触阴影交给 `bakeOcclusion`。
   这是俯视构图最不「原生」的一点，但也是这张图里光照能读出来的原因。
3. **俯视投影不是物理的**：`bakeCast` 把深度字节当「高度」用，`perByte` 和 `gap` 要手动调；
   树、木箱、墙的投影长度只能按体块手动拉开，不能像真 3D 那样自动。太阳 pass 的 form caster
   还有 `casterDist` 上限，长树影需要自己 bake 一次。
4. **真正的俯视拱门**应是从上往下看到的石圈；参考图本身是「地面俯视 + 墙/拱立面」的 2.5D 画法，
   我也按这个约定画：墙、门楼、拱券都是立面 + 一块 `formPlane` 顶面，读起来和参考图一致。
5. **48 色预算很紧**：37 个基础色 + 12 个火把暖光色。调色板里没有的色（例如冷色的裂缝）会被
   snap 到 metal/teal，看起来像蓝线；把裂缝压到 STONE[0]，再单独加 1 个冷天光色做金属高光。
6. **火把光池会有 hatch/ring**：`light` 视图里光池核心会过曝（>2 stop），最终图靠 `lights.wobble`、
   dither .02 和 torch-lit ramp 压住。要完全无 hatch 需要把光池降到很弱或把整个场景变夜。
7. 近景 fore 是 unlit 的两三色剪影，没有参与光照；这是「近处框架」的取舍，不是 bug。

## 一句话
用 pixelcore 的 plane/shape/form/material/light 原语搭了一个 960×540、48 色的俯视废墟庭院：
16 组主形状 + 细节道具，1 个暖 key + 3 个火把点光，接触 AO 和烘焙长投影，整体读起来像
一张有计算光照的程序化像素地图，而不是贴图/降采样。

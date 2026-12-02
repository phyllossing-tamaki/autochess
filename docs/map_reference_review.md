# 地图重做参考（第一轮）

> 目标：先选方向，不生成新图。
> 锁定：1920×1080 / 8×4×128 / 1px；棋盘中心低细节，边缘有植被/地形层次。
> 参考板：`docs/reference/map_reference_board.png`

---

## 1. 参考板

![地图参考板](reference/map_reference_board.png)

> 图片仅作内部风格/构图参考，不进入游戏资产。

## 2. 四张主参考

### 01 · Joey de Jong — Top-down Forest Scene

- 链接：https://runninblood.artstation.com/projects/nQ8nRX
- 类型：像素俯视森林场景（非战斗）
- 借：
  - 草地/泥路的自然过渡
  - 树、石头、栅栏、木桶等道具如何“长”在地图里
  - 高饱和但不过曝的浅层森林色
  - 道具和地表同一像素密度、同一光照
- 不借：具体建筑布局、深色水面/墙体占比

### 02 · Summer Engine — Ruins arena background

- 链接：https://www.summerengine.com/asset-store/ruins-arena-background-184999cd
- 类型：非像素、开放战场构图（免费）
- 借：
  - **大平中心**：中间完全空，适合放棋子和战斗
  - 边缘树/灌木/小径形成自然边界
  - 暖色低角度光、中心低对比
  - 16:9 的“可战斗空地”比例
- 不借：手绘笔触、非像素边缘；只借构图和光

### 03 · Mudassir Khan — Stonemoss（64 网格）

- 链接：https://mudassirkhan35.artstation.com/projects/8vvo3w
- 类型：64×64 网格、严格色盘的俯视地城
- 借：
  - **64 网格一致性**：地砖、墙、道具、角色同一网格
  - 严格 palette（slate grey / olive moss / ruby+cyan accent）
  - 可读性优先：可走/不可走一眼分清
  - 模块化：同一套材质拼出复杂地图
- 不借：深色地城基调；我们要浅层更亮

### 04 · Mo Enen — Pixel Forest

- 链接：https://moenen.artstation.com/projects/yb3ay8
- 类型：侧视像素森林（氛围/色光参考）
- 借：
  - 森林的 3–4 阶绿色、冷暖阴影
  - 树冠/灌木的块面组织
  - 阳光穿过树叶的局部高光
- 不借：侧视构图；只借色光和植被密度

## 3. 两个付费 benchmark（不下载，只看方向）

### Nirox — Fantasy RPG Battle Arenas Top-Down

- 链接：https://nirox123.itch.io/fantasy-rpg-battle-arenas-top-down-complete-collection
- 价值：明确写了“spacious central combat zones / overhead perspective / surrounding detail”，和我们的 8×4 棋盘目标一致。
- 适合看：中心空地比例、边缘建筑/植被如何不挡战斗。

### Nyoki Studio — GBA-Style Pixel Art Battle Backgrounds

- 链接：https://nyoki-studio.itch.io/gba-style-pixel-art-battle-backgrounds
- 价值：1920×1280、中心 flat ground、底部留 UI 空间；分辨率/构图接近我们的 1920 目标。
- 适合看：大平地的明度控制、UI 区留白、边缘装饰密度。

## 4. 我建议的方向

### 方向 A：浅层林间空地（最稳）

- 中心：泥土地/短草，低细节，留 8×4 棋盘
- 边缘：树丛、蕨类、断墙、木栅栏、少量红/紫异色植被
- 光：左上暖阳，冷绿阴影
- 风险：容易做成“普通森林”，需要遗迹/公司标识做记忆点

### 方向 B：浅层遗迹入口（更有世界观）

- 中心：泥土 + 碎石 + 旧石板，低细节
- 边缘：断墙/拱门/青铜机械/公司封条/布幡
- 光：左上暖阳 + 局部青蓝魔法
- 风险：遗迹容易侵入棋盘，必须严格留出中心空地

### 方向 C：中层苔藓遗迹（后续层）

- 中心：湿泥/苔藓石，低细节
- 边缘：断墙、菌类、藤蔓、少量火把/青蓝光
- 光：裂隙光/黄昏，冷阴影
- 风险：和浅层地图色盘跨度大，需要单独 palette

## 5. 下一步

1. 你从 A / B / C 里选一个方向；
2. 再从 01–04 里选 1 张主参考 + 1 张辅参考；
3. 我按选定方向做 3 张灰盒/构图候选（不是终稿），先确认“中心空地 + 边缘层次”；
4. 构图过了再跑 Rika，避免直接生成又得到“大平泥地”。

---

*2026-12-02 建立。仅参考，不生成。*

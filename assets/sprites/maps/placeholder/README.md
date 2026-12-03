# LEGACY：棋盘 tileset 已停用

`board_tiles_128.png` 与 `board_tileset.tres` **只服务** `scenes/dev/map_layer_test.tscn`。

正式战斗（`scenes/battle/battle.tscn`）自 D9 起是 **「背景直用 + BoardView 覆盖层」**：

- 不铺 TileMap；
- 不画地砖；
- 不做 ±4% 棋盘格；
- `BoardView` 只负责 hover / 选中 / 不可放置描边与 `cell_clicked`。

只有改做程序化/随机地图时，才恢复 TileSet + autotile；
地砖管线见 `docs/art_tileset_pipeline.md`（同样已标 legacy）。

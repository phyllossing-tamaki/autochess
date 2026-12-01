@tool
extends EditorScript
## 扫描 *_frames/ 目录，生成 SpriteFrames + AnimatedSprite2D 场景。
##
## 用法：
##   1. 让 Godot 先导入 docs/rika-test 下的 PNG。
##   2. 在 Script 编辑器打开本文件，按需修改 ROOT_DIR / OUT_DIR。
##   3. Run（Ctrl+Shift+X）。
##
## 目录命名：
##   <character>_<action>_frames/         例如 paladin_idle_frames
##   <character>_<action>_<suffix>_frames 例如 paladin_attack_v1_0_frames
##   action 支持 idle / walk / run / jump / attack / cast / hit / die
##   同一个 character 的多个 action 会合并进一个 SpriteFrames。
##
## 输出：
##   OUT_DIR/<character>_sprite_frames.tres
##   OUT_DIR/<character>_view.tscn
##
## 也可以用环境变量覆盖：
##   RIKA_FRAMES_ROOT=res://docs/rika-test
##   RIKA_OUT_DIR=res://docs/rika-test/generated

const ROOT_DIR := "res://docs/rika-test"
const OUT_DIR := "res://docs/rika-test/generated"
const Builder := preload("res://tools/rika/sprite_frames_builder.gd")


func _run() -> void:
	var root := OS.get_environment("RIKA_FRAMES_ROOT")
	if root.is_empty():
		root = ROOT_DIR
	var out_dir := OS.get_environment("RIKA_OUT_DIR")
	if out_dir.is_empty():
		out_dir = OUT_DIR

	var builder := Builder.new()
	var generated: Array[Dictionary] = builder.build(root, out_dir)
	if generated.is_empty():
		push_warning("没有生成任何角色。检查目录命名和 PNG 是否已导入：" + root)

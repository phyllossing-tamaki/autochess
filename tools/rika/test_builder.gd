extends SceneTree
## 无头验证：
##   godot --headless --path . -s tools/rika/test_builder.gd
## 会重新扫描 docs/rika-test，生成 SpriteFrames/场景，并断言 paladin 的 5 套动作。

const ROOT := "res://docs/rika-test"
const OUT := "res://docs/rika-test/generated"


func _init() -> void:
	_run_test.call_deferred()


func _run_test() -> void:
	var builder_script: Script = load("res://tools/rika/sprite_frames_builder.gd")
	if builder_script == null:
		printerr("FAIL: 无法加载 builder")
		quit(1)
		return
	var builder = builder_script.new()
	var generated: Array[Dictionary] = builder.build(ROOT, OUT)
	if generated.is_empty():
		printerr("FAIL: 没有生成角色")
		quit(1)
		return

	var packed := ResourceLoader.load(
		OUT.path_join("paladin_view.tscn"),
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene
	if packed == null:
		printerr("FAIL: 无法加载 paladin_view.tscn")
		quit(1)
		return
	var root := packed.instantiate()
	var sprite := root.get_node_or_null("Sprite") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		printerr("FAIL: 场景里没有 Sprite/AnimatedSprite2D")
		root.free()
		quit(1)
		return

	var names := sprite.sprite_frames.get_animation_names()
	var expected := ["idle", "walk", "attack", "hit", "die"]
	var ok := true
	for action in expected:
		if not names.has(action):
			printerr("FAIL: 缺少动作 ", action)
			ok = false
		elif sprite.sprite_frames.get_frame_count(action) != 16:
			printerr("FAIL: %s 帧数 = %d（期望 16）" % [action, sprite.sprite_frames.get_frame_count(action)])
			ok = false
	if not sprite.sprite_frames.get_animation_loop("idle"):
		printerr("FAIL: idle 应该循环")
		ok = false
	if sprite.sprite_frames.get_animation_loop("attack"):
		printerr("FAIL: attack 不应该循环")
		ok = false
	if not is_equal_approx(sprite.sprite_frames.get_animation_speed("attack"), 20.0):
		printerr("FAIL: attack 应为 20fps")
		ok = false

	print("animations=", names)
	print("offset=", sprite.offset, " fps=", sprite.sprite_frames.get_animation_speed("idle"))
	print("PASS" if ok else "FAIL")
	root.free()
	packed = null
	builder = null
	await process_frame
	await process_frame
	quit(0 if ok else 1)

@tool
class_name RikaSpriteFramesBuilder
extends RefCounted
## 扫描 *_frames/ 目录，按角色合并动作，生成 SpriteFrames + AnimatedSprite2D 场景。
## 这个类不依赖 EditorScript，可在编辑器、headless 测试或其他工具里复用。

const FPS := 12.0
const ACTION_FPS := {
	"idle": 12.0,
	"walk": 16.0,
	"run": 16.0,
	"jump": 16.0,
	"attack": 20.0,
	"cast": 20.0,
	"hit": 24.0,
	"die": 12.0,
}
const LOOP_ACTIONS := ["idle", "walk", "run"]
const ACTION_ORDER := ["idle", "walk", "run", "jump", "attack", "cast", "hit", "die"]
const ACTION_ALIASES := {
	"death": "die",
	"defeated": "die",
	"dead": "die",
}


func build(root_dir: String, out_dir: String) -> Array[Dictionary]:
	var generated: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(root_dir):
		push_error("目录不存在：" + root_dir)
		return generated
	DirAccess.make_dir_recursive_absolute(out_dir)

	var folders := _scan_frames_dirs(root_dir)
	if folders.is_empty():
		push_warning("没有找到 *_frames/ 目录：" + root_dir)
		return generated

	# character -> { action -> [frame paths] }
	var groups: Dictionary = {}
	for folder in folders:
		var info := _parse_folder(folder)
		var character: String = info["character"]
		var action: String = info["action"]
		var frames := _frame_paths(folder)
		if frames.is_empty():
			push_warning("没有 frame_*.png：" + folder)
			continue
		if not groups.has(character):
			groups[character] = {}
		if groups[character].has(action):
			push_warning("动作重复，后者覆盖前者：%s / %s" % [character, action])
		groups[character][action] = frames

	for character in groups.keys():
		var result := _build_character(String(character), groups[character], out_dir)
		if not result.is_empty():
			generated.append(result)

	print("完成：%d 个角色，输出到 %s" % [generated.size(), out_dir])
	return generated


func _scan_frames_dirs(path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(path)
	if dir == null:
		return result
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := path.path_join(name)
		if dir.current_is_dir():
			if name.ends_with("_frames"):
				result.append(full)
			else:
				result.append_array(_scan_frames_dirs(full))
		name = dir.get_next()
	dir.list_dir_end()
	return result


func _parse_folder(path: String) -> Dictionary:
	var base := path.get_file()
	if base.ends_with("_frames"):
		base = base.trim_suffix("_frames")
	var tokens := base.split("_", false)
	var action := "idle"
	var action_index := -1
	for i in range(tokens.size() - 1, -1, -1):
		var token := String(tokens[i]).to_lower()
		if ACTION_ALIASES.has(token):
			token = ACTION_ALIASES[token]
		if token in ACTION_ORDER:
			action = token
			action_index = i
			break
	var character := base
	if action_index > 0:
		character = "_".join(tokens.slice(0, action_index))
	return {"character": character.to_snake_case(), "action": action}


func _frame_paths(path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(path)
	if dir == null:
		return result
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var ext := name.get_extension().to_lower()
		if name.begins_with("frame_") and ext in ["png", "webp", "jpg", "jpeg"]:
			result.append(path.path_join(name))
		name = dir.get_next()
	dir.list_dir_end()
	result.sort()
	return result


func _build_character(character: String, actions: Dictionary, out_dir: String) -> Dictionary:
	var keys: Array[String] = []
	for action in actions.keys():
		keys.append(action)
	keys.sort_custom(func(a: String, b: String) -> bool:
		return ACTION_ORDER.find(a) < ACTION_ORDER.find(b)
	)

	var textures_by_action: Dictionary = {}
	var frame_size := Vector2.ZERO
	for action in keys:
		var textures: Array[Texture2D] = []
		for path in actions[action]:
			var tex := ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
			if tex == null:
				push_warning("无法加载（可能还没导入）：" + path)
				continue
			if frame_size == Vector2.ZERO:
				frame_size = tex.get_size()
			elif tex.get_size() != frame_size:
				push_warning("帧尺寸不一致：%s %s != %s" % [path, tex.get_size(), frame_size])
			textures.append(tex)
		if not textures.is_empty():
			textures_by_action[action] = textures

	if textures_by_action.is_empty():
		push_warning("跳过角色（没有可用帧）：" + character)
		return {}

	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for action in keys:
		if not textures_by_action.has(action):
			continue
		var anim := StringName(action)
		sf.add_animation(anim)
		sf.set_animation_speed(anim, float(ACTION_FPS.get(action, FPS)))
		sf.set_animation_loop(anim, action in LOOP_ACTIONS)
		for tex in textures_by_action[action]:
			sf.add_frame(anim, tex)

	var slug := character.to_snake_case()
	var sf_path := out_dir.path_join(slug + "_sprite_frames.tres")
	var err := ResourceSaver.save(sf, sf_path)
	if err != OK:
		push_error("保存 SpriteFrames 失败：%s (%s)" % [sf_path, err])
		return {}

	var first_action: String = keys[0]
	if textures_by_action.has("idle"):
		first_action = "idle"

	var root := Node2D.new()
	root.name = character.to_pascal_case() + "View"
	root.set_meta("character", character)
	root.set_meta("frame_size", frame_size)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = sf
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(0, -frame_size.y * 0.5)
	sprite.animation = StringName(first_action)
	sprite.frame = 0
	sprite.autoplay = StringName(first_action)
	root.add_child(sprite)
	sprite.owner = root

	var packed := PackedScene.new()
	err = packed.pack(root)
	if err != OK:
		push_error("打包场景失败：%s (%s)" % [character, err])
		return {}
	var scene_path := out_dir.path_join(slug + "_view.tscn")
	err = ResourceSaver.save(packed, scene_path)
	if err != OK:
		push_error("保存场景失败：%s (%s)" % [scene_path, err])
		return {}

	print("生成 %s：%d 个动作，帧尺寸 %s -> %s, %s" % [
		character, textures_by_action.size(), frame_size, sf_path, scene_path
	])
	return {
		"character": character,
		"actions": textures_by_action.size(),
		"frame_size": frame_size,
		"sprite_frames": sf_path,
		"scene": scene_path,
	}

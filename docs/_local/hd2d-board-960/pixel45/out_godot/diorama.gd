extends Node3D
## pixel45 / v4：45° 像素风 HD-2D 场景（离线烘 960×540；运行时仍 2D）
## 改进：1 texel = 1 screen px 的 2.5D billboard（按深度补偿尺寸）、master64 色板贴图、无 MSAA、
## 紧凑露台/拱门/喷泉适配现有 960 HUD 顶栏、2D 棋盘由 Python 屏幕空间 1:1 重绘叠加。
## 运行参数（-- 后）：dusk  dump  pitch=43 fov=28 dist=36.5 tx=0 ty=-0.8 tz=-1.7

const TEX := "res://textures/"
const GROUND_TOP := 0.10
const BOARD_Y := 0.145

var pitch_deg := 43.0
var fov_deg := 28.0
var dist := 36.5
var target := Vector3(0.0, -0.8, -1.7)
var dusk := false
var dump_grid := false

var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var mats := {}
var sprite_mats := {}
var shadow_mat: StandardMaterial3D
var cam_pos: Vector3
var cam_fwd: Vector3
var cam_up: Vector3
var cam_right: Vector3
var focal_px := 1082.911


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "dusk" or a == "time=dusk":
			dusk = true
		elif a == "time=day":
			dusk = false
		elif a == "dump":
			dump_grid = true
		elif a.begins_with("pitch="):
			pitch_deg = float(a.get_slice("=", 1))
		elif a.begins_with("fov="):
			fov_deg = float(a.get_slice("=", 1))
		elif a.begins_with("dist="):
			dist = float(a.get_slice("=", 1))
		elif a.begins_with("tx="):
			target.x = float(a.get_slice("=", 1))
		elif a.begins_with("ty="):
			target.y = float(a.get_slice("=", 1))
		elif a.begins_with("tz="):
			target.z = float(a.get_slice("=", 1))
	_setup_camera_math()
	_build_env()
	_build_materials()
	_build_world()
	_build_camera()
	_build_lights()
	if dump_grid:
		_dump_projection()


func _setup_camera_math() -> void:
	var p := deg_to_rad(pitch_deg)
	cam_pos = target + Vector3(0.0, sin(p) * dist, cos(p) * dist)
	cam_fwd = (target - cam_pos).normalized()
	cam_right = Vector3(1.0, 0.0, 0.0)
	cam_up = cam_right.cross(cam_fwd).normalized()
	focal_px = 270.0 / tan(deg_to_rad(fov_deg * 0.5))


# ---------------------------------------------------------------- materials
func _tri(name: String, scale: float, tint := Color.WHITE, offset := Vector3.ZERO) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t := load(TEX + name) as Texture2D
	if t != null:
		m.albedo_texture = t
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)
	m.uv1_offset = offset
	m.albedo_color = tint
	m.roughness = 1.0
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _flat(color: Color, emit := Color.BLACK, energy := 0.0, rough := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = 0.0
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m


func _build_materials() -> void:
	# 3D 表面统一 ~32px/m（1 texel ≈ 1 屏幕像素），master64 限色贴图
	mats.paver = _tri("paver.png", 0.03125, Color(0.90, 0.89, 0.87), Vector3(0.5, 0.5, 0.5))
	mats.grass = _tri("grass.png", 0.03125, Color(0.78, 0.90, 0.80), Vector3(0.5, 0.5, 0.5))
	mats.grass_far = _tri("grass.png", 0.03125, Color(0.62, 0.76, 0.66), Vector3(0.3, 0.7, 0.2))
	mats.ruin = _tri("ruin.png", 0.03125, Color(0.92, 0.88, 0.78), Vector3(0.5, 0.5, 0.5))
	mats.ruin_dark = _tri("ruin.png", 0.03125, Color(0.62, 0.66, 0.62), Vector3(0.5, 0.5, 0.5))
	mats.wall = _tri("wall.png", 0.03125, Color(0.94, 0.89, 0.78), Vector3(0.2, 0.1, 0.3))
	mats.stone = _tri("wall.png", 0.03125, Color(0.78, 0.79, 0.72), Vector3(0.4, 0.25, 0.6))
	mats.trim = _tri("wall.png", 0.03125, Color(1.0, 0.93, 0.79), Vector3(0.7, 0.4, 0.1))
	mats.trim_dark = _tri("wall.png", 0.03125, Color(0.56, 0.60, 0.58), Vector3(0.1, 0.6, 0.4))
	mats.bark = _tri("bark.png", 0.03125, Color(0.86, 0.74, 0.58))
	mats.wood = _tri("bark.png", 0.03125, Color(0.70, 0.54, 0.38), Vector3(0.2, 0.4, 0.1))
	mats.gold_stone = _flat(Color("cfa055"), Color("8a6420"), 0.10, 0.8)
	if dusk:
		mats.water = _flat(Color("236070"), Color("194a63"), 0.25, 0.15)
		mats.water_hi = _flat(Color("498db5"), Color("3b7f9c"), 0.45, 0.1)
		mats.stream = _flat(Color("86e0ce"), Color("498db5"), 0.7, 0.1)
		mats.glow_warm = _flat(Color("facb68"), Color("e05239"), 1.8)
		mats.glow_cyan = _flat(Color("97f7d7"), Color("3b8f9a"), 1.4)
		mats.lily = _flat(Color("39755c"), Color("285454"), 0.05, 0.9)
	else:
		mats.water = _flat(Color("36628f"), Color("2a4342"), 0.05, 0.15)
		mats.water_hi = _flat(Color("5fa6c4"), Color("36628f"), 0.15, 0.1)
		mats.stream = _flat(Color("c7f2ea"), Color("5a9aa8"), 0.25, 0.1)
		mats.glow_warm = _flat(Color("facb68"), Color("e05239"), 1.0)
		mats.glow_cyan = _flat(Color("6fd8c8"), Color("2f7f8a"), 0.9)
		mats.lily = _flat(Color("5da75d"), Color("39755c"), 0.05, 0.9)
	mats.flower_white = _flat(Color("ede6d2"), Color("dac18e"), 0.06, 0.9)
	mats.flower_pink = _flat(Color("f2cbc7"), Color("d490b2"), 0.06, 0.9)
	mats.flower_gold = _flat(Color("facb68"), Color("cfa055"), 0.06, 0.9)
	shadow_mat = StandardMaterial3D.new()
	shadow_mat.albedo_texture = load(TEX + "shadow_dither.png") as Texture2D
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shadow_mat.albedo_color = Color(1, 1, 1, 0.9)


func _sprite_mat(path: String, flip := false, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [path, flip, tint]
	if sprite_mats.has(key):
		return sprite_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + path) as Texture2D
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.roughness = 1.0
	if flip:
		m.uv1_scale = Vector3(-1, 1, 1)
		m.uv1_offset = Vector3(1, 0, 0)
	sprite_mats[key] = m
	return m


# ---------------------------------------------------------------- primitives
func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_y := 0.0, rot_x := 0.0, rot_z := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = Vector3(rot_x, rot_y, rot_z)
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, seg := 8, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, pos: Vector3, radius: float, mat: Material, scale := Vector3.ONE, seg := 8, rings := 4) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = seg
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- 1:1 billboards
func _add_ground_shadow(parent: Node3D, base: Vector3, width_m: float, y_base := GROUND_TOP) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(width_m * 0.64, width_m * 0.24)
	mi.mesh = qm
	mi.material_override = shadow_mat
	mi.rotation_degrees = Vector3(-90, 0, 0)
	var off := Vector3(-0.10, 0.0, -0.05) if dusk else Vector3(0.10, 0.0, 0.05)
	mi.position = Vector3(base.x + off.x * width_m, y_base + 0.025, base.z + off.z * width_m)
	parent.add_child(mi)


func _foliage(sprite_name: String) -> String:
	return ("foliage_dusk/" if dusk else "foliage/") + sprite_name


func _add_billboard(parent: Node3D, base: Vector3, sprite_name: String, flip := false, tint := Color.WHITE, shadow := false, top_anchor := false, path_override := "") -> MeshInstance3D:
	var path := path_override if path_override != "" else _foliage(sprite_name)
	var tex := load(TEX + path) as Texture2D
	if tex == null:
		push_warning("missing texture " + path)
		return null
	var depth: float = maxf(1.0, (base - cam_pos).dot(cam_fwd))
	var w_world := float(tex.get_width()) / focal_px * depth
	var h_world := float(tex.get_height()) / focal_px * depth
	var p := deg_to_rad(pitch_deg)
	var up_plane := Vector3(0.0, cos(p), -sin(p))
	var qm := QuadMesh.new()
	qm.size = Vector2(w_world, h_world)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = _sprite_mat(path, flip, tint)
	mi.rotation_degrees = Vector3(-pitch_deg, 0, 0)
	if top_anchor:
		mi.position = base - up_plane * (h_world * 0.5)
	else:
		mi.position = base + up_plane * (h_world * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if shadow and not top_anchor:
		_add_ground_shadow(parent, base, w_world)
	return mi


func _add_screen_quad(path: String, cx: float, cy: float, wpx: float, hpx: float, depth: float) -> MeshInstance3D:
	# 屏幕空间 1:1 背景板（平行于相机近平面，depth 处宽高按 focal 反算）
	var tex := load(TEX + path) as Texture2D
	if tex == null:
		push_warning("missing texture " + path)
		return null
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(wpx / focal_px * depth, hpx / focal_px * depth)
	mi.mesh = qm
	mi.material_override = mat
	mi.rotation_degrees = Vector3(-pitch_deg, 0, 0)
	mi.position = cam_pos + cam_fwd * depth + cam_right * ((cx - 480.0) / focal_px * depth) + cam_up * ((270.0 - cy) / focal_px * depth)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _add_banner(parent: Node3D, top: Vector3, name_day: String, name_dusk: String, flip := false, tint := Color.WHITE) -> MeshInstance3D:
	var path := name_dusk if dusk else name_day
	return _add_billboard(parent, top, "", flip, tint, false, true, path)


# ---------------------------------------------------------------- props
func _add_lamp(parent: Node3D, pos: Vector3, h := 2.8) -> void:
	_add_box(parent, pos + Vector3(0, 0.10, 0), Vector3(0.36, 0.20, 0.36), mats.stone)
	_add_cyl(parent, pos + Vector3(0, h * 0.5, 0), 0.07, 0.11, h, mats.wood, 6)
	_add_box(parent, pos + Vector3(0, h - 0.10, 0), Vector3(0.30, 0.08, 0.30), mats.wood)
	_add_box(parent, pos + Vector3(0, h + 0.07, 0), Vector3(0.22, 0.26, 0.22), mats.glow_warm)
	_add_box(parent, pos + Vector3(0, h + 0.23, 0), Vector3(0.34, 0.09, 0.34), mats.trim_dark)
	_add_box(parent, pos + Vector3(0, h + 0.31, 0), Vector3(0.16, 0.08, 0.16), mats.trim_dark)
	var l := OmniLight3D.new()
	l.light_color = Color("ffc27a") if dusk else Color("ffd09a")
	l.light_energy = 2.0 if dusk else 0.9
	l.omni_range = 7.5 if dusk else 5.2
	l.omni_attenuation = 1.5
	l.position = pos + Vector3(0, h + 0.05, 0)
	parent.add_child(l)


func _add_urn(parent: Node3D, pos: Vector3, sf := 1.0) -> void:
	_add_box(parent, pos + Vector3(0, 0.22 * sf, 0), Vector3(0.54, 0.44, 0.54) * sf, mats.stone)
	_add_cyl(parent, pos + Vector3(0, 0.52 * sf, 0), 0.40 * sf, 0.27 * sf, 0.20 * sf, mats.trim, 8)
	_add_sphere(parent, pos + Vector3(0, 0.78 * sf, 0), 0.38 * sf, mats.stone, Vector3(1.0, 0.85, 1.0), 8, 4)
	for item in [[-0.16, 0.18, mats.flower_pink], [0.15, 0.20, mats.flower_white], [0.0, 0.12, mats.flower_gold], [0.22, 0.05, mats.flower_white]]:
		_add_sphere(parent, pos + Vector3(float(item[0]) * sf, 1.02 * sf + float(item[1]) * sf * 0.3, 0.04 * sf), 0.075 * sf, item[2], Vector3.ONE, 5, 3)


func _add_wall(parent: Node3D, a: Vector3, b: Vector3, h: float, thick: float, mat: Material) -> void:
	var c := (a + b) * 0.5
	var d := b - a
	var length := Vector2(d.x, d.z).length()
	var ang := rad_to_deg(atan2(d.x, d.z))
	_add_box(parent, Vector3(c.x, GROUND_TOP + h * 0.5, c.z), Vector3(thick, h, length), mat, ang)
	_add_box(parent, Vector3(c.x, GROUND_TOP + h + 0.06, c.z), Vector3(thick * 1.18, 0.12, length * 1.01), mats.stone, ang)
	for frac: float in [0.0, 1.0]:
		var p := a.lerp(b, frac)
		_add_box(parent, Vector3(p.x, GROUND_TOP + h * 0.54, p.z), Vector3(thick * 1.30, h + 0.10, 0.42), mat, ang)
		_add_box(parent, Vector3(p.x, GROUND_TOP + h + 0.08, p.z), Vector3(thick * 1.48 + 0.05, 0.12, 0.54), mats.trim, ang)


# ---------------------------------------------------------------- world
func _build_world() -> void:
	_build_terrain()
	_build_compact_terrace()
	_build_left_garden()
	_build_right_garden()
	_build_foreground()
	_build_trees()


func _build_terrain() -> void:
	var g := Node3D.new(); g.name = "Terrain"; add_child(g)
	_add_box(g, Vector3(0, -1.55, -3.0), Vector3(90, 0.30, 80), mats.grass_far)
	_add_box(g, Vector3(0, GROUND_TOP - 0.55, -0.5), Vector3(26.0, 1.10, 21.0), mats.paver)


func _build_compact_terrace() -> void:
	var g := Node3D.new(); g.name = "Backdrop"; add_child(g)
	var TT := 0.55
	var TZ0 := -6.9
	var TZ1 := -8.9
	var TX := 5.8
	# terrace body + front wall moldings
	_add_box(g, Vector3(0, (GROUND_TOP + TT) * 0.5, (TZ0 + TZ1) * 0.5), Vector3(TX * 2.0, TT - GROUND_TOP, TZ0 - TZ1), mats.paver)
	_add_box(g, Vector3(0, 0.32, TZ0 - 0.08), Vector3(TX * 2.0 + 0.3, 0.44, 0.22), mats.ruin)
	_add_box(g, Vector3(0, GROUND_TOP + 0.05, TZ0 - 0.08), Vector3(TX * 2.0 + 0.44, 0.10, 0.32), mats.stone)
	_add_box(g, Vector3(0, TT + 0.05, TZ0 - 0.05), Vector3(TX * 2.0 + 0.48, 0.11, 0.38), mats.trim)
	for sx: float in [-1.0, 1.0]:
		_add_box(g, Vector3(sx * (TX + 0.08), 0.32, (TZ0 + TZ1) * 0.5), Vector3(0.22, 0.44, TZ0 - TZ1), mats.ruin)
		_add_box(g, Vector3(sx * (TX + 0.08), TT + 0.05, (TZ0 + TZ1) * 0.5), Vector3(0.34, 0.12, TZ0 - TZ1 + 0.12), mats.trim)
	# two bigger inset wall plaques (left/right of stairs)
	for px: float in [-4.35, 4.35]:
		_add_box(g, Vector3(px, 0.33, TZ0 + 0.035), Vector3(1.0, 0.24, 0.03), mats.ruin_dark)
		_add_box(g, Vector3(px, 0.47, TZ0 + 0.05), Vector3(1.14, 0.06, 0.06), mats.trim)
		_add_box(g, Vector3(px, 0.19, TZ0 + 0.05), Vector3(1.14, 0.06, 0.06), mats.trim)
		var md := _add_cyl(g, Vector3(px, 0.33, TZ0 + 0.075), 0.12, 0.12, 0.04, mats.gold_stone, 8)
		md.rotation_degrees = Vector3(90, 0, 0)
	# 3 steps (width 3.6m)
	for i in 3:
		var top := GROUND_TOP + 0.15 * float(i + 1)
		var zf := -5.75 - 0.38 * float(i)
		var zc := zf - 0.19
		_add_box(g, Vector3(0, (GROUND_TOP + top) * 0.5, zc), Vector3(3.6, top - GROUND_TOP, 0.39), mats.paver)
		_add_box(g, Vector3(0, top + 0.015, zc), Vector3(3.68, 0.035, 0.42), mats.trim)
		for sx: float in [-1.0, 1.0]:
			_add_box(g, Vector3(sx * 1.95, GROUND_TOP + (top - GROUND_TOP) * 0.5 + 0.08, zc), Vector3(0.30, top - GROUND_TOP + 0.16, 0.42), mats.ruin)
			_add_box(g, Vector3(sx * 1.95, top + 0.16, zc), Vector3(0.38, 0.06, 0.46), mats.trim)
	# stair side newel posts + urns
	for sx: float in [-1.0, 1.0]:
		_add_box(g, Vector3(sx * 2.42, GROUND_TOP + 0.38, -5.72), Vector3(0.34, 0.76, 0.34), mats.stone)
		_add_box(g, Vector3(sx * 2.42, GROUND_TOP + 0.80, -5.72), Vector3(0.44, 0.10, 0.44), mats.trim)
		_add_urn(g, Vector3(sx * 2.42, GROUND_TOP + 0.86, -5.72), 0.62)
		_add_urn(g, Vector3(sx * 5.15, TT, -7.05), 0.72)
	# fountain (local holder scaled 0.74), in front of raised arch niche
	_build_fountain(g, Vector3(0, TT, -7.78), 0.74)
	# arch behind fountain (top y≈70 → 完整落在 HUD 顶栏 y60 以下)
	var AZ := -8.55
	_add_box(g, Vector3(0, TT + 1.35, AZ - 0.30), Vector3(4.35, 2.35, 0.12), mats.ruin_dark)
	for sx: float in [-1.0, 1.0]:
		var bx := sx * 2.45
		_add_box(g, Vector3(bx, TT + 0.10, AZ), Vector3(0.82, 0.20, 0.82), mats.stone)
		_add_box(g, Vector3(bx, TT + 0.24, AZ), Vector3(0.70, 0.08, 0.70), mats.trim)
		_add_box(g, Vector3(bx, TT + 0.28 + 0.875, AZ), Vector3(0.58, 1.75, 0.58), mats.wall)
		_add_box(g, Vector3(bx, TT + 0.28 + 0.78, AZ + 0.315), Vector3(0.23, 1.30, 0.05), mats.trim)
		_add_box(g, Vector3(bx, TT + 2.10, AZ), Vector3(0.74, 0.14, 0.74), mats.trim)
		_add_box(g, Vector3(bx, TT + 2.205, AZ), Vector3(0.88, 0.13, 0.88), mats.wall)
	_add_box(g, Vector3(0, TT + 2.43, AZ), Vector3(5.75, 0.32, 0.76), mats.ruin)
	_add_box(g, Vector3(0, TT + 2.62, AZ), Vector3(5.96, 0.10, 0.88), mats.trim)
	_add_box(g, Vector3(0, TT + 2.42, AZ + 0.39), Vector3(0.46, 0.44, 0.07), mats.trim)
	var km := _add_cyl(g, Vector3(0, TT + 2.42, AZ + 0.44), 0.17, 0.17, 0.05, mats.gold_stone, 8)
	km.rotation_degrees = Vector3(90, 0, 0)
	_add_box(g, Vector3(2.20, TT + 2.74, AZ + 0.06), Vector3(0.60, 0.20, 0.54), mats.ruin, 10.0, 0, -9.0)
	# outer columns
	for item in [[-4.70, 1.45, false], [4.70, 1.20, true]]:
		var cx: float = item[0]
		var shaft_h: float = item[1]
		var broken: bool = item[2]
		var cz := -8.15
		_add_box(g, Vector3(cx, TT + 0.10, cz), Vector3(0.74, 0.20, 0.74), mats.stone)
		_add_box(g, Vector3(cx, TT + 0.24, cz), Vector3(0.62, 0.08, 0.62), mats.trim)
		_add_cyl(g, Vector3(cx, TT + 0.28 + shaft_h * 0.5, cz), 0.20, 0.245, shaft_h, mats.stone, 10)
		if broken:
			_add_box(g, Vector3(cx + 0.03, TT + 0.30 + shaft_h, cz), Vector3(0.44, 0.20, 0.40), mats.stone, 14, 10, 8)
		else:
			_add_cyl(g, Vector3(cx, TT + 0.28 + shaft_h + 0.07, cz), 0.31, 0.21, 0.14, mats.trim, 10)
			_add_box(g, Vector3(cx, TT + 0.28 + shaft_h + 0.20, cz), Vector3(0.68, 0.12, 0.68), mats.trim)
	# braziers on terrace sides
	for sx: float in [-1.0, 1.0]:
		var bp := Vector3(sx * 3.35, TT, -7.12)
		_add_box(g, bp + Vector3(0, 0.24, 0), Vector3(0.42, 0.48, 0.42), mats.stone)
		_add_cyl(g, bp + Vector3(0, 0.56, 0), 0.28, 0.17, 0.16, mats.trim, 8)
		_add_sphere(g, bp + Vector3(0, 0.74, 0), 0.16, mats.glow_warm, Vector3(1.0, 1.25, 1.0), 7, 4)
		var l := OmniLight3D.new()
		l.light_color = Color("ffb672") if dusk else Color("ffca90")
		l.light_energy = 1.7 if dusk else 0.55
		l.omni_range = 5.0 if dusk else 3.2
		l.omni_attenuation = 1.5
		l.position = bp + Vector3(0, 0.90, 0)
		g.add_child(l)
	# ivy + banners (1:1 sprites)
	_add_billboard(g, Vector3(-2.12, TT + 2.56, AZ + 0.34), "ivy_b_64.png", false, Color(0.88, 0.95, 0.82), false, true)
	_add_billboard(g, Vector3(2.16, TT + 2.52, AZ + 0.34), "ivy_b_48.png", true, Color(0.88, 0.95, 0.82), false, true)
	_add_billboard(g, Vector3(-4.48, TT + 1.92, -7.74), "ivy_48.png", true, Color(0.86, 0.93, 0.80), false, true)
	_add_billboard(g, Vector3(4.52, TT + 1.66, -7.74), "ivy_b_38.png", false, Color(0.86, 0.93, 0.80), false, true)
	_add_billboard(g, Vector3(-5.42, TT + 0.20, TZ0 - 0.24), "ivy_36.png", false, Color(0.84, 0.92, 0.78), false, true)
	_add_billboard(g, Vector3(5.22, TT + 0.20, TZ0 - 0.24), "ivy_36.png", true, Color(0.84, 0.92, 0.78), false, true)
	_add_banner(g, Vector3(-4.70, TT + 1.88, -7.70), "banner_vertical.png", "banner_vertical_dusk.png")
	_add_banner(g, Vector3(4.70, TT + 1.90, -7.70), "banner_vertical.png", "banner_vertical_dusk.png", true)


func _build_fountain(parent: Node3D, base: Vector3, sf: float) -> void:
	var f := Node3D.new()
	f.position = base
	f.scale = Vector3(sf, sf, sf)
	parent.add_child(f)
	_add_cyl(f, Vector3(0, 0.07, 0), 2.06, 2.13, 0.14, mats.stone, 10)
	_add_cyl(f, Vector3(0, 0.24, 0), 1.72, 1.78, 0.48, mats.stone, 10)
	_add_cyl(f, Vector3(0, 0.47, 0), 1.80, 1.84, 0.10, mats.trim, 10)
	_add_cyl(f, Vector3(0, 0.50, 0), 1.58, 1.64, 0.10, mats.wall, 10)
	_add_cyl(f, Vector3(0, 0.54, 0), 1.36, 1.36, 0.06, mats.water, 14)
	_add_cyl(f, Vector3(0, 0.585, 0), 1.40, 1.40, 0.04, mats.water_hi, 14)
	for item in [[0.0, 1.78], [-1.22, 1.78], [1.22, 1.78]]:
		var mx: float = item[0]
		var mz: float = sqrt(maxf(0.04, 1.78 * 1.78 - mx * mx)) - 0.015
		var md1 := _add_cyl(f, Vector3(mx, 0.25, mz), 0.21, 0.21, 0.07, mats.gold_stone, 8)
		md1.rotation_degrees = Vector3(90, -rad_to_deg(asin(mx / 1.78)) * 0.55, 0)
	_add_cyl(f, Vector3(0, 0.65, 0), 0.42, 0.52, 0.18, mats.trim, 10)
	_add_cyl(f, Vector3(0, 1.28, 0), 0.20, 0.30, 1.15, mats.stone, 10)
	_add_cyl(f, Vector3(0, 1.36, 0), 0.33, 0.36, 0.10, mats.trim, 10)
	_add_cyl(f, Vector3(0, 1.76, 0), 0.22, 0.32, 0.16, mats.trim, 10)
	_add_cyl(f, Vector3(0, 1.92, 0), 0.88, 0.22, 0.26, mats.wall, 12)
	_add_cyl(f, Vector3(0, 2.05, 0), 0.92, 0.86, 0.08, mats.trim, 12)
	_add_cyl(f, Vector3(0, 2.09, 0), 0.72, 0.72, 0.05, mats.water, 14)
	for sp in [[0.52, 0.52], [0.52, -0.52], [-0.52, 0.52], [-0.52, -0.52]]:
		var sx2: float = sp[0]
		var sz2: float = sp[1]
		_add_cyl(f, Vector3(sx2, 1.33, sz2), 0.035, 0.055, 1.36, mats.stream, 6)
		_add_sphere(f, Vector3(sx2, 0.66, sz2), 0.10, mats.stream, Vector3(1.0, 0.32, 1.0), 6, 3)
	_add_cyl(f, Vector3(0, 2.17, 0), 0.22, 0.30, 0.14, mats.trim, 8)
	_add_cyl(f, Vector3(0, 2.32, 0), 0.10, 0.17, 0.26, mats.stone, 8)
	_add_cyl(f, Vector3(0, 2.47, 0), 0.14, 0.14, 0.06, mats.gold_stone, 8)
	_add_sphere(f, Vector3(0, 2.78, 0), 0.24, mats.glow_cyan, Vector3(1.0, 1.20, 1.0), 8, 5)
	_add_cyl(f, Vector3(0.78, 0.62, 0.46), 0.22, 0.22, 0.025, mats.lily, 8)
	_add_cyl(f, Vector3(-0.82, 0.62, 0.52), 0.17, 0.17, 0.025, mats.lily, 8)
	_add_sphere(f, Vector3(0.78, 0.67, 0.46), 0.07, mats.flower_pink, Vector3.ONE, 5, 3)
	_add_sphere(f, Vector3(-0.82, 0.67, 0.52), 0.06, mats.flower_white, Vector3.ONE, 5, 3)
	var cyan := OmniLight3D.new()
	cyan.light_color = Color("7ff2e0") if dusk else Color("9ae8dc")
	cyan.light_energy = 2.3 if dusk else 1.15
	cyan.omni_range = 6.4 if dusk else 4.6
	cyan.omni_attenuation = 1.6
	cyan.position = base + Vector3(0, 2.58 * sf, 0)
	parent.add_child(cyan)


func _build_left_garden() -> void:
	var g := Node3D.new(); g.name = "LeftGarden"; add_child(g)
	# left topiary/flower billboards along the side (screen x ≈ 100–190 raw; under left UI in mock)
	var items := [
		[-11.0, -5.8, "hedge_64.png", false, 0.86, 0.93, 0.82],
		[-11.4, -3.9, "bush_flower_b_60.png", false, 0.92, 0.97, 0.86],
		[-11.1, -1.9, "hedge_b_56.png", true, 0.86, 0.93, 0.82],
		[-11.3, 0.6, "bush_flower_50.png", true, 0.92, 0.97, 0.86],
	]
	for it in items:
		_add_billboard(g, Vector3(it[0], GROUND_TOP, it[1]), str(it[2]), bool(it[3]), Color(it[4], it[5], it[6]), true)
	# oval basin pond
	var px := -10.95
	var pz := 4.15
	var basin := _add_cyl(g, Vector3(px, GROUND_TOP + 0.15, pz), 1.72, 1.78, 0.30, mats.stone, 12)
	basin.scale = Vector3(0.92, 1.0, 1.36)
	var water_mi := _add_cyl(g, Vector3(px, GROUND_TOP + 0.315, pz), 1.50, 1.50, 0.05, mats.water, 14)
	water_mi.scale = Vector3(0.92, 1.0, 1.36)
	for i in 12:
		var a := float(i) * TAU / 12.0
		var bp := Vector3(px + cos(a) * 1.66 * 0.92, GROUND_TOP + 0.34, pz + sin(a) * 1.66 * 1.36)
		_add_box(g, bp, Vector3(0.56, 0.26, 0.38), mats.stone, -rad_to_deg(a) + 90.0)
	for item in [[-0.35, -0.9], [0.4, 0.2], [-0.1, 0.9]]:
		var lp := Vector3(px + float(item[0]), GROUND_TOP + 0.35, pz + float(item[1]))
		_add_cyl(g, lp, 0.24, 0.24, 0.03, mats.lily, 8)
		_add_sphere(g, lp + Vector3(0.05, 0.05, 0.0), 0.07, mats.flower_white if item[1] > 0 else mats.flower_pink, Vector3.ONE, 5, 3)
	_add_box(g, Vector3(px - 0.2, GROUND_TOP + 0.34, pz - 0.2), Vector3(0.65, 0.02, 0.09), mats.water_hi, 12.0)
	_add_box(g, Vector3(px + 0.25, GROUND_TOP + 0.34, pz + 0.4), Vector3(0.50, 0.02, 0.08), mats.water_hi, -18.0)
	_add_lamp(g, Vector3(-10.5, GROUND_TOP, -4.85), 2.9)
	_add_urn(g, Vector3(-10.45, GROUND_TOP, 0.95), 0.95)


func _build_right_garden() -> void:
	var g := Node3D.new(); g.name = "RightGarden"; add_child(g)
	# simple low broken wall (continuous, no staircase blocks)
	_add_wall(g, Vector3(12.35, 0, -7.4), Vector3(12.35, 0, -4.3), 1.55, 0.54, mats.ruin)
	_add_wall(g, Vector3(12.35, 0, 0.8), Vector3(12.35, 0, 4.4), 1.35, 0.54, mats.ruin)
	# 2.5D sprites: statue, bench, barrel+crate, flowering bushes
	_add_billboard(g, Vector3(10.95, GROUND_TOP, -1.75), "statue_76.png", false, Color(0.98, 0.98, 0.94), true)
	_add_billboard(g, Vector3(11.05, GROUND_TOP, 1.35), "bench_48.png", false, Color(0.97, 0.99, 0.94), true)
	_add_billboard(g, Vector3(11.15, GROUND_TOP, -4.35), "barrel_crate_46.png", false, Color(0.97, 0.99, 0.94), true)
	_add_billboard(g, Vector3(10.35, GROUND_TOP, 5.35), "bush_flower_b_60.png", true, Color(0.94, 0.98, 0.88), true)
	_add_billboard(g, Vector3(11.65, GROUND_TOP, 4.25), "hedge_b_44.png", true, Color(0.88, 0.94, 0.84), true)
	_add_billboard(g, Vector3(12.05, GROUND_TOP, -6.9), "ivy_b_48.png", true, Color(0.92, 0.97, 0.86), false, true)
	var sl := OmniLight3D.new()
	sl.light_color = Color("ffc37a") if dusk else Color("ffcf8a")
	sl.light_energy = 1.0 if dusk else 0.4
	sl.omni_range = 4.0 if dusk else 2.6
	sl.omni_attenuation = 1.6
	sl.position = Vector3(11.32, GROUND_TOP + 1.72, -1.42)
	g.add_child(sl)
	_add_sphere(g, Vector3(11.32, GROUND_TOP + 1.68, -1.48), 0.035, mats.glow_warm, Vector3.ONE, 5, 3)
	_add_lamp(g, Vector3(10.5, GROUND_TOP, -4.85), 2.9)
	_add_urn(g, Vector3(10.55, GROUND_TOP, 4.25), 0.90)


func _build_foreground() -> void:
	var g := Node3D.new(); g.name = "Foreground"; add_child(g)
	# front hedges/bushes (1:1 billboards; mostly hidden by bench/shop in HUD mock, visible in raw bg)
	var front := [
		[-8.9, 6.5, "hedge_b_56.png", false],
		[-7.4, 7.0, "bush_flower_b_60.png", false],
		[-6.1, 6.6, "hedge_64.png", false],
		[6.0, 6.6, "hedge_64.png", true],
		[7.35, 7.0, "bush_flower_b_60.png", true],
		[8.85, 6.5, "hedge_b_56.png", true],
		[-11.45, 7.8, "bush_flower_66.png", false],
		[11.45, 7.75, "bush_flower_b_60.png", true],
		[-9.7, 8.6, "hedge_64.png", true],
		[9.75, 8.55, "hedge_64.png", false],
	]
	for it in front:
		_add_billboard(g, Vector3(it[0], GROUND_TOP, it[1]), str(it[2]), bool(it[3]), Color(0.94, 0.98, 0.90), true)
	_add_lamp(g, Vector3(-6.2, GROUND_TOP, 5.2), 2.7)
	_add_lamp(g, Vector3(6.2, GROUND_TOP, 5.2), 2.7)


func _build_trees() -> void:
	var g := Node3D.new(); g.name = "Trees"; add_child(g)
	# 1:1 屏幕像素远景林墙（替代原来的平面色块 backdrop）
	_add_screen_quad("forest_wall.png", 480.0, 60.0, 960.0, 150.0, 52.0)
	# 后排密林（填 gap，冷色后退）
	var far2 := [
		[-15.2, -12.2, "conifer_b_176.png", true, 0.46, 0.60, 0.62],
		[-12.6, -12.0, "tree_round_b_184.png", false, 0.48, 0.62, 0.62],
		[-9.8, -12.3, "conifer_b_176.png", false, 0.46, 0.60, 0.62],
		[-6.9, -12.0, "tree_round_196.png", true, 0.48, 0.62, 0.62],
		[-3.7, -12.3, "conifer_184.png", true, 0.46, 0.60, 0.62],
		[-0.5, -12.1, "tree_round_b_184.png", false, 0.48, 0.62, 0.62],
		[2.9, -12.3, "conifer_b_176.png", false, 0.46, 0.60, 0.62],
		[6.0, -12.0, "tree_round_196.png", false, 0.48, 0.62, 0.62],
		[9.2, -12.2, "conifer_184.png", true, 0.46, 0.60, 0.62],
		[12.3, -12.0, "tree_round_b_184.png", true, 0.48, 0.62, 0.62],
		[15.1, -12.2, "conifer_b_176.png", false, 0.46, 0.60, 0.62],
	]
	for it in far2:
		_add_billboard(g, Vector3(it[0], -1.4, it[1]), str(it[2]), bool(it[3]), Color(it[4], it[5], it[6]))
	var far := [
		# x, z, sprite, flip, tint
		[-16.6, -8.0, "conifer_b_176.png", false, 0.66, 0.78, 0.76],
		[-14.0, -10.2, "tree_round_168.png", false, 0.72, 0.82, 0.78],
		[-11.6, -10.7, "conifer_130.png", true, 0.72, 0.82, 0.78],
		[-8.4, -10.9, "tree_round_b_156.png", false, 0.72, 0.82, 0.78],
		[-5.2, -11.2, "conifer_176.png", false, 0.68, 0.79, 0.76],
		[-2.2, -11.0, "tree_round_118.png", true, 0.74, 0.84, 0.80],
		[1.4, -10.9, "tree_round_b_130.png", false, 0.74, 0.84, 0.80],
		[4.4, -11.2, "conifer_b_148.png", true, 0.70, 0.80, 0.78],
		[7.5, -10.7, "tree_round_142.png", false, 0.72, 0.82, 0.78],
		[10.7, -10.5, "conifer_156.png", false, 0.70, 0.80, 0.77],
		[13.7, -10.3, "tree_round_b_168.png", true, 0.72, 0.82, 0.78],
		[16.4, -8.3, "conifer_176.png", true, 0.66, 0.78, 0.76],
	]
	for it in far:
		_add_billboard(g, Vector3(it[0], -1.1, it[1]), str(it[2]), bool(it[3]), Color(it[4], it[5], it[6]))
	# near arch big trees
	var near := [
		[-9.75, -6.55, "tree_round_b_184.png", false, 0.89, 0.97, 0.88],
		[9.85, -6.60, "tree_round_196.png", false, 0.89, 0.97, 0.88],
		[-12.55, -8.35, "conifer_b_176.png", false, 0.84, 0.93, 0.87],
		[12.45, -8.45, "conifer_184.png", true, 0.84, 0.93, 0.87],
		[-13.85, -3.05, "tree_round_b_156.png", true, 0.84, 0.93, 0.85],
		[13.85, -3.15, "tree_round_168.png", false, 0.84, 0.93, 0.85],
	]
	for it in near:
		_add_billboard(g, Vector3(it[0], GROUND_TOP, it[1]), str(it[2]), bool(it[3]), Color(it[4], it[5], it[6]), true)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = fov_deg
	cam.near = 0.5
	cam.far = 220.0
	add_child(cam)
	var p := deg_to_rad(pitch_deg)
	cam.position = target + Vector3(0.0, sin(p) * dist, cos(p) * dist)
	cam.look_at(target, Vector3.UP)
	cam.current = true


func _build_lights() -> void:
	sun = DirectionalLight3D.new()
	if dusk:
		sun.rotation_degrees = Vector3(-26.0, 38.0, 0.0)
		sun.light_color = Color("ffb070")
		sun.light_energy = 1.08
	else:
		sun.rotation_degrees = Vector3(-50.0, 28.0, 0.0)
		sun.light_color = Color("ffe4bc")
		sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.0
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-38.0, 142.0, 0.0)
	rim.light_color = Color("7ea2e2") if dusk else Color("9fc8c8")
	rim.light_energy = 0.36 if dusk else 0.16
	rim.shadow_enabled = false
	add_child(rim)


func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_light_affect = 0.30
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_energy = 1.0
	env.fog_depth_curve = 1.3
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	if dusk:
		env.background_color = Color("141b2c")
		env.ambient_light_color = Color("7488bc")
		env.ambient_light_energy = 0.42
		env.tonemap_exposure = 0.92
		env.glow_intensity = 0.30
		env.glow_bloom = 0.015
		env.glow_hdr_threshold = 1.18
		env.ssao_intensity = 1.45
		env.fog_light_color = Color("5f74a0")
		env.fog_density = 0.20
		env.fog_depth_begin = 30.0
		env.fog_depth_end = 74.0
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.0
	else:
		env.background_color = Color("1c322c")
		env.ambient_light_color = Color("a6c2d2")
		env.ambient_light_energy = 0.38
		env.tonemap_exposure = 0.80
		env.glow_intensity = 0.06
		env.glow_bloom = 0.0
		env.glow_hdr_threshold = 1.5
		env.ssao_intensity = 1.45
		env.fog_light_color = Color("a6c4bb")
		env.fog_density = 0.12
		env.fog_depth_begin = 34.0
		env.fog_depth_end = 80.0
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _dump_projection() -> void:
	var y := BOARD_Y + 0.02
	var corners := {}
	var centers := {}
	for r in range(5):
		for c in range(9):
			var p := cam.unproject_position(Vector3(-8.0 + c * 2.0, y, -4.0 + r * 2.0))
			corners["%d,%d" % [c, r]] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]
	for r in range(4):
		for c in range(8):
			var p := cam.unproject_position(Vector3(-7.0 + c * 2.0, y, -3.0 + r * 2.0))
			centers["%d,%d" % [c, r]] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]
	var data := {
		"size": [960, 540],
		"camera": {"name": "pixel45_safe", "pitch_deg": pitch_deg, "fov_deg": fov_deg, "distance": dist,
			"target": [target.x, target.y, target.z],
			"position": [snappedf(cam.position.x, 0.001), snappedf(cam.position.y, 0.001), snappedf(cam.position.z, 0.001)]},
		"board": {"origin_world": [-8.0, y, -4.0], "cell_world": 2.0, "cols": 8, "rows": 4},
		"plane_y": y,
		"corners": corners,
		"centers": centers,
	}
	var f := FileAccess.open("res://grid_projection_safe.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
		print("dumped res://grid_projection_safe.json")

class_name RunMaps
extends RefCounted
## 地图（纯逻辑）：每段随机进 1 张，地图和它的 Boss 都按本局种子在进段时定好。
## 数据：data/maps.json。对手批次 = 地图的 pool + 下划线 + 路线那一格的 pool，例如 cellar_a。


static func row(id: String) -> Dictionary:
	return RuleData.index("maps").get(id, {})


static func in_stage(stage: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for map: Dictionary in RuleData.table("maps"):
		if int(map.get("stage", 0)) == stage:
			out.append(map)
	return out


## 这一段抽到哪张图；这一段还没有地图时返回空。
static func pick(run_seed: int, stage: int) -> String:
	var maps := in_stage(stage)
	return "" if maps.is_empty() else str(maps[posmod(RunRoute.map_seed(run_seed, stage), maps.size())]["id"])


## 这张图的 Boss 抽到哪一个（encounters 的 id）。
static func pick_boss(run_seed: int, stage: int, map_id: String) -> String:
	var bosses: Array = row(map_id).get("bosses", [])
	return "" if bosses.is_empty() else str(bosses[posmod(RunRoute.boss_seed(run_seed, stage), bosses.size())])


## 旧存档没有记地图和 Boss 时用的默认值：这一段的第 1 张图、图里的第 1 个 Boss。
static func default_map(stage: int) -> String:
	var maps := in_stage(stage)
	return "" if maps.is_empty() else str(maps[0]["id"])


static func default_boss(map_id: String) -> String:
	var bosses: Array = row(map_id).get("bosses", [])
	return "" if bosses.is_empty() else str(bosses[0])


## 路线那一格的批次在这张图里叫什么；没有地图就照原样。
static func pool(map_id: String, tier_pool: String) -> String:
	var map := row(map_id)
	return tier_pool if map.is_empty() else "%s_%s" % [map["pool"], tier_pool]


## 选路卡上的痕迹；这张图没有这类怪（旧存档的队伍）时返回空。
static func trace(map_id: String, theme: String, pick_seed: int) -> String:
	var lines: Array = (row(map_id).get("traces", {}) as Dictionary).get(theme, [])
	return "" if lines.is_empty() else str(lines[posmod(pick_seed, lines.size())])


static func tint(map_id: String) -> Color:
	return Color.from_string(str(row(map_id).get("tint", "")), Color.WHITE)


# ---------------------------------------------------------------------------
# 数据校验（validate_data.gd 与单测共用）
# ---------------------------------------------------------------------------

static func check_data(maps: Array, encounters: Array, monsters: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var teams: Dictionary = {}
	for enc: Dictionary in encounters:
		teams[str(enc.get("id", ""))] = enc
	var pools: Dictionary = {}
	for map: Dictionary in maps:
		var mid := str(map.get("id", ""))
		var pool_name := str(map.get("pool", ""))
		if pools.has(pool_name):
			errors.append("[maps] %s 的 pool 和别的图重复：%s" % [mid, pool_name])
		pools[pool_name] = true
		var themes: Array = map.get("themes", [])
		var elites: Array = map.get("elites", [])
		var bosses: Array = map.get("bosses", [])
		for list: Array in [themes, elites, bosses]:
			if list.size() != 3 or list.any(func(v: Variant) -> bool: return list.count(v) > 1):
				errors.append("[maps] %s 的怪类、精英怪、Boss 都要正好 3 个不重复的：%s" % [mid, list])
		if not Color.html_is_valid(str(map.get("tint", ""))):
			errors.append("[maps] %s 的 tint 不是颜色：%s" % [mid, map.get("tint", "")])
		for theme: String in themes:
			var lines: Variant = (map.get("traces", {}) as Dictionary).get(theme, [])
			if not (lines is Array) or (lines as Array).size() < 2:
				errors.append("[maps] %s 的 %s 至少要 2 句痕迹" % [mid, theme])
		for elite: String in elites:
			var elite_row: Dictionary = monsters.get(elite, {})
			if str(elite_row.get("tags", "")) != "精英" or not themes.has(str(elite_row.get("race", ""))):
				errors.append("[maps] %s 的 elites 不是这几类怪的精英：%s" % [mid, elite])
		for boss: String in bosses:
			var enc: Dictionary = teams.get(boss, {})
			var specs: Array = enc.get("units", [])
			var lead: Dictionary = monsters.get(str(specs[0]["id"]), {}) if not specs.is_empty() else {}
			if str(enc.get("pool", "")) != pool_name + "_boss" or str(lead.get("tags", "")) != "Boss" \
					or not MonsterRules.BOSS_SKILLS.has(str(lead.get("skill_id", ""))):
				errors.append("[maps] %s 的 Boss 队伍不对：%s" % [mid, boss])
		for enc: Dictionary in encounters:
			var enc_pool := str(enc.get("pool", ""))
			if not enc_pool.begins_with(pool_name + "_") or enc_pool == pool_name + "_boss":
				continue
			if not themes.has(str(enc.get("theme", ""))) or not elites.has(str(enc.get("elite", ""))):
				errors.append("[maps] %s 里混进了别的怪类或精英：%s" % [mid, enc.get("id", "")])
	return errors

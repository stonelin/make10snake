extends Node

## 持久化存档管理器（脏标记防抖合并写盘 + 原子写入 + 皮肤/背景换肤 + 分模式无尽快照 + 护眼限时休息 + 独立排行榜）

signal achievement_unlocked(achievement: AchievementData)
signal skin_unlocked(skin: SkinData)
signal fruit_book_updated(fruit_id: int, tier: int)

const SAVE_PATH: String = "user://save_data.json"
const SAVE_TMP_PATH: String = "user://save_data.json.tmp"
const DEBOUNCE_SEC: float = 1.0
const ENDLESS_LIMIT_SEC: float = 600.0
const REST_COOLDOWN_SEC: int = 300

var data: Dictionary = {}
var _dirty: bool = false
var _flush_timer: float = 0.0


func _ready() -> void:
	load_save()


func _process(delta: float) -> void:
	if _dirty:
		_flush_timer += delta
		if _flush_timer >= DEBOUNCE_SEC:
			flush_save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _dirty:
			flush_save()


func _make_default_data() -> Dictionary:
	var fruit_counts: Dictionary = {}
	for i: int in range(1, 10):
		fruit_counts[str(i)] = 0

	var weakness_slots: Dictionary = {}
	for i: int in range(1, 10):
		weakness_slots[str(i)] = {
			"attempts": 0,
			"wrong_count": 0,
			"avg_time_ms": 3000.0,
			"fast_streak": 0,
		}

	var boards: Dictionary = {}
	for item: Array in GameManager.LEADERBOARD_MODES:
		boards[String(item[0])] = []

	return {
		"version": 3,
		"ftue_done": false,
		"equipped_skin": "candy_snake",
		"equipped_bg": "orchard",
		"unlocked_skins": ["candy_snake"],
		"unlocked_achievements": [],
		"max_unlocked_stage": 1,
		"stage_stars": {},
		"fruit_counts": fruit_counts,
		"weakness_slots": weakness_slots,
		"weakness_medals": 0,
		"endless_snapshot": {},
		"endless_snapshots": {},
		"endless_play_sec": 0.0,
		"rest_unlock_unix": 0,
		"leaderboards": boards,
		"settings": {
			"wall_deadly": false,
			"self_deadly": false,
			"zero_seg_fail": false,
			"endless_hunger_enabled": true,
			"joystick_mode": "floating",
			"weakness_boost": true,
			"bgm_enabled": true,
			"sfx_enabled": true,
		},
		"stats": {
			"total_make10": 0,
			"max_combo": 0,
			"perfect_clears": 0,
			"hard_clear": 0,
			"hard_wall_make10": 0,
			"hard_both_make10": 0,
			"endless_best": 0,
		},
	}


func load_save() -> void:
	data = _make_default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_merge_dict(data, parsed)
		var legacy_snap: Dictionary = data.get("endless_snapshot", {})
		var snaps: Dictionary = data.get("endless_snapshots", {})
		if bool(legacy_snap.get("active", false)) and not snaps.has("endless_classic"):
			snaps["endless_classic"] = legacy_snap
			data["endless_snapshots"] = snaps


func _merge_dict(target: Dictionary, incoming: Dictionary) -> void:
	for k: Variant in incoming.keys():
		if target.has(k) and target[k] is Dictionary and incoming[k] is Dictionary:
			_merge_dict(target[k], incoming[k])
		else:
			target[k] = incoming[k]


func save_now() -> void:
	_dirty = true
	_flush_timer = 0.0


func flush_save() -> void:
	_dirty = false
	_flush_timer = 0.0
	var payload: String = JSON.stringify(data, "\t")
	var tmp_file: FileAccess = FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if tmp_file != null:
		tmp_file.store_string(payload)
		tmp_file.flush()
		tmp_file.close()
		var abs_tmp: String = ProjectSettings.globalize_path(SAVE_TMP_PATH)
		var abs_dst: String = ProjectSettings.globalize_path(SAVE_PATH)
		if DirAccess.rename_absolute(abs_tmp, abs_dst) == OK:
			return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(payload)
		file.close()


func reset_save() -> void:
	data = _make_default_data()
	flush_save()


func reset_weakness_only() -> void:
	var slots: Dictionary = {}
	for i: int in range(1, 10):
		slots[str(i)] = {
			"attempts": 0,
			"wrong_count": 0,
			"avg_time_ms": 3000.0,
			"fast_streak": 0,
		}
	data["weakness_slots"] = slots
	flush_save()


# --- 场景背景皮肤 ---
func get_equipped_background() -> String:
	return String(data.get("equipped_bg", "orchard"))


func equip_background(bg_id: String) -> void:
	data["equipped_bg"] = bg_id
	save_now()


# --- 分模式无尽快照 ---
func has_endless_snapshot(mode_key: String = "endless_classic") -> bool:
	var snaps: Dictionary = data.get("endless_snapshots", {})
	var snap: Dictionary = snaps.get(mode_key, {})
	return bool(snap.get("active", false))


func get_endless_snapshot(mode_key: String = "endless_classic") -> Dictionary:
	var snaps: Dictionary = data.get("endless_snapshots", {})
	return snaps.get(mode_key, {})


func save_endless_snapshot(snap: Dictionary, mode_key: String = "endless_classic") -> void:
	var snaps: Dictionary = data.get("endless_snapshots", {})
	snaps[mode_key] = snap
	data["endless_snapshots"] = snaps
	if mode_key == "endless_classic":
		data["endless_snapshot"] = snap
	flush_save()


func clear_endless_snapshot(mode_key: String = "endless_classic") -> void:
	var snaps: Dictionary = data.get("endless_snapshots", {})
	snaps.erase(mode_key)
	data["endless_snapshots"] = snaps
	if mode_key == "endless_classic":
		data["endless_snapshot"] = {}
	flush_save()


# --- 无尽模式 10 分钟护眼限时与 5 分钟休息锁 ---
func get_endless_play_sec() -> float:
	return float(data.get("endless_play_sec", 0.0))


func set_endless_play_sec(sec: float) -> void:
	data["endless_play_sec"] = maxf(0.0, sec)
	save_now()


func get_rest_remaining_sec() -> int:
	var unlock_ts: int = int(data.get("rest_unlock_unix", 0))
	if unlock_ts <= 0:
		return 0
	var now_ts: int = int(Time.get_unix_time_from_system())
	var rem: int = unlock_ts - now_ts
	if rem <= 0:
		data["rest_unlock_unix"] = 0
		save_now()
		return 0
	return rem


func is_endless_rest_locked() -> bool:
	return get_rest_remaining_sec() > 0


func trigger_endless_rest_lock() -> void:
	var now_ts: int = int(Time.get_unix_time_from_system())
	data["rest_unlock_unix"] = now_ts + REST_COOLDOWN_SEC
	data["endless_play_sec"] = 0.0
	flush_save()


func parent_unlock_endless() -> void:
	data["rest_unlock_unix"] = 0
	data["endless_play_sec"] = 0.0
	flush_save()


# --- 独立模式排行榜（每模式保留 Top 10） ---
func get_leaderboard(mode_key: String) -> Array:
	var boards: Dictionary = data.get("leaderboards", {})
	var arr: Variant = boards.get(mode_key, [])
	if arr is Array:
		return arr
	return []


func record_leaderboard_entry(mode_key: String, correct: int, wrong: int, best_combo: int, stars: int = 0, extra: String = "") -> Dictionary:
	if correct <= 0:
		return {"score": 0, "rank": 0, "is_new_best": false}
	var score: int = maxi(correct * 50, correct * 100 + best_combo * 30 - wrong * 15) + stars * 200
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var date_str: String = "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0)),
	]
	var entry: Dictionary = {
		"score": score,
		"correct": correct,
		"wrong": wrong,
		"best_combo": best_combo,
		"stars": stars,
		"extra": extra,
		"date": date_str,
		"ts": int(Time.get_unix_time_from_system()),
	}
	var boards: Dictionary = data.get("leaderboards", {})
	var arr: Array = []
	if boards.has(mode_key) and boards[mode_key] is Array:
		arr = boards[mode_key].duplicate()
	arr.append(entry)
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a.get("score", 0))
		var sb: int = int(b.get("score", 0))
		if sa != sb:
			return sa > sb
		var ca: int = int(a.get("correct", 0))
		var cb: int = int(b.get("correct", 0))
		if ca != cb:
			return ca > cb
		return int(a.get("best_combo", 0)) > int(b.get("best_combo", 0))
	)
	var rank: int = 0
	for i: int in range(arr.size()):
		if arr[i] == entry:
			rank = i + 1
			break
	if arr.size() > 10:
		arr.resize(10)
		if rank > 10:
			rank = 0
	boards[mode_key] = arr
	data["leaderboards"] = boards
	flush_save()
	return {"score": score, "rank": rank, "is_new_best": rank == 1}


func get_setting(key: String, default_val: Variant = null) -> Variant:
	var settings: Dictionary = data["settings"]
	return settings.get(key, default_val)


func set_setting(key: String, value: Variant) -> void:
	var settings: Dictionary = data["settings"]
	settings[key] = value
	save_now()


func get_total_stars() -> int:
	var total: int = 0
	var stage_stars: Dictionary = data["stage_stars"]
	for k: Variant in stage_stars.keys():
		total += int(stage_stars[k])
	return total


func get_stage_stars(stage_id: int) -> int:
	var stage_stars: Dictionary = data["stage_stars"]
	return int(stage_stars.get(str(stage_id), 0))


func get_fruit_count(fruit_id: int) -> int:
	var counts: Dictionary = data["fruit_counts"]
	return int(counts.get(str(fruit_id), 0))


func get_fruit_tier(fruit_id: int) -> int:
	var c: int = get_fruit_count(fruit_id)
	if c >= 20:
		return 2
	if c >= 5:
		return 1
	return 0


func get_unlocked_fruit_book_count() -> int:
	var unlocked: int = 0
	for i: int in range(1, 10):
		if get_fruit_tier(i) >= 1:
			unlocked += 1
	return unlocked


func is_skin_unlocked(skin_id: String) -> bool:
	var arr: Array = data["unlocked_skins"]
	return arr.has(skin_id)


func equip_skin(skin_id: String) -> bool:
	if is_skin_unlocked(skin_id):
		data["equipped_skin"] = skin_id
		save_now()
		return true
	return false


func record_make10(fruit_id: int, combo: int, endless_len: int) -> Dictionary:
	var stats: Dictionary = data["stats"]
	stats["total_make10"] = int(stats["total_make10"]) + 1
	if combo > int(stats["max_combo"]):
		stats["max_combo"] = combo
	if endless_len > int(stats["endless_best"]):
		stats["endless_best"] = endless_len

	# 任意模式（包括无尽模式）开启难度开关均计入高难成就进度
	var wall_on: bool = bool(get_setting("wall_deadly", false))
	var self_on: bool = bool(get_setting("self_deadly", false))
	if wall_on:
		stats["hard_wall_make10"] = int(stats.get("hard_wall_make10", 0)) + 1
	if wall_on and self_on:
		stats["hard_both_make10"] = int(stats.get("hard_both_make10", 0)) + 1

	var old_tier: int = get_fruit_tier(fruit_id)
	var counts: Dictionary = data["fruit_counts"]
	counts[str(fruit_id)] = int(counts.get(str(fruit_id), 0)) + 1
	var new_tier: int = get_fruit_tier(fruit_id)
	if new_tier > old_tier:
		fruit_book_updated.emit(fruit_id, new_tier)

	var newly: Dictionary = _check_all_unlocks()
	save_now()
	return newly


func record_stage_clear(stage_id: int, stars: int, is_hard_both: bool) -> Dictionary:
	var stage_stars: Dictionary = data["stage_stars"]
	var key: String = str(stage_id)
	var prev: int = int(stage_stars.get(key, 0))
	if stars > prev:
		stage_stars[key] = stars

	var next_stage: int = mini(stage_id + 1, GameData.stages.size())
	if next_stage > int(data["max_unlocked_stage"]):
		data["max_unlocked_stage"] = next_stage

	var stats: Dictionary = data["stats"]
	if stars >= 3:
		stats["perfect_clears"] = int(stats["perfect_clears"]) + 1
	if is_hard_both:
		stats["hard_clear"] = int(stats["hard_clear"]) + 1

	var newly: Dictionary = _check_all_unlocks()
	flush_save()
	return newly


func record_weakness_training_clear() -> void:
	data["weakness_medals"] = int(data["weakness_medals"]) + 1
	flush_save()


func _get_metric_value(metric_type: String) -> int:
	var stats: Dictionary = data["stats"]
	match metric_type:
		"default":
			return 1
		"total_make10":
			return int(stats.get("total_make10", 0))
		"total_stars":
			return get_total_stars()
		"max_combo":
			return int(stats.get("max_combo", 0))
		"perfect_clears":
			return int(stats.get("perfect_clears", 0))
		"fruit_book_all":
			return get_unlocked_fruit_book_count()
		"endless_best":
			return int(stats.get("endless_best", 0))
		"hard_clear":
			return int(stats.get("hard_clear", 0))
		"hard_wall_make10":
			return int(stats.get("hard_wall_make10", 0))
		"hard_both_make10":
			return int(stats.get("hard_both_make10", 0))
	return 0


func _check_all_unlocks() -> Dictionary:
	var new_skins: Array[SkinData] = []
	var new_achs: Array[AchievementData] = []

	var unlocked_skins: Array = data["unlocked_skins"]
	for skin: SkinData in GameData.skins:
		if unlocked_skins.has(skin.id):
			continue
		if _get_metric_value(skin.unlock_type) >= skin.unlock_target:
			unlocked_skins.append(skin.id)
			new_skins.append(skin)
			skin_unlocked.emit(skin)

	var unlocked_achs: Array = data["unlocked_achievements"]
	for ach: AchievementData in GameData.achievements:
		if unlocked_achs.has(ach.id):
			continue
		if _get_metric_value(ach.metric_type) >= ach.target:
			unlocked_achs.append(ach.id)
			new_achs.append(ach)
			achievement_unlocked.emit(ach)

	return {"skins": new_skins, "achievements": new_achs}

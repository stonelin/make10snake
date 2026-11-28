# res://tests/test_runner.gd
# 用法: Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd
extends SceneTree

var passed: int = 0
var failed: int = 0
var gd: Node
var sm: Node
var wt: Node
var gm: Node


func _initialize() -> void:
	await process_frame
	gd = root.get_node("GameData")
	sm = root.get_node("SaveManager")
	wt = root.get_node("WeaknessTracker")
	gm = root.get_node("GameManager")

	for t: String in [
		"test_game_data_integrity",
		"test_weakness_laplace_and_cold_start",
		"test_save_unlocks_and_fruit_book",
		"test_v21_leaderboards_rest_and_modes",
		"test_fullscreen_layout_and_touch_joystick",
	]:
		if await call(t) != true:
			failed += 1
			push_error("FAIL %s: did not finish cleanly" % t)
	print("HEADLESS TEST RESULTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func test_game_data_integrity() -> bool:
	assert_true(gd.stages.size() == 12, "12 stages defined")
	assert_true(gd.fruits.size() == 9, "9 fruits defined")
	assert_true(gd.skins.size() == 12, "12 skins defined")
	assert_true(gd.backgrounds.size() == 4, "4 clean backgrounds defined")
	assert_true(gd.achievements.size() == 8, "8 achievements defined")
	assert_true(bool(gd.call("get_stage", 6).random_label) == false, "stage 6 fixed fruit binding")
	assert_true(bool(gd.call("get_stage", 7).random_label) == true, "stage 7 random fruit label")
	for s: SkinData in gd.skins:
		assert_true(s.unlock_type != "total_stars", "skin %s does not require adventure stars" % s.id)
	return true


func test_weakness_laplace_and_cold_start() -> bool:
	sm.call("reset_save")
	assert_true(String(wt.call("get_mastery_status", 7)) == "bud", "cold start bud status")
	assert_true(wt.call("get_top_weak_numbers") == [3, 4, 2], "cold start default top weak [3,4,2]")

	wt.call("record_attempt", 4, false, 3000.0)
	var w_after_one: float = float(wt.call("compute_weakness", 4))
	assert_true(w_after_one < 0.30, "laplace smoothing dampens single slip")

	wt.call("record_attempt", 4, true, 1500.0)
	wt.call("record_attempt", 4, true, 1400.0)
	wt.call("record_attempt", 4, true, 1300.0)
	var slot4: Dictionary = wt.call("get_slot", 4)
	assert_true(int(slot4["wrong_count"]) == 0, "3 fast streak decays wrong_count")
	return true


func test_save_unlocks_and_fruit_book() -> bool:
	sm.call("reset_save")
	for i: int in range(5):
		sm.call("record_make10", 2, i + 1, 0)
	assert_true(int(sm.call("get_fruit_tier", 2)) == 1, "fruit 2 unlocked at 5 counts")

	for i: int in range(5):
		sm.call("record_make10", 2, i + 6, 0)
	assert_true(bool(sm.call("is_skin_unlocked", "strawberry_snake")), "strawberry_snake unlocked at 10 total make10")
	assert_true(bool(sm.call("is_skin_unlocked", "rainbow_gummy")), "rainbow_gummy unlocked at 8 combo")

	sm.call("record_stage_clear", 1, 1, false)
	assert_true(int(sm.data["max_unlocked_stage"]) == 2, "1-star clear unlocks next stage")

	# 分模式无尽快照独立保存
	sm.call("save_endless_snapshot", {"active": true, "segments_count": 7, "head_num": 4}, "endless_classic")
	sm.call("save_endless_snapshot", {"active": true, "segments_count": 12, "head_num": 15}, "endless_subtract")
	assert_true(bool(sm.call("has_endless_snapshot", "endless_classic")), "classic endless snapshot saved")
	assert_true(bool(sm.call("has_endless_snapshot", "endless_subtract")), "subtract endless snapshot saved")
	sm.call("clear_endless_snapshot", "endless_classic")
	assert_true(not bool(sm.call("has_endless_snapshot", "endless_classic")), "classic endless snapshot cleared")
	assert_true(bool(sm.call("has_endless_snapshot", "endless_subtract")), "subtract endless snapshot still kept")

	wt.call("record_attempt", 6, false, 3000.0)
	sm.call("reset_weakness_only")
	assert_true(int(wt.call("get_slot", 6)["attempts"]) == 0, "weakness reset clears attempts")
	assert_true(int(sm.call("get_total_stars")) >= 1, "weakness reset keeps stars")

	# 3. 中英双语 I18n 切换验证
	var i18n: Node = root.get_node("I18n")
	i18n.call("set_language", "zh")
	assert_true(String(i18n.call("t", "app_title")) == "凑十小蛇", "i18n zh title")
	i18n.call("set_language", "en")
	assert_true(String(i18n.call("t", "app_title")) == "Make-10 Snake", "i18n en title")
	i18n.call("set_language", "zh")

	sm.call("reset_save")
	return true


func test_v21_leaderboards_rest_and_modes() -> bool:
	sm.call("reset_save")
	# 1. 独立排行榜测试
	var r1: Dictionary = sm.call("record_leaderboard_entry", "endless_target20", 10, 1, 5, 0, "10节")
	var r2: Dictionary = sm.call("record_leaderboard_entry", "endless_target20", 18, 0, 10, 0, "18节")
	var r3: Dictionary = sm.call("record_leaderboard_entry", "endless_subtract", 8, 0, 4, 0, "8节")
	assert_true(int(r1["rank"]) == 1 and bool(r1["is_new_best"]), "first entry ranks #1")
	assert_true(int(r2["rank"]) == 1 and bool(r2["is_new_best"]), "higher score overtakes #1")
	assert_true(sm.call("get_leaderboard", "endless_target20").size() == 2, "target20 board has 2 entries")
	assert_true(sm.call("get_leaderboard", "endless_subtract").size() == 1 and int(r3["rank"]) == 1, "subtract board independent")

	# 2. 护眼 10 分钟限时 + 5 分钟休息锁 + 家长解锁
	assert_true(not bool(sm.call("is_endless_rest_locked")), "initially not rest locked")
	sm.call("trigger_endless_rest_lock")
	assert_true(bool(sm.call("is_endless_rest_locked")), "rest lock active after trigger")
	assert_true(int(sm.call("get_rest_remaining_sec")) > 250, "rest cooldown ~300s")
	sm.call("parent_unlock_endless")
	assert_true(not bool(sm.call("is_endless_rest_locked")), "parent unlock clears rest lock")

	# 3. 中英双语 I18n 切换验证
	var i18n: Node = root.get_node("I18n")
	i18n.call("set_language", "zh")
	assert_true(String(i18n.call("t", "app_title")) == "凑十小蛇", "i18n zh title")
	i18n.call("set_language", "en")
	assert_true(String(i18n.call("t", "app_title")) == "Make-10 Snake", "i18n en title")
	i18n.call("set_language", "zh")

	sm.call("reset_save")
	return true


func test_fullscreen_layout_and_touch_joystick() -> bool:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var inst: Node = scene.instantiate()
	root.add_child(inst)
	await process_frame
	await process_frame

	var ui: CanvasLayer = inst.get_node("UILayer")
	for cname: String in ["MainMenu", "GameHUD", "VirtualJoystick"]:
		var ctrl: Control = ui.get_node(cname)
		assert_true(ctrl.size.x >= 1000.0 and ctrl.size.y >= 1000.0, "%s fills full viewport (got %s)" % [cname, str(ctrl.size)])

	# 进入动态目标验证 7..20 范围与顶部居中目标牌
	gm.call("start_advanced", gm.RunMode.ADVANCED_TARGET20)
	await process_frame
	var hud: Control = ui.get_node("GameHUD")
	var gw: Node = inst.get_node("GameWorld")
	var t_b: int = int(gw.get("target_sum"))
	assert_true(t_b >= 7 and t_b <= 20, "Target20 initial target in 7..20 (got %d)" % t_b)
	assert_true(bool(hud.get("_center_target_panel").visible), "Target20 shows prominent center target banner")

	# 进入加减混合验证 0..20 目标范围、顶部居中目标牌与加减混合均衡出题
	gm.call("start_endless", false, gm.RunMode.ADVANCED_SUBTRACT_ENDLESS)
	await process_frame
	var t_c: int = int(gw.get("target_sum"))
	assert_true(t_c >= 0 and t_c <= 20, "Subtract initial target in 0..20 (got %d)" % t_c)
	assert_true(bool(hud.get("_center_target_panel").visible), "Subtract shows prominent center target banner")
	gw.set("target_sum", 10)
	var pos_cnt: int = 0
	var neg_cnt: int = 0
	var prev_h: int = 5
	for _i: int in range(20):
		prev_h = int(gw.call("_pick_next_head_num", prev_h))
		if prev_h < 10:
			pos_cnt += 1
		else:
			neg_cnt += 1
	assert_true(pos_cnt >= 6 and neg_cnt >= 6, "Subtract mixes both add (%d) and subtract (%d)" % [pos_cnt, neg_cnt])

	# 进入第 1 关并模拟手机触摸拖曳摇杆
	gm.call("start_stage", 1)
	await process_frame
	var joy: Control = ui.get_node("VirtualJoystick")
	assert_true(joy.visible, "joystick visible in gameplay")

	# 验证 PC 鼠标左键按下不会唤起虚拟摇杆
	var mouse_down: InputEventMouseButton = InputEventMouseButton.new()
	mouse_down.button_index = MOUSE_BUTTON_LEFT
	mouse_down.pressed = true
	mouse_down.position = Vector2(300.0, 600.0)
	joy.call("_unhandled_input", mouse_down)
	assert_true(not bool(joy.get("is_pressed")), "PC mouse press does not trigger virtual joystick")

	# 验证运动水果防重合分离机制
	var gw_fruits: Array = gw.get("fruits")
	if gw_fruits.size() >= 2:
		var fa: Node2D = gw_fruits[0]
		var fb: Node2D = gw_fruits[1]
		fa.position = Vector2(960.0, 540.0)
		fb.position = Vector2(965.0, 540.0)
		fa.set("is_moving", true)
		fb.set("is_moving", true)
		gw.call("_resolve_fruit_separation", 0.016)
		var sep_d: float = fa.position.distance_to(fb.position)
		var expect_d: float = float(fa.get("radius")) + float(fb.get("radius")) + 35.0
		assert_true(sep_d >= expect_d, "moving fruits separated cleanly (dist=%.1f >= %.1f)" % [sep_d, expect_d])

	# 模拟手机触摸拖曳摇杆
	var touch_down: InputEventScreenTouch = InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.pressed = true
	touch_down.position = Vector2(300.0, 600.0)
	joy.call("_unhandled_input", touch_down)

	var touch_drag: InputEventScreenDrag = InputEventScreenDrag.new()
	touch_drag.index = 0
	touch_drag.position = Vector2(420.0, 600.0)
	joy.call("_unhandled_input", touch_drag)

	assert_true(bool(joy.get("is_pressed")), "joystick responds to screen touch")
	var dir: Vector2 = joy.get("direction")
	assert_true(dir.x > 0.9, "joystick outputs right direction on drag")

	inst.queue_free()
	await process_frame
	return true

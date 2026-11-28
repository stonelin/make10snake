class_name GameWorld
extends Node2D

## 局内导演/仲裁者（v2.1：经典闯关/无尽 + 进阶 B/C 闯关与无尽 + 加减平衡混合 + 无尽10分钟护眼限时 + 排行榜）

signal game_finished(result: Dictionary)
signal pause_pressed()
signal rest_required()

const MAGNET_DIST: float = 115.0
const SAFE_SPAWN_DIST: float = 240.0
const DASH_SPEED_MULT: float = 1.65

var joystick: CandyJoystick
var dash_btn: DashButton
var hud: GameHUD

var arena: Rect2 = Rect2(44.0, 146.0, 1832.0, 890.0)
var is_running: bool = false
var is_paused: bool = false
var intro_pause: bool = false

var snake: SnakeEntity
var fruits_root: Node2D
var fruits: Array[FruitEntity] = []
var obstacles: Array[Dictionary] = []

# 关卡与模式状态
var target_sum: int = 10
var stage_goal: int = 8
var base_speed: float = 160.0
var fruit_count_target: int = 4
var hint_rule: String = "always"
var random_fruit_label: bool = false
var moving_fruit_ratio: float = 0.0
var stage_title: String = "第1关"

var correct_count: int = 0
var wrong_count: int = 0
var combo: int = 0
var best_combo: int = 0
var wrong_streak: int = 0
var auto_hint_hidden: bool = false
var question_start_ms: int = 0
var ftue_active: bool = false

# C 方案加减交替平衡器（确保加减混合不会连续只出单一运算）
var _c_last_was_subtract: bool = false
var _c_same_op_streak: int = 0

# 无尽饥饿与 10 分钟护眼计时状态
var hunger_timer: float = 0.0
var hunger_warned: bool = false
var endless_session_sec: float = 0.0
var _endless_save_tick: float = 0.0
var _hud_timer_sec: int = -1

var hitstop_timer: float = 0.0
var elapsed_time: float = 0.0

# PC 鼠标直接引导操控（指哪游哪）
var mouse_steer_active: bool = false
var mouse_steer_pos: Vector2 = Vector2.ZERO
var mouse_ring_alpha: float = 0.0

var particles: Array[Dictionary] = []
var eq_bubbles: Array[Dictionary] = []
var suction_fruits: Array[Dictionary] = []


func _ready() -> void:
	fruits_root = Node2D.new()
	fruits_root.name = "Fruits"
	add_child(fruits_root)

	snake = SnakeEntity.new()
	snake.name = "Snake"
	add_child(snake)

	get_viewport().size_changed.connect(_on_viewport_resized)
	_update_arena_bounds()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_endless_progress()
		_set_cursor_hidden(false)


func _set_cursor_hidden(hidden: bool) -> void:
	if DisplayServer.get_name() == "headless" or GameManager.is_mobile_device():
		return
	var want: Input.MouseMode = Input.MOUSE_MODE_HIDDEN if hidden else Input.MOUSE_MODE_VISIBLE
	if Input.get_mouse_mode() != want:
		Input.set_mouse_mode(want)


func _on_viewport_resized() -> void:
	_update_arena_bounds()
	if is_running and snake != null:
		snake.head_pos.x = clampf(snake.head_pos.x, arena.position.x + SnakeEntity.HEAD_RADIUS, arena.end.x - SnakeEntity.HEAD_RADIUS)
		snake.head_pos.y = clampf(snake.head_pos.y, arena.position.y + SnakeEntity.HEAD_RADIUS, arena.end.y - SnakeEntity.HEAD_RADIUS)
	queue_redraw()


func setup_ui_refs(p_joystick: CandyJoystick, p_dash: DashButton, p_hud: GameHUD) -> void:
	joystick = p_joystick
	dash_btn = p_dash
	hud = p_hud
	hud.pause_requested.connect(func() -> void: pause_pressed.emit())


func save_endless_progress() -> void:
	if not is_running or not GameManager.is_endless_mode() or snake == null:
		return
	SaveManager.set_endless_play_sec(endless_session_sec)
	SaveManager.save_endless_snapshot({
		"active": true,
		"segments_count": snake.segments.size(),
		"head_num": snake.head_num,
		"target_sum": target_sum,
		"correct_count": correct_count,
		"wrong_count": wrong_count,
		"combo": combo,
		"best_combo": best_combo,
		"hunger_timer": hunger_timer,
	}, GameManager.get_mode_key())


func resume_after_rest() -> void:
	endless_session_sec = SaveManager.get_endless_play_sec()
	_hud_timer_sec = -1
	is_paused = false
	_push_hud()


func finish_endless_and_submit() -> void:
	if not is_running or not GameManager.is_endless_mode():
		return
	is_running = false
	is_paused = false
	SaveManager.set_endless_play_sec(endless_session_sec)
	SaveManager.clear_endless_snapshot(GameManager.get_mode_key())
	var lb_info: Dictionary = SaveManager.record_leaderboard_entry(
		GameManager.get_mode_key(), correct_count, wrong_count, best_combo, 0, "%d节" % snake.segments.size()
	)
	AudioManager.play_victory()
	game_finished.emit({
		"won": true,
		"endless_settle": true,
		"stars": 0,
		"correct": correct_count,
		"wrong": wrong_count,
		"best_combo": best_combo,
		"new_skins": [],
		"lb_info": lb_info,
	})


func start_run() -> void:
	_update_arena_bounds()
	is_running = true
	is_paused = false
	intro_pause = false
	if hud != null:
		hud.hide_target_intro()
	hitstop_timer = 0.0
	mouse_steer_active = false
	mouse_ring_alpha = 0.0
	hunger_timer = 0.0
	hunger_warned = false
	endless_session_sec = SaveManager.get_endless_play_sec() if GameManager.is_endless_mode() else 0.0
	_endless_save_tick = 0.0
	_hud_timer_sec = -1
	_c_last_was_subtract = false
	_c_same_op_streak = 0
	obstacles.clear()

	correct_count = 0
	wrong_count = 0
	combo = 0
	best_combo = 0
	wrong_streak = 0
	target_sum = GameData.TARGET_SUM
	particles.clear()
	eq_bubbles.clear()
	suction_fruits.clear()
	_clear_fruits()

	var restore_segs: int = 0
	var restored_head: int = -1

	match GameManager.current_mode:
		GameManager.RunMode.STAGE:
			var st: StageData = GameData.get_stage(GameManager.current_stage_id)
			stage_goal = st.goal
			base_speed = st.speed
			fruit_count_target = st.fruit_count
			hint_rule = st.hint_rule
			random_fruit_label = st.random_label
			moving_fruit_ratio = st.moving_ratio
			stage_title = I18n.stage_name(GameManager.current_stage_id)
			ftue_active = (GameManager.current_stage_id == 1 and not bool(SaveManager.data["ftue_done"]))
		GameManager.RunMode.WEAKNESS_TRAINING:
			stage_goal = 6
			base_speed = 165.0
			fruit_count_target = 4
			hint_rule = "always"
			random_fruit_label = false
			moving_fruit_ratio = 0.0
			stage_title = I18n.t("mode_weakness")
			ftue_active = false
		GameManager.RunMode.ENDLESS:
			stage_goal = 0
			base_speed = 165.0
			fruit_count_target = 4
			hint_rule = "auto_5"
			random_fruit_label = false
			moving_fruit_ratio = 0.0
			stage_title = I18n.t("mode_endless_classic")
			ftue_active = false
		GameManager.RunMode.ADVANCED_TARGET20:
			target_sum = _pick_random_target(7, 20, -1)
			stage_goal = 12
			base_speed = 185.0
			fruit_count_target = 5
			hint_rule = "off_recover"
			random_fruit_label = true
			moving_fruit_ratio = 0.30
			stage_title = I18n.t("mode_adv_target20")
			ftue_active = false
		GameManager.RunMode.ADVANCED_TARGET20_ENDLESS:
			target_sum = _pick_random_target(7, 20, -1)
			stage_goal = 0
			base_speed = 175.0
			fruit_count_target = 5
			hint_rule = "off_recover"
			random_fruit_label = true
			moving_fruit_ratio = 0.15
			stage_title = I18n.t("mode_endless_target20")
			ftue_active = false
		GameManager.RunMode.ADVANCED_SUBTRACT:
			target_sum = _pick_random_target(0, 20, -1)
			stage_goal = 12
			base_speed = 185.0
			fruit_count_target = 5
			hint_rule = "off_recover"
			random_fruit_label = true
			moving_fruit_ratio = 0.28
			stage_title = I18n.t("mode_adv_subtract")
			ftue_active = false
		GameManager.RunMode.ADVANCED_SUBTRACT_ENDLESS:
			target_sum = _pick_random_target(0, 20, -1)
			stage_goal = 0
			base_speed = 175.0
			fruit_count_target = 5
			hint_rule = "off_recover"
			random_fruit_label = true
			moving_fruit_ratio = 0.15
			stage_title = I18n.t("mode_endless_subtract")
			ftue_active = false

	# 无尽三模式统一快照续玩恢复
	var mode_key: String = GameManager.get_mode_key()
	if GameManager.is_endless_mode() and GameManager.resume_endless and SaveManager.has_endless_snapshot(mode_key):
		var snap: Dictionary = SaveManager.get_endless_snapshot(mode_key)
		restore_segs = int(snap.get("segments_count", 0))
		restored_head = int(snap.get("head_num", 5))
		target_sum = int(snap.get("target_sum", target_sum))
		correct_count = int(snap.get("correct_count", 0))
		wrong_count = int(snap.get("wrong_count", 0))
		combo = int(snap.get("combo", 0))
		best_combo = int(snap.get("best_combo", 0))
		hunger_timer = float(snap.get("hunger_timer", 0.0))
		fruit_count_target = mini(6, 4 + (correct_count / 5))
		if GameManager.current_mode == GameManager.RunMode.ENDLESS:
			random_fruit_label = correct_count >= 10
		if correct_count >= 15:
			moving_fruit_ratio = minf(0.75, 0.25 + float(correct_count - 15) * 0.04)

	auto_hint_hidden = (hint_rule == "off_recover")

	var start_num: int = restored_head if restored_head > 0 else _pick_next_head_num(0)
	snake.reset(arena.get_center(), start_num)
	for _i: int in range(restore_segs):
		snake.segments.append(target_sum)
	snake.rebuild_segment_cache()
	question_start_ms = Time.get_ticks_msec()

	_ensure_fruits()
	_push_hud()
	AudioManager.play_bgm("bgm_gameplay.mp3")
	queue_redraw()
	if GameManager.is_target20_mode() or GameManager.is_subtract_mode():
		_trigger_target_intro(true)


func _pick_random_target(min_t: int, max_t: int, prev_t: int) -> int:
	var span: int = max_t - min_t + 1
	var v: int = min_t + (randi() % span)
	if v == prev_t and span > 1:
		v = min_t + ((v - min_t + 1 + (randi() % (span - 1))) % span)
	return v


func _trigger_target_intro(is_first: bool) -> void:
	if hud == null or DisplayServer.get_name() == "headless":
		intro_pause = false
		return
	intro_pause = true
	hud.play_target_intro(target_sum, is_first, func() -> void:
		intro_pause = false
	)


func _pick_next_head_num(prev_num: int) -> int:
	if ftue_active:
		return 7
	if GameManager.is_target20_mode():
		var max_v: int = maxi(2, target_sum - 1)
		var v2: int = (randi() % max_v) + 1
		if v2 == prev_num and max_v > 1:
			v2 = (v2 % max_v) + 1
		return v2
	if GameManager.is_subtract_mode():
		# 目标在 0..20 随机时的加减混合平衡出题（蛇头与果子均在 20 以内）
		var want_sub: bool = false
		if target_sum <= 1:
			want_sub = true
		elif target_sum >= 20:
			want_sub = false
		else:
			want_sub = randf() < 0.5
			if _c_same_op_streak >= 2:
				want_sub = not _c_last_was_subtract

		if want_sub == _c_last_was_subtract:
			_c_same_op_streak += 1
		else:
			_c_last_was_subtract = want_sub
			_c_same_op_streak = 1

		if want_sub:
			var lo_sub: int = target_sum + 1
			var hi_sub: int = 15 if target_sum == 0 else 20
			var span_s: int = maxi(1, hi_sub - lo_sub + 1)
			var hi: int = lo_sub + (randi() % span_s)
			if hi == prev_num and span_s > 1:
				hi = lo_sub + ((hi - lo_sub + 1) % span_s)
			return hi
		else:
			var max_add: int = maxi(1, target_sum - 1)
			var lo: int = (randi() % max_add) + 1
			if lo == prev_num and max_add > 1:
				lo = (lo % max_add) + 1
			return lo
	return WeaknessTracker.pick_next_head_number(clampi(prev_num, 0, 9), GameManager.training_pool)


func _clear_fruits() -> void:
	for f: FruitEntity in fruits:
		if is_instance_valid(f):
			f.queue_free()
	fruits.clear()


func _input(event: InputEvent) -> void:
	if not is_running or is_paused:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var pos: Vector2 = get_canvas_transform().affine_inverse() * mm.position
		if pos.y >= 136.0:
			mouse_steer_active = true
			mouse_steer_pos = Vector2(
				clampf(pos.x, arena.position.x, arena.end.x),
				clampf(pos.y, arena.position.y, arena.end.y)
			)
			mouse_ring_alpha = 1.0
			if joystick != null:
				joystick.notify_keyboard_used()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var pos_b: Vector2 = get_canvas_transform().affine_inverse() * mb.position
			if pos_b.y >= 136.0:
				mouse_steer_active = true
				mouse_steer_pos = Vector2(
					clampf(pos_b.x, arena.position.x, arena.end.x),
					clampf(pos_b.y, arena.position.y, arena.end.y)
				)
				mouse_ring_alpha = 1.0
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		mouse_steer_active = false
		_set_cursor_hidden(false)


func _update_arena_bounds() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 10.0:
		vp = Vector2(1920.0, 1080.0)
	arena = Rect2(44.0, 146.0, maxf(400.0, vp.x - 88.0), maxf(300.0, vp.y - 190.0))


func _is_hint_visible() -> bool:
	if target_sum != 10 or snake == null or snake.head_num >= 10:
		return false
	if GameManager.is_target20_mode() or GameManager.is_subtract_mode():
		return false
	if hint_rule == "always":
		return true
	return not auto_hint_hidden


func _get_hunger_limits() -> Vector2:
	if correct_count >= 15:
		return Vector2(8.0, 12.0)
	return Vector2(10.0, 15.0)


func _push_hud() -> void:
	if hud != null and snake != null:
		var is_endless: bool = GameManager.is_endless_mode()
		var show_hunger: bool = (is_endless and bool(SaveManager.get_setting("endless_hunger_enabled", true)))
		var lim: Vector2 = _get_hunger_limits()
		var hunger_ratio: float = clampf(1.0 - (hunger_timer / lim.y), 0.0, 1.0) if show_hunger else -1.0
		var show_center_target: bool = GameManager.is_target20_mode() or GameManager.is_subtract_mode()
		var endless_remain: float = maxf(0.0, SaveManager.ENDLESS_LIMIT_SEC - endless_session_sec) if is_endless else -1.0
		hud.update_state(stage_title, target_sum, correct_count, stage_goal, combo, snake.head_num, _is_hint_visible(), hunger_ratio, show_center_target, endless_remain)


func _physics_process(delta: float) -> void:
	if not is_running or is_paused or intro_pause:
		return
	var dt: float = minf(delta, 0.05)
	elapsed_time += dt

	# 无尽模式 10 分钟护眼限时检查
	if GameManager.is_endless_mode():
		endless_session_sec += dt
		_endless_save_tick += dt
		if _endless_save_tick >= 2.0:
			_endless_save_tick = 0.0
			SaveManager.set_endless_play_sec(endless_session_sec)
		var rem_sec_int: int = int(ceilf(maxf(0.0, SaveManager.ENDLESS_LIMIT_SEC - endless_session_sec)))
		if rem_sec_int != _hud_timer_sec:
			_hud_timer_sec = rem_sec_int
			_push_hud()
		if endless_session_sec >= SaveManager.ENDLESS_LIMIT_SEC:
			save_endless_progress()
			SaveManager.trigger_endless_rest_lock()
			is_paused = true
			rest_required.emit()
			return

	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - dt)
		_update_vfx(dt)
		snake.queue_redraw()
		queue_redraw()
		return

	snake.tick_timers(dt)
	_step_hunger(dt)
	if not is_running:
		return
	_step_snake_and_collisions(dt)
	if not is_running:
		return
	_step_fruits_and_eating(dt)
	_update_vfx(dt)
	snake.queue_redraw()
	queue_redraw()


func _step_hunger(dt: float) -> void:
	if not GameManager.is_endless_mode():
		return
	if not bool(SaveManager.get_setting("endless_hunger_enabled", true)):
		return
	var lim: Vector2 = _get_hunger_limits()
	hunger_timer += dt
	if not hunger_warned and hunger_timer >= lim.x:
		hunger_warned = true
		snake.set_expression("hungry", 1.2)
		AudioManager.play_too_small()
		if hud != null:
			hud.show_toast(I18n.t("toast_hungry"))
	elif hunger_timer >= lim.y:
		hunger_timer = lim.x * 0.55
		hunger_warned = false
		if snake.segments.size() > 0:
			var tail_p: Vector2 = snake.pop_tail_segment()
			_spawn_particles(tail_p, Color("#cbd5e1"), 12)
			AudioManager.play_tail_pop_delayed()
		else:
			if bool(SaveManager.get_setting("zero_seg_fail", false)):
				_trigger_fail("hunger")
				return
			snake.set_dizzy(0.9)
	_push_hud()


func _step_snake_and_collisions(dt: float) -> void:
	var input_vec: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		input_vec.y += 1.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		input_vec.x += 1.0

	var desired_angle: float = snake.head_angle
	var has_input: bool = false
	if input_vec.length_squared() > 0.01:
		desired_angle = input_vec.angle()
		has_input = true
		mouse_steer_active = false
		_set_cursor_hidden(false)
		if joystick != null:
			joystick.notify_keyboard_used()
	elif joystick != null and joystick.direction.length_squared() > 0.01:
		desired_angle = joystick.direction.angle()
		has_input = true
		mouse_steer_active = false
		_set_cursor_hidden(false)
	elif mouse_steer_active:
		# PC 全屏/缩放抗丢指引：每物理帧主动轮询实时鼠标坐标并钳制在场地内
		if not GameManager.is_mobile_device() and DisplayServer.get_name() != "headless":
			var raw_m: Vector2 = get_global_mouse_position()
			var in_arena_y: bool = raw_m.y >= 136.0
			_set_cursor_hidden(in_arena_y)
			mouse_steer_pos = Vector2(
				clampf(raw_m.x, arena.position.x, arena.end.x),
				clampf(raw_m.y, arena.position.y, arena.end.y)
			)
		var m_vec: Vector2 = mouse_steer_pos - snake.head_pos
		if m_vec.length() > 24.0:
			desired_angle = m_vec.angle()
			has_input = true

	var needed: int = target_sum - snake.head_num
	var near_any: bool = false
	for f: FruitEntity in fruits:
		if f.cooldown > 0.0:
			continue
		var d_vec: Vector2 = f.position - snake.head_pos
		var dist: float = d_vec.length()
		if dist < 145.0:
			near_any = true
		if (f.kind == "normal" or f.kind == "subtract") and f.value == needed and dist < MAGNET_DIST:
			var ang_to_f: float = d_vec.angle()
			if absf(angle_difference(snake.head_angle, ang_to_f)) < deg_to_rad(35.0):
				desired_angle = ang_to_f
				has_input = true
				break

	var cur_speed: float = base_speed
	if GameManager.is_endless_mode():
		cur_speed = minf(265.0, base_speed + float(correct_count / 5) * 12.0)

	var is_dashing: bool = (dash_btn != null and dash_btn.is_dashing)
	if is_dashing:
		cur_speed *= DASH_SPEED_MULT
		if randf() < 0.65:
			_spawn_particles(snake.head_pos - Vector2.from_angle(snake.head_angle) * 32.0, Color("#fb923c"), 1)

	var col_info: Dictionary = snake.step_movement(dt, cur_speed, desired_angle, has_input, near_any, arena, obstacles)

	var allow_hard: bool = GameManager.current_mode != GameManager.RunMode.WEAKNESS_TRAINING
	if bool(col_info["wall_hit"]) or bool(col_info["obstacle_hit"]):
		if allow_hard and bool(SaveManager.get_setting("wall_deadly", false)):
			_trigger_fail("wall")
			return
		AudioManager.play_wall_bounce()
		_spawn_particles(snake.head_pos, Color("#38bdf8"), 8)

	if bool(col_info["self_hit"]):
		if allow_hard and bool(SaveManager.get_setting("self_deadly", false)):
			_trigger_fail("self")
			return
		AudioManager.play_self_bonk()
		_spawn_particles(Vector2(col_info["self_hit_pos"]), Color("#facc15"), 10)
		if bool(col_info["cloud_triggered"]):
			AudioManager.play_cloud_escape()

	if combo >= 3 and randf() < 0.35:
		_spawn_particles(snake.head_pos - Vector2.from_angle(snake.head_angle) * 26.0, Color.from_hsv(randf(), 0.75, 1.0), 1)


func _step_fruits_and_eating(dt: float) -> void:
	var needed: int = target_sum - snake.head_num
	var show_dots: bool = _is_hint_visible()
	for f: FruitEntity in fruits:
		f.step_physics(dt, snake.head_pos, needed, arena, show_dots, false)
	_resolve_fruit_separation(dt)
	for i: int in range(fruits.size() - 1, -1, -1):
		var f: FruitEntity = fruits[i]
		if f.cooldown > 0.0:
			continue
		if snake.head_pos.distance_to(f.position) < SnakeEntity.HEAD_RADIUS + f.radius - 6.0:
			_handle_fruit_eat(i)
			if not is_running:
				return


## 水果两两实时防重合与柔和弹开（杜绝后期运动水果挤在一起导致误碰）
func _resolve_fruit_separation(dt: float) -> void:
	var n: int = fruits.size()
	if n < 2:
		return
	for i: int in range(n):
		var f1: FruitEntity = fruits[i]
		for j: int in range(i + 1, n):
			var f2: FruitEntity = fruits[j]
			var delta_v: Vector2 = f2.position - f1.position
			var dist: float = delta_v.length()
			var min_dist: float = f1.radius + f2.radius + 36.0
			var soft_dist: float = min_dist + 28.0
			if dist >= soft_dist:
				continue

			var normal: Vector2 = (delta_v / dist) if dist > 0.01 else Vector2.from_angle(float(i * 1.7 + j * 2.3))

			# 1. 进入外围缓冲区：温和偏转巡逻速度，优雅绕开彼此
			if dist < soft_dist:
				var steer_t: float = clampf((soft_dist - dist) / 28.0, 0.0, 1.0) * dt * 4.5
				if f1.is_moving and f1.patrol_vel.dot(normal) > 0.0:
					var spd1: float = maxf(44.0, f1.patrol_vel.length())
					f1.patrol_vel = f1.patrol_vel.lerp(-normal * spd1, steer_t).normalized() * spd1
				if f2.is_moving and f2.patrol_vel.dot(-normal) > 0.0:
					var spd2: float = maxf(44.0, f2.patrol_vel.length())
					f2.patrol_vel = f2.patrol_vel.lerp(normal * spd2, steer_t).normalized() * spd2

			# 2. 进入硬安全间距内：沿法向直接推开并反向折返速度
			if dist < min_dist:
				var overlap: float = min_dist - dist
				var w1: float = 0.5
				var w2: float = 0.5
				if f1.is_moving and not f2.is_moving:
					w1 = 0.85
					w2 = 0.15
				elif f2.is_moving and not f1.is_moving:
					w1 = 0.15
					w2 = 0.85
				f1.position -= normal * (overlap * w1)
				f2.position += normal * (overlap * w2)

				if f1.is_moving and f1.patrol_vel.dot(normal) > 0.0:
					f1.patrol_vel = f1.patrol_vel.bounce(normal)
				if f2.is_moving and f2.patrol_vel.dot(-normal) > 0.0:
					f2.patrol_vel = f2.patrol_vel.bounce(-normal)

				f1.position.x = clampf(f1.position.x, arena.position.x + f1.radius + 16.0, arena.end.x - f1.radius - 16.0)
				f1.position.y = clampf(f1.position.y, arena.position.y + f1.radius + 16.0, arena.end.y - f1.radius - 16.0)
				f2.position.x = clampf(f2.position.x, arena.position.x + f2.radius + 16.0, arena.end.x - f2.radius - 16.0)
				f2.position.y = clampf(f2.position.y, arena.position.y + f2.radius + 16.0, arena.end.y - f2.radius - 16.0)


func _handle_fruit_eat(index: int) -> void:
	var f: FruitEntity = fruits[index]
	var f_val: int = f.value
	var f_kind_id: int = f.fruit_data.id if f.fruit_data != null else 1
	var f_pos: Vector2 = f.position

	var total: int = snake.head_num + f_val
	var elapsed_ms: float = float(Time.get_ticks_msec() - question_start_ms)

	if total == target_sum:
		fruits.remove_at(index)
		f.queue_free()
		if target_sum == 10 and snake.head_num >= 1 and snake.head_num <= 9:
			WeaknessTracker.record_attempt(snake.head_num, true, elapsed_ms)
		_complete_make_target(f_pos, f_kind_id, GameData.get_fruit(f_kind_id).color, elapsed_ms)
	else:
		if target_sum == 10 and snake.head_num >= 1 and snake.head_num <= 9:
			WeaknessTracker.record_attempt(snake.head_num, false, elapsed_ms)
		wrong_count += 1
		combo = 0
		wrong_streak += 1
		if wrong_streak >= 2:
			auto_hint_hidden = false

		f.apply_bounce(snake.head_pos)
		var op_txt: String = "%d - %d = %d" % [snake.head_num, absi(f_val), total] if f_val < 0 else "%d + %d = %d" % [snake.head_num, f_val, total]
		eq_bubbles.append({"pos": f_pos, "text": op_txt, "too_big": total > target_sum, "life": 1.15})

		if total > target_sum:
			snake.set_expression("full", 0.85)
			AudioManager.play_too_big()
			if hud != null:
				hud.trigger_bean_overflow(total - target_sum)
		else:
			snake.set_expression("hungry", 0.85)
			AudioManager.play_too_small()
			if hud != null:
				hud.trigger_empty_shake()

		if snake.segments.size() > 0:
			var tail_p: Vector2 = snake.pop_tail_segment()
			_spawn_particles(tail_p, Color("#cbd5e1"), 10)
			AudioManager.play_tail_pop_delayed()
		else:
			var zero_fail: bool = bool(SaveManager.get_setting("zero_seg_fail", false)) and GameManager.current_mode != GameManager.RunMode.WEAKNESS_TRAINING
			if zero_fail:
				_trigger_fail("zero")
				return
			snake.set_dizzy(0.9)

		_push_hud()


func _complete_make_target(f_pos: Vector2, f_kind_id: int, f_col: Color, _elapsed_ms: float) -> void:
	if ftue_active:
		ftue_active = false
		SaveManager.data["ftue_done"] = true
		SaveManager.save_now()

	correct_count += 1
	combo += 1
	wrong_streak = 0
	if combo > best_combo:
		best_combo = combo

	# 重置饥饿并瞬满冲刺能量！
	hunger_timer = 0.0
	hunger_warned = false
	if dash_btn != null:
		dash_btn.refill_energy()

	if hint_rule == "auto_5" and combo >= 5:
		auto_hint_hidden = true
	elif hint_rule == "auto_3" and combo >= 3:
		auto_hint_hidden = true

	# 所有无尽模式动态升级难度
	if GameManager.is_endless_mode():
		fruit_count_target = mini(6, 4 + (correct_count / 5))
		if GameManager.current_mode == GameManager.RunMode.ENDLESS and correct_count >= 10:
			random_fruit_label = true
		if correct_count >= 15:
			moving_fruit_ratio = minf(0.75, 0.25 + float(correct_count - 15) * 0.04)

	# 进阶动态目标切换：20以内动态目标 (7..20 随机) / 加减混合 (0..20 随机)，闯关每 3 题、无尽每 4 题切换并播目标动画
	var switched_target: bool = false
	var switch_step: int = 4 if GameManager.is_endless_mode() else 3
	if (GameManager.is_target20_mode() or GameManager.is_subtract_mode()) and correct_count > 0 and correct_count % switch_step == 0:
		if not (stage_goal > 0 and correct_count >= stage_goal):
			var min_t: int = 7 if GameManager.is_target20_mode() else 0
			target_sum = _pick_random_target(min_t, 20, target_sum)
			_clear_fruits()
			switched_target = true

	snake.grow_segment(target_sum)
	hitstop_timer = 0.04
	suction_fruits.append({"pos": f_pos, "color": f_col, "radius": 48.0, "t": 0.0})

	AudioManager.play_correct(combo)
	_spawn_particles(f_pos, Color.from_hsv(randf(), 0.8, 1.0), 22)

	var endless_len: int = snake.segments.size() if GameManager.is_endless_mode() else 0
	var newly: Dictionary = SaveManager.record_make10(f_kind_id, combo, endless_len)
	_notify_unlocks(newly)

	if stage_goal > 0 and correct_count >= stage_goal:
		_trigger_victory()
		return

	snake.head_num = _pick_next_head_num(snake.head_num)
	question_start_ms = Time.get_ticks_msec()
	_ensure_fruits()
	_push_hud()
	if switched_target:
		_trigger_target_intro(false)


func _trigger_victory() -> void:
	is_running = false
	AudioManager.play_victory()
	_spawn_particles(snake.head_pos, Color("#facc15"), 40)

	var stars: int = 3
	if wrong_count >= 3:
		stars = 1
	elif wrong_count >= 1:
		stars = 2

	var newly: Dictionary = {"skins": [], "achievements": []}
	var extra_info: String = ""
	if GameManager.current_mode == GameManager.RunMode.STAGE:
		var is_hard_both: bool = bool(SaveManager.get_setting("wall_deadly", false)) and bool(SaveManager.get_setting("self_deadly", false))
		newly = SaveManager.record_stage_clear(GameManager.current_stage_id, stars, is_hard_both)
		_notify_unlocks(newly)
		extra_info = "第%d关" % GameManager.current_stage_id
	elif GameManager.current_mode == GameManager.RunMode.WEAKNESS_TRAINING:
		SaveManager.record_weakness_training_clear()
		extra_info = "特训通关"
	else:
		extra_info = "%d星通关" % stars

	var lb_info: Dictionary = SaveManager.record_leaderboard_entry(
		GameManager.get_mode_key(), correct_count, wrong_count, best_combo, stars, extra_info
	)

	game_finished.emit({
		"won": true,
		"stars": stars,
		"correct": correct_count,
		"wrong": wrong_count,
		"best_combo": best_combo,
		"new_skins": newly["skins"],
		"lb_info": lb_info,
	})


func _trigger_fail(reason: String) -> void:
	is_running = false
	var mode_key: String = GameManager.get_mode_key()
	if GameManager.is_endless_mode():
		SaveManager.set_endless_play_sec(endless_session_sec)
		SaveManager.clear_endless_snapshot(mode_key)
	var lb_info: Dictionary = SaveManager.record_leaderboard_entry(
		mode_key, correct_count, wrong_count, best_combo, 0, "%d节" % snake.segments.size()
	)
	AudioManager.play_fail()
	_spawn_particles(snake.head_pos, Color("#ef4444"), 24)
	game_finished.emit({
		"won": false,
		"reason": reason,
		"stars": 0,
		"correct": correct_count,
		"wrong": wrong_count,
		"best_combo": best_combo,
		"new_skins": [],
		"lb_info": lb_info,
	})


func _notify_unlocks(newly: Dictionary) -> void:
	if hud == null:
		return
	for s: SkinData in newly["skins"]:
		hud.show_toast(I18n.t("toast_skin", [I18n.t("skin_" + s.id)]))
	for a: AchievementData in newly["achievements"]:
		hud.show_toast(I18n.t("toast_ach", [I18n.t("ach_" + a.id + "_t")]))


func _ensure_fruits() -> void:
	var needed: int = target_sum - snake.head_num

	# 保底：至少有一颗果子直接等于 needed（负数时为 subtract 瘦身果）
	var ans_kind: String = "subtract" if needed < 0 else "normal"
	var has_answer: bool = false
	for f: FruitEntity in fruits:
		if f.kind == ans_kind and f.value == needed:
			has_answer = true
			break
	if not has_answer:
		if fruits.size() >= fruit_count_target:
			var removed: FruitEntity = fruits.pop_back()
			if is_instance_valid(removed):
				removed.queue_free()
		_spawn_fruit(needed, false, ans_kind)

	# C 方案（加减混合）：保证场上同时存在正数果和减法瘦身果，让孩子真正做加减辨别
	if GameManager.is_subtract_mode():
		var has_pos: bool = false
		var has_neg: bool = false
		for f: FruitEntity in fruits:
			if f.kind == "normal":
				has_pos = true
			elif f.kind == "subtract":
				has_neg = true
		if not has_pos and fruits.size() < fruit_count_target:
			var p_val: int = (randi() % 9) + 1
			_spawn_fruit(p_val, p_val != needed, "normal")
		if not has_neg and fruits.size() < fruit_count_target:
			var n_val: int = -((randi() % 8) + 1)
			_spawn_fruit(n_val, n_val != needed, "subtract")

	var guard: int = 0
	while fruits.size() < fruit_count_target and guard < 30:
		guard += 1
		var spawn_kind: String = "normal"
		var val: int = 1
		if GameManager.is_subtract_mode() and randf() < 0.50:
			spawn_kind = "subtract"
			var max_neg: int = clampi(maxi(8, absi(needed) + 3), 8, 18)
			val = -((randi() % max_neg) + 1)
		else:
			var max_pos: int = clampi(maxi(9, target_sum - 1), 6, 19)
			val = (randi() % max_pos) + 1
		var dup: int = 0
		for f: FruitEntity in fruits:
			if f.value == val and f.kind == spawn_kind:
				dup += 1
		if dup >= 2:
			continue
		_spawn_fruit(val, val != needed, spawn_kind)


func _spawn_fruit(val: int, avoid_head: bool, p_kind: String = "normal") -> void:
	var fruit_id: int = ((randi() % 9) + 1) if (random_fruit_label or val < 1 or val > 9) else val
	var fd: FruitData = GameData.get_fruit(fruit_id)
	var radius: float = 54.0
	var margin: float = radius + 34.0
	var excl_j: Rect2 = joystick.get_exclusion_rect() if joystick != null else Rect2()
	var excl_d: Rect2 = dash_btn.get_exclusion_rect() if dash_btn != null else Rect2()

	var pos: Vector2 = arena.get_center() + Vector2(220.0, 0.0)
	for _attempt: int in range(50):
		var cand: Vector2 = Vector2(
			randf_range(arena.position.x + margin, arena.end.x - margin),
			randf_range(arena.position.y + margin, arena.end.y - margin)
		)
		if excl_j.has_point(cand) or excl_d.has_point(cand):
			continue
		var min_d: float = SAFE_SPAWN_DIST if avoid_head else 150.0
		if cand.distance_to(snake.head_pos) < min_d:
			continue
		var overlap: bool = false
		for f: FruitEntity in fruits:
			if cand.distance_to(f.position) < f.radius + radius + 44.0:
				overlap = true
				break
		if not overlap:
			pos = cand
			break

	var fe: FruitEntity = FruitEntity.new()
	var is_moving: bool = (p_kind == "normal" or p_kind == "subtract") and (moving_fruit_ratio > 0.0 and randf() < moving_fruit_ratio)
	fe.configure(pos, val, fd, is_moving, _is_hint_visible(), p_kind)
	fruits_root.add_child(fe)
	fruits.append(fe)


func _spawn_particles(pos: Vector2, color: Color, count: int) -> void:
	for _i: int in range(count):
		var ang: float = randf() * TAU
		var spd: float = randf_range(90.0, 320.0)
		particles.append({"pos": pos, "vel": Vector2.from_angle(ang) * spd, "radius": randf_range(5.0, 11.0), "color": color, "life": 1.0})


func _update_vfx(dt: float) -> void:
	for i: int in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		p["vel"] = Vector2(p["vel"]) * pow(0.12, dt)
		p["life"] = float(p["life"]) - dt * 1.6
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)

	for i: int in range(eq_bubbles.size() - 1, -1, -1):
		var b: Dictionary = eq_bubbles[i]
		b["pos"] = Vector2(b["pos"]) + Vector2(0.0, -34.0 * dt)
		b["life"] = float(b["life"]) - dt
		if float(b["life"]) <= 0.0:
			eq_bubbles.remove_at(i)

	for i: int in range(suction_fruits.size() - 1, -1, -1):
		var s: Dictionary = suction_fruits[i]
		s["t"] = float(s["t"]) + dt / 0.12
		if float(s["t"]) >= 1.0:
			suction_fruits.remove_at(i)


func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 10.0:
		vp = Vector2(1920.0, 1080.0)

	var bg_info: Dictionary = GameData.get_background(SaveManager.get_equipped_background())
	draw_rect(Rect2(Vector2.ZERO, vp), Color(bg_info["outer_color"]))
	var bg_tile: Texture2D = GameData.load_texture_or_null(String(bg_info["texture_path"]))
	if bg_tile != null:
		draw_texture_rect(bg_tile, arena, true)
	else:
		draw_rect(arena, Color(bg_info["fallback_color"]))

	var wall_deadly: bool = bool(SaveManager.get_setting("wall_deadly", false)) and GameManager.current_mode != GameManager.RunMode.WEAKNESS_TRAINING
	draw_rect(arena, Color("#ef4444") if wall_deadly else Color("#4ade80"), false, 10.0)

	# PC 醒目糖果逗蛇棒指引（常驻可见 + 冲刺能量环）
	if mouse_steer_active and is_running and not is_paused:
		_draw_teaser_wand(mouse_steer_pos)

	# FTUE 引导
	if ftue_active and is_running and snake != null:
		var needed: int = target_sum - snake.head_num
		for f: FruitEntity in fruits:
			if f.kind == "normal" and f.value == needed:
				_draw_ftue_guide(snake.head_pos, f.position)
				break

	for s: Dictionary in suction_fruits:
		var t: float = clampf(float(s["t"]), 0.0, 1.0)
		var p: Vector2 = Vector2(s["pos"]).lerp(snake.head_pos, t)
		draw_circle(p, float(s["radius"]) * (1.0 - t * 0.75), Color(s["color"]))

	for p: Dictionary in particles:
		var c: Color = p["color"]
		c.a = clampf(float(p["life"]), 0.0, 1.0)
		draw_circle(Vector2(p["pos"]), float(p["radius"]), c)

	for b: Dictionary in eq_bubbles:
		_draw_equation_bubble(b)


func _draw_equation_bubble(b: Dictionary) -> void:
	var a: float = clampf(float(b["life"]), 0.0, 1.0)
	var pos: Vector2 = b["pos"]
	var rect: Rect2 = Rect2(pos - Vector2(120.0, 36.0), Vector2(240.0, 72.0))
	var bg_col: Color = Color(1.0, 0.93, 0.85, 0.95 * a) if bool(b["too_big"]) else Color(0.88, 0.95, 1.0, 0.95 * a)
	var border_col: Color = Color(0.96, 0.45, 0.14, a) if bool(b["too_big"]) else Color(0.08, 0.65, 0.91, a)
	draw_rect(rect, bg_col, true)
	draw_rect(rect, border_col, false, 4.0)
	var txt: String = String(b["text"])
	draw_string(ThemeDB.fallback_font, pos + Vector2(-96.0, 12.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 192.0, 32, Color(0.12, 0.16, 0.24, a))


func _draw_teaser_wand(tip: Vector2) -> void:
	var is_dashing: bool = (dash_btn != null and dash_btn.is_dashing)
	var pulse: float = sin(elapsed_time * 6.5) * 4.0

	# 1. 棒尖呼吸光环与冲刺能量环
	var halo_col: Color = Color(0.98, 0.55, 0.15, 0.42) if is_dashing else Color(0.98, 0.80, 0.08, 0.36)
	draw_circle(tip, 28.0 + pulse, halo_col)
	draw_arc(tip, 30.0 + pulse, 0.0, TAU, 32, Color("#f97316") if is_dashing else Color("#f59e0b"), 3.5)

	if dash_btn != null and (is_dashing or dash_btn.energy < 0.99):
		var ring_col: Color = Color("#f97316") if is_dashing else Color("#22c55e")
		draw_arc(tip, 38.0, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.45), 6.0)
		draw_arc(tip, 38.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(dash_btn.energy, 0.0, 1.0), 36, ring_col, 6.0)

	# 2. 逗蛇棒手柄（红白糖果斜纹魔杖，向右下延伸）
	var sway: float = sin(elapsed_time * 5.0) * 0.06
	var handle_dir: Vector2 = Vector2.from_angle(deg_to_rad(46.0) + sway)
	var handle_end: Vector2 = tip + handle_dir * 78.0
	draw_line(tip + handle_dir * 10.0, handle_end, Color("#7c2d12"), 14.0, true)
	draw_line(tip + handle_dir * 10.0, handle_end, Color("#fffbeb"), 9.0, true)
	for s_i: int in range(4):
		var p0: Vector2 = tip + handle_dir * (18.0 + float(s_i) * 15.0)
		var p1: Vector2 = tip + handle_dir * (25.0 + float(s_i) * 15.0)
		draw_line(p0, p1, Color("#f43f5e"), 9.0, true)
	draw_circle(handle_end, 7.0, Color("#f43f5e"))
	draw_arc(handle_end, 7.0, 0.0, TAU, 16, Color("#7c2d12"), 2.5)

	# 3. 棒尖飘动彩色流苏丝带
	var wave: float = sin(elapsed_time * 9.0) * 9.0
	draw_line(tip + Vector2(6.0, 10.0), tip + Vector2(18.0 + wave, 36.0), Color("#38bdf8"), 4.5, true)
	draw_line(tip + Vector2(-4.0, 12.0), tip + Vector2(-14.0 - wave * 0.7, 38.0), Color("#f472b6"), 4.5, true)

	# 4. 棒尖五角星（高对比度深棕描边 + 金黄高亮）
	var star_r_out: float = 21.0 if is_dashing else 18.0
	var star_r_in: float = star_r_out * 0.48
	var pts: PackedVector2Array = PackedVector2Array()
	var rot0: float = -PI * 0.5 + sin(elapsed_time * 4.0) * 0.14
	for k: int in range(10):
		var ang: float = rot0 + float(k) * PI / 5.0
		var rr: float = star_r_out if (k % 2 == 0) else star_r_in
		pts.append(tip + Vector2.from_angle(ang) * rr)
	draw_colored_polygon(pts, Color("#fde047") if not is_dashing else Color("#fb923c"))
	var closed_pts: PackedVector2Array = pts.duplicate()
	closed_pts.append(pts[0])
	draw_polyline(closed_pts, Color("#78350f"), 3.5, true)
	draw_circle(tip + Vector2(-4.0, -4.0), 4.0, Color(1.0, 1.0, 1.0, 0.85))


func _draw_ftue_guide(from_p: Vector2, to_p: Vector2) -> void:
	var dist: float = from_p.distance_to(to_p)
	if dist < 40.0:
		return
	var step_n: int = maxi(3, int(dist / 36.0))
	var phase: float = fmod(elapsed_time * 2.2, 1.0)
	for i: int in range(1, step_n):
		var t: float = (float(i) + phase) / float(step_n)
		if t >= 0.95:
			continue
		draw_circle(from_p.lerp(to_p, t), 8.0, Color(0.98, 0.75, 0.14, 0.85))
	draw_arc(to_p, 64.0 + sin(elapsed_time * 6.0) * 8.0, 0.0, TAU, 36, Color("#facc15"), 6.0)

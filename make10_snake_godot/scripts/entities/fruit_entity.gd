class_name FruitEntity
extends Node2D

## 独立数字水果/道具实体：支持正数(1..19)、负数瘦身果(-1..-9)、冰冻时钟(freeze)与彩虹万能果(rainbow)

const POLITE_AVOID_DIST: float = 180.0

var value: int = 1
var kind: String = "normal" # normal | subtract | freeze | rainbow
var fruit_data: FruitData
var radius: float = 52.0
var is_moving: bool = false
var patrol_vel: Vector2 = Vector2.ZERO
var bounce_vel: Vector2 = Vector2.ZERO
var bounce_timer: float = 0.0
var cooldown: float = 0.0
var show_dots: bool = true

var _bob_phase: float = 0.0
var _spawn_scale: float = 0.1


func configure(p_pos: Vector2, p_val: int, p_fruit: FruitData, p_moving: bool, p_show_dots: bool, p_kind: String = "normal") -> void:
	position = p_pos
	value = p_val
	kind = p_kind
	fruit_data = p_fruit
	radius = 52.0 if p_kind != "normal" else (48.0 + float(mini(absi(p_val), 12)) * 1.5)
	is_moving = p_moving
	show_dots = p_show_dots and p_kind == "normal" and p_val >= 1 and p_val <= 9
	patrol_vel = Vector2.from_angle(randf() * TAU) * randf_range(42.0, 68.0)
	bounce_vel = Vector2.ZERO
	bounce_timer = 0.0
	cooldown = 0.0
	_bob_phase = randf() * TAU
	_spawn_scale = 0.1
	queue_redraw()


func apply_bounce(from_pos: Vector2) -> void:
	var push_dir: Vector2 = (position - from_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = Vector2.RIGHT
	bounce_vel = push_dir * 480.0
	bounce_timer = 0.45
	cooldown = 0.9


func step_physics(dt: float, snake_pos: Vector2, needed_val: int, arena: Rect2, p_show_dots: bool, frozen: bool = false) -> void:
	show_dots = p_show_dots and kind == "normal" and value >= 1 and value <= 9
	_bob_phase += dt * (0.8 if frozen else 3.2)
	_spawn_scale = minf(1.0, _spawn_scale + dt * 4.5)
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - dt)

	if bounce_timer > 0.0:
		bounce_timer = maxf(0.0, bounce_timer - dt)
		position += bounce_vel * dt
		bounce_vel *= pow(0.05, dt)
	elif is_moving and not frozen:
		if kind == "normal" and value != needed_val:
			var from_head: Vector2 = position - snake_pos
			var dist_h: float = from_head.length()
			if dist_h < POLITE_AVOID_DIST and dist_h > 1.0 and patrol_vel.dot(-from_head) > 0.0:
				patrol_vel = patrol_vel.lerp(from_head.normalized() * patrol_vel.length(), dt * 4.0)
		position += patrol_vel * dt
		if position.x < arena.position.x + radius + 20.0 or position.x > arena.end.x - radius - 20.0:
			patrol_vel.x = -patrol_vel.x
		if position.y < arena.position.y + radius + 20.0 or position.y > arena.end.y - radius - 20.0:
			patrol_vel.y = -patrol_vel.y

	position.x = clampf(position.x, arena.position.x + radius + 16.0, arena.end.x - radius - 16.0)
	position.y = clampf(position.y, arena.position.y + radius + 16.0, arena.end.y - radius - 16.0)
	queue_redraw()


func _draw() -> void:
	var bob_offset: Vector2 = Vector2(0.0, sin(_bob_phase) * 5.0)
	var r: float = radius * _spawn_scale
	draw_circle(Vector2(0.0, r + 6.0), r * 0.45, Color(0.06, 0.09, 0.16, 0.10))

	if kind == "freeze":
		draw_circle(bob_offset, r, Color("#38bdf8"))
		draw_arc(bob_offset, r, 0.0, TAU, 36, Color("#e0f2fe"), 6.0)
		_draw_label_centered(bob_offset, "冰冻", 30, Color.WHITE)
		return
	if kind == "rainbow":
		draw_circle(bob_offset, r, Color.from_hsv(fmod(_bob_phase * 0.18, 1.0), 0.78, 1.0))
		draw_arc(bob_offset, r, 0.0, TAU, 36, Color("#fef08a"), 6.0)
		_draw_label_centered(bob_offset, "万能", 30, Color.WHITE)
		return

	# 普通水果或减法瘦身果
	if kind == "subtract":
		draw_circle(bob_offset, r + 6.0, Color(0.58, 0.20, 0.92, 0.35))
		draw_arc(bob_offset, r + 5.0, 0.0, TAU, 32, Color("#a855f7"), 5.0)

	var tex: Texture2D = GameData.load_texture_or_null(fruit_data.texture_path) if fruit_data != null else null
	if tex != null:
		var mod: Color = Color("#e9d5ff") if kind == "subtract" else Color.WHITE
		draw_texture_rect(tex, Rect2(bob_offset - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, mod)
	else:
		var col: Color = Color("#9333ea") if kind == "subtract" else (fruit_data.color if fruit_data != null else Color("#f43f5e"))
		draw_circle(bob_offset, r, col)
		draw_arc(bob_offset, r, 0.0, TAU, 32, Color.WHITE, 4.5)

	draw_circle(bob_offset, r * 0.56, Color(0.15, 0.08, 0.04, 0.26))
	if kind == "subtract":
		_draw_label_centered(bob_offset, str(value), int(r * 0.92), Color("#fef08a"))
	elif value >= 0 and value <= 10:
		var num_tex: Texture2D = GameData.get_number_texture(value)
		if num_tex != null:
			var s: float = r * 1.12
			draw_texture_rect(num_tex, Rect2(bob_offset - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), false)
		else:
			_draw_label_centered(bob_offset, str(value), int(r * 0.95), Color.WHITE)
	else:
		# 两位数（11..19）
		var t_tex: Texture2D = GameData.get_number_texture(value / 10)
		var o_tex: Texture2D = GameData.get_number_texture(value % 10)
		if t_tex != null and o_tex != null:
			var w: float = r * 0.86
			draw_texture_rect(t_tex, Rect2(bob_offset + Vector2(-w * 0.92, -w * 0.55), Vector2(w, w * 1.1)), false)
			draw_texture_rect(o_tex, Rect2(bob_offset + Vector2(-w * 0.08, -w * 0.55), Vector2(w, w * 1.1)), false)
		else:
			_draw_label_centered(bob_offset, str(value), int(r * 0.85), Color.WHITE)

	if show_dots:
		var rows: int = ceili(float(value) / 5.0)
		for i: int in range(value):
			var row: int = i / 5
			var col_i: int = i % 5
			var cols_in_row: int = (value - row * 5) if row == rows - 1 else 5
			var dx: float = (float(col_i) - float(cols_in_row - 1) * 0.5) * 16.0
			var dy: float = r + 18.0 + float(row) * 15.0
			draw_circle(bob_offset + Vector2(dx, dy), 6.0, fruit_data.color if fruit_data != null else Color.WHITE)


func _draw_label_centered(pos: Vector2, txt: String, font_size: int, col: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	draw_string_outline(font, pos + Vector2(-float(font_size) * 1.1, float(font_size) * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, float(font_size) * 2.2, font_size, 6, Color("#451a03"))
	draw_string(font, pos + Vector2(-float(font_size) * 1.1, float(font_size) * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, float(font_size) * 2.2, font_size, col)

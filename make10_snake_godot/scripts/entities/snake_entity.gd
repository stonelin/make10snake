class_name SnakeEntity
extends Node2D

## 独立小蛇实体：O(1) 环形轨迹缓冲 + 每物理帧单次缓存蛇身坐标 + 6 表情 + flip_v 防倒立 + 悬浮避让数字气泡 + 小云朵脱困

const HEAD_RADIUS: float = 52.0
const SEG_RADIUS: float = 38.0
const SEG_SPACING: float = 54.0
const TURN_SPEED: float = 7.4
const TRAIL_CAPACITY: int = 1600

var head_pos: Vector2 = Vector2(960.0, 540.0)
var head_angle: float = 0.0
var head_num: int = 7
var segments: Array[int] = []

var expr: String = "happy" # happy | open | joy | full | hungry | dizzy
var expr_timer: float = 0.0
var dizzy_timer: float = 0.0
var wave_timer: float = -1.0
var cloud_shield_timer: float = 0.0
var bubble_below: bool = false

var _self_hit_window: float = 0.0
var _self_hit_recent: int = 0

# O(1) 环形轨迹缓冲
var _trail_buf: PackedVector2Array = PackedVector2Array()
var _trail_head: int = 0
var _trail_count: int = 0

# 每物理帧只计算一次的蛇身坐标缓存
var cached_seg_positions: Array[Vector2] = []


func _ready() -> void:
	_trail_buf.resize(TRAIL_CAPACITY)


func reset(start_pos: Vector2, start_num: int) -> void:
	head_pos = start_pos
	head_angle = 0.0
	head_num = start_num
	segments.clear()
	cached_seg_positions.clear()

	if _trail_buf.size() != TRAIL_CAPACITY:
		_trail_buf.resize(TRAIL_CAPACITY)
	_trail_head = 0
	_trail_count = 1
	_trail_buf[0] = start_pos

	expr = "happy"
	expr_timer = 0.0
	dizzy_timer = 0.0
	wave_timer = -1.0
	cloud_shield_timer = 0.0
	_self_hit_window = 0.0
	_self_hit_recent = 0
	bubble_below = false
	queue_redraw()


func push_trail_point(pt: Vector2) -> void:
	if _trail_count > 0 and pt.distance_to(_trail_buf[_trail_head]) < 4.0:
		return
	_trail_head = (_trail_head + 1) % TRAIL_CAPACITY
	_trail_buf[_trail_head] = pt
	if _trail_count < TRAIL_CAPACITY:
		_trail_count += 1


func tick_timers(dt: float) -> void:
	if expr_timer > 0.0:
		expr_timer = maxf(0.0, expr_timer - dt)
		if expr_timer <= 0.0:
			expr = "happy"
	if dizzy_timer > 0.0:
		dizzy_timer = maxf(0.0, dizzy_timer - dt)
		if dizzy_timer <= 0.0 and expr == "dizzy":
			expr = "happy"
	if cloud_shield_timer > 0.0:
		cloud_shield_timer = maxf(0.0, cloud_shield_timer - dt)
	if _self_hit_window > 0.0:
		_self_hit_window = maxf(0.0, _self_hit_window - dt)
		if _self_hit_window <= 0.0:
			_self_hit_recent = 0
	if wave_timer >= 0.0:
		wave_timer += dt * 10.0
		if wave_timer > float(segments.size() + 3):
			wave_timer = -1.0


func step_movement(dt: float, speed: float, desired_angle: float, has_input: bool, near_fruit: bool, arena: Rect2, obstacles: Array[Dictionary] = []) -> Dictionary:
	if expr_timer <= 0.0 and dizzy_timer <= 0.0:
		expr = "open" if near_fruit else "happy"

	if has_input:
		var diff: float = angle_difference(head_angle, desired_angle)
		head_angle += clampf(diff, -TURN_SPEED * dt, TURN_SPEED * dt)

	var actual_speed: float = speed * (0.60 if dizzy_timer > 0.0 else 1.0)
	head_pos += Vector2.from_angle(head_angle) * actual_speed * dt
	bubble_below = (head_pos.y - arena.position.y) < 155.0

	# 撞墙检测
	var min_x: float = arena.position.x + HEAD_RADIUS
	var max_x: float = arena.end.x - HEAD_RADIUS
	var min_y: float = arena.position.y + HEAD_RADIUS
	var max_y: float = arena.end.y - HEAD_RADIUS
	var hit_x: bool = head_pos.x < min_x or head_pos.x > max_x
	var hit_y: bool = head_pos.y < min_y or head_pos.y > max_y

	var result: Dictionary = {"wall_hit": false, "self_hit": false, "obstacle_hit": false, "self_hit_pos": Vector2.ZERO, "cloud_triggered": false}
	if hit_x or hit_y:
		result["wall_hit"] = true
		var vel: Vector2 = Vector2.from_angle(head_angle)
		if hit_x:
			vel.x = -vel.x
			head_pos.x = clampf(head_pos.x, min_x, max_x)
		if hit_y:
			vel.y = -vel.y
			head_pos.y = clampf(head_pos.y, min_y, max_y)
		head_angle = vel.angle()

	# 障碍物碰撞检测（进阶 D 模式）
	for obs: Dictionary in obstacles:
		var op: Vector2 = obs["pos"]
		var orad: float = float(obs["radius"])
		var dist_o: float = head_pos.distance_to(op)
		if dist_o < HEAD_RADIUS + orad:
			result["obstacle_hit"] = true
			var push: Vector2 = (head_pos - op).normalized()
			if push.length_squared() < 0.01:
				push = Vector2.RIGHT
			head_pos = op + push * (HEAD_RADIUS + orad + 2.0)
			var vel_o: Vector2 = Vector2.from_angle(head_angle)
			head_angle = vel_o.bounce(push).angle()
			break

	push_trail_point(head_pos)
	rebuild_segment_cache()

	# 撞自己身体检测（忽略紧挨脖子的前 2 节）
	if segments.size() > 2 and cloud_shield_timer <= 0.0:
		for i: int in range(2, cached_seg_positions.size()):
			var sp: Vector2 = cached_seg_positions[i]
			if head_pos.distance_to(sp) < HEAD_RADIUS + SEG_RADIUS - 8.0:
				result["self_hit"] = true
				result["self_hit_pos"] = (head_pos + sp) * 0.5
				var push_dir: Vector2 = (head_pos - sp).normalized()
				if push_dir.length_squared() < 0.01:
					push_dir = Vector2.RIGHT
				head_pos = sp + push_dir * (HEAD_RADIUS + SEG_RADIUS - 4.0)
				var tangent: Vector2 = Vector2(-push_dir.y, push_dir.x)
				if tangent.dot(Vector2.from_angle(head_angle)) < 0.0:
					tangent = -tangent
				head_angle = (tangent * 0.75 + push_dir * 0.25).angle()
				expr = "dizzy"
				expr_timer = 0.45

				_self_hit_recent += 1
				_self_hit_window = 0.8
				if _self_hit_recent >= 2:
					cloud_shield_timer = 0.8
					_self_hit_recent = 0
					result["cloud_triggered"] = true
				break

	return result


func grow_segment(val: int) -> void:
	segments.append(val)
	expr = "joy"
	expr_timer = 0.55
	wave_timer = 0.0
	rebuild_segment_cache()


func pop_tail_segment() -> Vector2:
	var tail_pos: Vector2 = cached_seg_positions[cached_seg_positions.size() - 1] if not cached_seg_positions.is_empty() else head_pos
	if not segments.is_empty():
		segments.pop_back()
		rebuild_segment_cache()
	return tail_pos


func set_dizzy(duration: float) -> void:
	dizzy_timer = duration
	expr = "dizzy"


func set_expression(new_expr: String, duration: float) -> void:
	expr = new_expr
	expr_timer = duration


## 每物理帧单次采样蛇身各节坐标（O(trail) 反向读取环形缓冲）
func rebuild_segment_cache() -> void:
	cached_seg_positions.clear()
	if segments.is_empty() or _trail_count <= 0:
		return

	var target_dist: float = SEG_SPACING
	var acc: float = 0.0
	var seg_idx: int = 0
	var prev_pt: Vector2 = _trail_buf[_trail_head]

	for step: int in range(1, _trail_count):
		if seg_idx >= segments.size():
			break
		var idx: int = (_trail_head - step + TRAIL_CAPACITY) % TRAIL_CAPACITY
		var cur_pt: Vector2 = _trail_buf[idx]
		var seg_len: float = prev_pt.distance_to(cur_pt)
		if seg_len >= 0.001:
			while acc + seg_len >= target_dist and seg_idx < segments.size():
				var ratio: float = (target_dist - acc) / seg_len
				cached_seg_positions.append(prev_pt.lerp(cur_pt, ratio))
				seg_idx += 1
				target_dist += SEG_SPACING
			acc += seg_len
		prev_pt = cur_pt

	while cached_seg_positions.size() < segments.size():
		cached_seg_positions.append(prev_pt)


func _draw() -> void:
	var skin_id: String = String(SaveManager.data["equipped_skin"])
	var skin: SkinData = GameData.get_skin(skin_id)
	var seg_tex: Texture2D = GameData.get_skin_texture(skin_id, "body_segment.png")
	var badge_tex: Texture2D = GameData.get_skin_texture(skin_id, "badge_ten.png")
	if badge_tex == null:
		badge_tex = GameData.get_skin_texture("candy_snake", "badge_ten.png")
	var alpha: float = 0.58 if cloud_shield_timer > 0.0 else 1.0

	# 1. 从尾到头绘制蛇身
	for i: int in range(cached_seg_positions.size() - 1, -1, -1):
		var sp: Vector2 = cached_seg_positions[i]
		var wave_boost: float = 1.0
		if wave_timer >= 0.0:
			var d_wave: float = absf(wave_timer - float(i))
			if d_wave < 1.2:
				wave_boost = 1.0 + (1.2 - d_wave) * 0.22
		var r: float = maxf(20.0, SEG_RADIUS - float(i) * 0.25) * wave_boost

		if seg_tex != null:
			draw_texture_rect(seg_tex, Rect2(sp - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(1.0, 1.0, 1.0, alpha))
		else:
			var col: Color = skin.body_colors[i % skin.body_colors.size()]
			col.a = alpha
			draw_circle(sp, r, col)
			draw_circle(sp + Vector2(-r * 0.25, -r * 0.25), r * 0.28, Color(1.0, 1.0, 1.0, 0.35 * alpha))

		if badge_tex != null:
			var br: float = r * 0.62
			draw_texture_rect(badge_tex, Rect2(sp - Vector2(br, br), Vector2(br * 2.0, br * 2.0)), false, Color(1.0, 1.0, 1.0, alpha))
		else:
			draw_circle(sp, r * 0.55, Color(0.99, 0.94, 0.54, alpha))
			_draw_centered_num(sp, 10, int(r * 0.72), Color("#854d0e"))

	# 2. 小云朵脱困护盾
	if cloud_shield_timer > 0.0:
		draw_circle(head_pos, HEAD_RADIUS * 1.45, Color(1.0, 1.0, 1.0, 0.45))
		draw_arc(head_pos, HEAD_RADIUS * 1.45, 0.0, TAU, 32, Color("#38bdf8"), 4.0)

	# 3. 蛇头（向左游时 flip_v 防倒立）
	var head_tex: Texture2D = GameData.get_skin_texture(skin_id, "head_%s.png" % expr)
	var flip_v: bool = cos(head_angle) < 0.0
	var pop_scale: float = 1.0 + (0.16 if expr_timer > 0.35 and expr == "joy" else 0.0)
	var hr: float = HEAD_RADIUS * pop_scale

	draw_set_transform(head_pos, head_angle, Vector2(1.0, -1.0 if flip_v else 1.0))
	if head_tex != null:
		draw_texture_rect(head_tex, Rect2(Vector2(-hr, -hr), Vector2(hr * 2.0, hr * 2.0)), false, Color(1.0, 1.0, 1.0, alpha))
	else:
		var hc: Color = skin.head_color
		hc.a = alpha
		var sc: Color = skin.stroke_color
		sc.a = alpha
		draw_circle(Vector2.ZERO, hr, hc)
		draw_arc(Vector2.ZERO, hr, 0.0, TAU, 36, sc, 4.0)
		for ep: Vector2 in [Vector2(hr * 0.36, -hr * 0.38), Vector2(hr * 0.36, hr * 0.38)]:
			draw_circle(ep, hr * 0.24, Color.WHITE)
			if expr == "joy":
				draw_arc(ep, hr * 0.14, PI, TAU, 12, Color("#0f172a"), 3.5)
			elif expr == "dizzy":
				draw_arc(ep, hr * 0.14, 0.0, TAU, 12, Color("#0f172a"), 3.0)
			else:
				draw_circle(ep + Vector2(3.0, 0.0), hr * 0.12, Color("#0f172a"))
		if expr == "full":
			draw_circle(Vector2(hr * 0.1, -hr * 0.65), hr * 0.24, Color("#fda4af"))
			draw_circle(Vector2(hr * 0.1, hr * 0.65), hr * 0.24, Color("#fda4af"))
		elif expr == "open":
			draw_circle(Vector2(hr * 0.72, 0.0), hr * 0.22, Color("#be123c"))
		elif expr == "hungry":
			draw_arc(Vector2(hr * 0.55, 0.0), hr * 0.18, PI * 0.65, PI * 1.35, 10, Color("#0f172a"), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 悬浮正立数字气泡（顶部边缘智能避让，放大便于手机端一眼看清）
	var offset_y: float = 92.0 if bubble_below else -92.0
	var b_pos: Vector2 = head_pos + Vector2(0.0, offset_y)
	var bubble_tex: Texture2D = GameData.get_skin_texture(skin_id, "head_number_bubble.png")
	if bubble_tex == null:
		bubble_tex = GameData.get_skin_texture("candy_snake", "head_number_bubble.png")
	if bubble_tex != null:
		draw_texture_rect(bubble_tex, Rect2(b_pos - Vector2(48.0, 48.0), Vector2(96.0, 96.0)), false)
	else:
		draw_circle(b_pos, 42.0, Color("#ffffff"))
		draw_arc(b_pos, 42.0, 0.0, TAU, 32, Color("#0ea5e9"), 5.0)

	if head_num >= 0 and head_num <= 10:
		var num_tex: Texture2D = GameData.get_number_texture(head_num)
		if num_tex != null:
			draw_texture_rect(num_tex, Rect2(b_pos - Vector2(31.0, 31.0), Vector2(62.0, 62.0)), false)
		else:
			_draw_centered_num(b_pos, head_num, 48, Color("#0f172a"))
	else:
		# 两位数（11..19）用两个艺术数字拼接绘制
		var tens: int = head_num / 10
		var ones: int = head_num % 10
		var t_tex: Texture2D = GameData.get_number_texture(tens)
		var o_tex: Texture2D = GameData.get_number_texture(ones)
		if t_tex != null and o_tex != null:
			draw_texture_rect(t_tex, Rect2(b_pos + Vector2(-42.0, -24.0), Vector2(46.0, 48.0)), false)
			draw_texture_rect(o_tex, Rect2(b_pos + Vector2(-4.0, -24.0), Vector2(46.0, 48.0)), false)
		else:
			_draw_centered_num(b_pos, head_num, 42, Color("#0f172a"))


func _draw_centered_num(pos: Vector2, num: int, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var s: String = str(num)
	draw_string_outline(font, pos + Vector2(-float(font_size) * 0.6, float(font_size) * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, float(font_size) * 1.2, font_size, 6, Color("#451a03"))
	draw_string(font, pos + Vector2(-float(font_size) * 0.6, float(font_size) * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, float(font_size) * 1.2, font_size, color)

class_name CandyJoystick
extends Control

## 精致糖果虚拟摇杆（支持动态浮现 / 固定左下 / 固定右下，带 12% 死区，位于 HUD 下方防误触）
## 修复：使用 set_anchors_and_offsets_preset 满屏铺开 + _unhandled_input 全局触控捕获 + 待机时柔和可见

const OUTER_RADIUS: float = 132.0
const KNOB_RADIUS: float = 62.0
const DEADZONE: float = 0.12

var direction: Vector2 = Vector2.ZERO
var is_pressed: bool = false

var _touch_index: int = -1
var _base_pos: Vector2 = Vector2(230.0, 860.0)
var _knob_offset: Vector2 = Vector2.ZERO
var _visible_alpha: float = 0.65
var _keyboard_hidden: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_reset_rest_pos)
	call_deferred("_reset_rest_pos")


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reset_rest_pos()


func _get_viewport_size() -> Vector2:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 10.0:
		return Vector2(1920.0, 1080.0)
	return vp


func _reset_rest_pos() -> void:
	if is_pressed:
		return
	var mode: String = String(SaveManager.get_setting("joystick_mode", "floating"))
	var sz: Vector2 = _get_viewport_size()
	if mode == "fixed_right":
		_base_pos = Vector2(sz.x - 220.0, sz.y - 200.0)
	else:
		_base_pos = Vector2(220.0, sz.y - 200.0)
	queue_redraw()


func get_exclusion_rect() -> Rect2:
	var mode: String = String(SaveManager.get_setting("joystick_mode", "floating"))
	if mode == "floating":
		return Rect2()
	_reset_rest_pos()
	return Rect2(_base_pos - Vector2(170.0, 170.0), Vector2(340.0, 340.0))


func notify_keyboard_used() -> void:
	_keyboard_hidden = true
	if not is_pressed:
		direction = Vector2.ZERO


func reset_state() -> void:
	_touch_index = -1
	is_pressed = false
	_knob_offset = Vector2.ZERO
	direction = Vector2.ZERO
	_keyboard_hidden = not GameManager.is_mobile_device()
	_visible_alpha = 0.0 if _keyboard_hidden else 0.58
	_reset_rest_pos()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var mode: String = String(SaveManager.get_setting("joystick_mode", "floating"))

	# 虚拟摇杆仅响应真实触屏事件；PC 鼠标按住用于冲刺与指哪游哪，不再唤起摇杆
	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event
		var pos: Vector2 = get_canvas_transform().affine_inverse() * ev.position
		if ev.pressed and _touch_index == -1:
			if _can_start_at(pos, mode):
				_touch_index = ev.index
				_start_drag(pos, mode)
				get_viewport().set_input_as_handled()
		elif not ev.pressed and ev.index == _touch_index:
			_end_drag()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var ev_d: InputEventScreenDrag = event
		if ev_d.index == _touch_index:
			var pos_d: Vector2 = get_canvas_transform().affine_inverse() * ev_d.position
			_update_drag(pos_d)
			get_viewport().set_input_as_handled()


func _can_start_at(pos: Vector2, mode: String) -> bool:
	# 顶部 HUD 区域不唤起摇杆
	if pos.y < 126.0:
		return false
	if mode == "floating":
		return true
	_reset_rest_pos()
	return pos.distance_to(_base_pos) <= OUTER_RADIUS * 2.2


func _start_drag(pos: Vector2, mode: String) -> void:
	_keyboard_hidden = false
	is_pressed = true
	if mode == "floating":
		var sz: Vector2 = _get_viewport_size()
		_base_pos = Vector2(
			clampf(pos.x, OUTER_RADIUS + 20.0, sz.x - OUTER_RADIUS - 20.0),
			clampf(pos.y, 130.0 + OUTER_RADIUS, sz.y - OUTER_RADIUS - 20.0)
		)
		_knob_offset = Vector2.ZERO
		direction = Vector2.ZERO
	else:
		_reset_rest_pos()
		_update_drag(pos)
	queue_redraw()


func _update_drag(pos: Vector2) -> void:
	var delta: Vector2 = pos - _base_pos
	var dist: float = delta.length()
	if dist > OUTER_RADIUS:
		delta = delta.normalized() * OUTER_RADIUS
		dist = OUTER_RADIUS
	_knob_offset = delta
	var ratio: float = dist / OUTER_RADIUS
	if ratio >= DEADZONE:
		direction = delta.normalized()
	else:
		direction = Vector2.ZERO
	queue_redraw()


func _end_drag() -> void:
	_touch_index = -1
	is_pressed = false
	_knob_offset = Vector2.ZERO
	direction = Vector2.ZERO
	_reset_rest_pos()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var target_alpha: float = 0.0
	if is_pressed:
		target_alpha = 0.95
	elif not _keyboard_hidden:
		# 即使动态模式也在左下角保持 0.58 柔和可见，让一年级孩子一眼知道怎么操作！
		target_alpha = 0.58
	_visible_alpha = lerpf(_visible_alpha, target_alpha, clampf(delta * 12.0, 0.0, 1.0))
	if _visible_alpha > 0.01:
		queue_redraw()


func _draw() -> void:
	if _visible_alpha <= 0.01:
		return
	var base_tex: Texture2D = GameData.load_texture_or_null("res://assets/ui/joystick_base.png")
	var knob_tex: Texture2D = GameData.load_texture_or_null("res://assets/ui/joystick_knob.png")
	var mod: Color = Color(1.0, 1.0, 1.0, _visible_alpha)

	if base_tex != null:
		draw_texture_rect(base_tex, Rect2(_base_pos - Vector2(OUTER_RADIUS, OUTER_RADIUS), Vector2(OUTER_RADIUS * 2.0, OUTER_RADIUS * 2.0)), false, mod)
	else:
		draw_circle(_base_pos, OUTER_RADIUS, Color(1.0, 1.0, 1.0, 0.42 * _visible_alpha))
		draw_arc(_base_pos, OUTER_RADIUS, 0.0, TAU, 48, Color(0.14, 0.68, 0.95, 0.85 * _visible_alpha), 6.0)
		# 四个方向小圆点提示
		for a: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			var pt: Vector2 = _base_pos + Vector2.from_angle(a) * (OUTER_RADIUS - 22.0)
			draw_circle(pt, 6.0, Color(0.14, 0.68, 0.95, 0.65 * _visible_alpha))

	var knob_pos: Vector2 = _base_pos + _knob_offset
	if knob_tex != null:
		draw_texture_rect(knob_tex, Rect2(knob_pos - Vector2(KNOB_RADIUS, KNOB_RADIUS), Vector2(KNOB_RADIUS * 2.0, KNOB_RADIUS * 2.0)), false, mod)
	else:
		draw_circle(knob_pos, KNOB_RADIUS, Color(0.20, 0.83, 0.60, 0.95 * _visible_alpha))
		draw_arc(knob_pos, KNOB_RADIUS, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.9 * _visible_alpha), 4.0)
		draw_circle(knob_pos + Vector2(-14.0, -16.0), 15.0, Color(1.0, 1.0, 1.0, 0.45 * _visible_alpha))

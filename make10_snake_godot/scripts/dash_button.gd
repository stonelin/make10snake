class_name DashButton
extends Control

## 糖果冲刺按钮（手机右下角/固定右下摇杆时切左下角；PC 兼容空格键与鼠标左键按住；含 2.5s 能量环）

const BTN_RADIUS: float = 68.0
const DRAIN_RATE: float = 0.40   # 满能量可连续冲刺 2.5 秒
const REFILL_RATE: float = 0.67  # 松手约 1.5 秒自动回满

var is_dashing: bool = false
var energy: float = 1.0

var _touch_index: int = -1
var _touch_held: bool = false
var _mouse_held: bool = false
var _btn_pos: Vector2 = Vector2(1720.0, 880.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_update_pos)
	call_deferred("_update_pos")


func reset_state() -> void:
	_touch_index = -1
	_touch_held = false
	_mouse_held = false
	is_dashing = false
	energy = 1.0
	_update_pos()


func refill_energy() -> void:
	energy = 1.0
	queue_redraw()


func _update_pos() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 10.0:
		vp = Vector2(1920.0, 1080.0)
	var joy_mode: String = String(SaveManager.get_setting("joystick_mode", "floating"))
	if joy_mode == "fixed_right":
		_btn_pos = Vector2(190.0, vp.y - 190.0)
	else:
		_btn_pos = Vector2(vp.x - 190.0, vp.y - 190.0)
	queue_redraw()


func get_exclusion_rect() -> Rect2:
	if not GameManager.is_mobile_device():
		return Rect2()
	return Rect2(_btn_pos - Vector2(110.0, 110.0), Vector2(220.0, 220.0))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event
		var pos: Vector2 = get_canvas_transform().affine_inverse() * ev.position
		if ev.pressed and _touch_index == -1 and pos.distance_to(_btn_pos) <= BTN_RADIUS * 1.35:
			_touch_index = ev.index
			_touch_held = true
			get_viewport().set_input_as_handled()
		elif not ev.pressed and ev.index == _touch_index:
			_touch_index = -1
			_touch_held = false
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var pos_m: Vector2 = get_canvas_transform().affine_inverse() * mb.position
			if mb.pressed and pos_m.y >= 140.0:
				_mouse_held = true
			elif not mb.pressed:
				_mouse_held = false


func _process(delta: float) -> void:
	if not visible:
		is_dashing = false
		return
	var want_dash: bool = _touch_held or _mouse_held or Input.is_key_pressed(KEY_SPACE)
	if want_dash and energy > 0.04:
		is_dashing = true
		energy = maxf(0.0, energy - DRAIN_RATE * delta)
		if energy <= 0.01:
			is_dashing = false
	else:
		is_dashing = false
		energy = minf(1.0, energy + REFILL_RATE * delta)
	queue_redraw()


func _draw() -> void:
	# PC 端不显示右下角冲刺按钮（仍保留空格与鼠标左键按住冲刺，能量环显示在逗蛇棒上）
	if not GameManager.is_mobile_device():
		return
	var scale_f: float = 0.92 if is_dashing else 1.0
	var r: float = BTN_RADIUS * scale_f
	# 能量外环底槽
	draw_arc(_btn_pos, r + 10.0, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.45), 10.0)
	# 能量外环填充
	if energy > 0.01:
		var ring_col: Color = Color("#f59e0b") if is_dashing else Color("#22c55e")
		draw_arc(_btn_pos, r + 10.0, -PI * 0.5, -PI * 0.5 + TAU * energy, 40, ring_col, 10.0)

	# 按钮主体
	var bg_col: Color = Color("#f97316") if is_dashing else Color("#fb923c")
	draw_circle(_btn_pos, r, bg_col)
	draw_arc(_btn_pos, r, 0.0, TAU, 36, Color.WHITE, 5.0)
	draw_circle(_btn_pos + Vector2(-r * 0.28, -r * 0.30), r * 0.24, Color(1.0, 1.0, 1.0, 0.38))

	var font: Font = ThemeDB.fallback_font
	var dash_txt: String = I18n.t("hud_dash")
	var fsz: int = 26 if I18n.lang == "en" else 34
	draw_string_outline(font, _btn_pos + Vector2(-56.0, 10.0), dash_txt, HORIZONTAL_ALIGNMENT_CENTER, 112.0, fsz, 6, Color("#7c2d12"))
	draw_string(font, _btn_pos + Vector2(-56.0, 10.0), dash_txt, HORIZONTAL_ALIGNMENT_CENTER, 112.0, fsz, Color.WHITE)

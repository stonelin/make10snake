class_name RestGuardOverlay
extends ColorRect

## 无尽模式 10 分钟护眼休息锁 + 5 分钟倒计时 + 家长两位数乘法解锁弹窗（支持中英双语）

signal unlocked()
signal go_home_requested()

var _title_lbl: Label
var _desc_lbl: Label
var _countdown_lbl: Label
var _btn_continue: Button
var _btn_home: Button
var _btn_parent_open: Button

var _rest_box: VBoxContainer
var _parent_box: VBoxContainer
var _p_title_lbl: Label
var _eq_lbl: Label
var _ans_lbl: Label
var _err_lbl: Label
var _btn_del: Button
var _btn_ok: Button
var _btn_chg: Button
var _btn_back: Button

var _factor_a: int = 12
var _factor_b: int = 12
var _typed_ans: String = ""
var _tick_accum: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	color = Color(0.05, 0.11, 0.20, 0.72)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(820.0, 620.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#ffffff")
	sb.border_color = Color("#38bdf8")
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(30)
	sb.content_margin_left = 36.0
	sb.content_margin_right = 36.0
	sb.content_margin_top = 30.0
	sb.content_margin_bottom = 30.0
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.alignment = BoxContainer.ALIGNMENT_CENTER
	root_v.add_theme_constant_override("separation", 18)
	card.add_child(root_v)

	_rest_box = VBoxContainer.new()
	_rest_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_rest_box.add_theme_constant_override("separation", 20)
	root_v.add_child(_rest_box)

	_title_lbl = _make_label("", 44, Color("#0369a1"))
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rest_box.add_child(_title_lbl)

	_desc_lbl = _make_label("", 26, Color("#334155"))
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rest_box.add_child(_desc_lbl)

	var cd_card: PanelContainer = PanelContainer.new()
	var cd_sb: StyleBoxFlat = StyleBoxFlat.new()
	cd_sb.bg_color = Color("#fef9c3")
	cd_sb.border_color = Color("#f59e0b")
	cd_sb.set_border_width_all(3)
	cd_sb.set_corner_radius_all(20)
	cd_sb.content_margin_left = 24.0
	cd_sb.content_margin_right = 24.0
	cd_sb.content_margin_top = 14.0
	cd_sb.content_margin_bottom = 14.0
	cd_card.add_theme_stylebox_override("panel", cd_sb)
	_countdown_lbl = _make_label("", 36, Color("#b45309"))
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_card.add_child(_countdown_lbl)
	_rest_box.add_child(cd_card)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 20)
	_rest_box.add_child(act_row)

	_btn_continue = _make_btn("", Color("#22c55e"), Vector2(300.0, 76.0), 26)
	_btn_continue.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		unlocked.emit()
	)
	act_row.add_child(_btn_continue)

	_btn_parent_open = _make_btn("", Color("#8b5cf6"), Vector2(210.0, 76.0), 26)
	_btn_parent_open.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_parent_verify()
	)
	act_row.add_child(_btn_parent_open)

	_btn_home = _make_btn("", Color("#64748b"), Vector2(210.0, 76.0), 26)
	_btn_home.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		go_home_requested.emit()
	)
	act_row.add_child(_btn_home)

	_parent_box = VBoxContainer.new()
	_parent_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_parent_box.add_theme_constant_override("separation", 14)
	_parent_box.visible = false
	root_v.add_child(_parent_box)

	_p_title_lbl = _make_label("", 34, Color("#6d28d9"))
	_p_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_parent_box.add_child(_p_title_lbl)

	_eq_lbl = _make_label("23 × 14 = ?", 44, Color("#0f172a"))
	_eq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_parent_box.add_child(_eq_lbl)

	var ans_card: PanelContainer = PanelContainer.new()
	ans_card.custom_minimum_size = Vector2(320.0, 68.0)
	ans_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var a_sb: StyleBoxFlat = StyleBoxFlat.new()
	a_sb.bg_color = Color("#f1f5f9")
	a_sb.border_color = Color("#8b5cf6")
	a_sb.set_border_width_all(3)
	a_sb.set_corner_radius_all(16)
	ans_card.add_theme_stylebox_override("panel", a_sb)
	_ans_lbl = _make_label("", 34, Color("#1e293b"))
	_ans_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ans_card.add_child(_ans_lbl)
	_parent_box.add_child(ans_card)

	_err_lbl = _make_label("", 22, Color("#dc2626"))
	_err_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_parent_box.add_child(_err_lbl)

	var kp_grid: GridContainer = GridContainer.new()
	kp_grid.columns = 5
	kp_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	kp_grid.add_theme_constant_override("h_separation", 12)
	kp_grid.add_theme_constant_override("v_separation", 12)
	_parent_box.add_child(kp_grid)

	for d: int in [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]:
		var digit_str: String = str(d)
		var kb: Button = _make_btn(digit_str, Color("#0ea5e9"), Vector2(104.0, 66.0), 30)
		kb.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_append_digit(digit_str)
		)
		kp_grid.add_child(kb)

	var p_act: HBoxContainer = HBoxContainer.new()
	p_act.alignment = BoxContainer.ALIGNMENT_CENTER
	p_act.add_theme_constant_override("separation", 16)
	_parent_box.add_child(p_act)

	_btn_del = _make_btn("", Color("#f59e0b"), Vector2(140.0, 68.0), 24)
	_btn_del.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_backspace()
	)
	p_act.add_child(_btn_del)

	_btn_ok = _make_btn("", Color("#16a34a"), Vector2(200.0, 68.0), 26)
	_btn_ok.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_submit_answer()
	)
	p_act.add_child(_btn_ok)

	_btn_chg = _make_btn("", Color("#64748b"), Vector2(140.0, 68.0), 24)
	_btn_chg.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_new_question()
	)
	p_act.add_child(_btn_chg)

	_btn_back = _make_btn("", Color("#94a3b8"), Vector2(120.0, 68.0), 24)
	_btn_back.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_parent_box.visible = false
		_rest_box.visible = true
	)
	p_act.add_child(_btn_back)


func _sync_texts() -> void:
	_title_lbl.text = I18n.t("rest_title")
	_desc_lbl.text = I18n.t("rest_desc")
	_btn_continue.text = I18n.t("btn_rest_continue")
	_btn_parent_open.text = I18n.t("btn_parent_unlock")
	_p_title_lbl.text = I18n.t("parent_title")
	_btn_del.text = I18n.t("btn_del")
	_btn_ok.text = I18n.t("btn_confirm_unlock")
	_btn_chg.text = I18n.t("btn_new_q")
	_btn_back.text = I18n.t("btn_back")


func open_rest_guard(home_btn_text: String = "") -> void:
	_sync_texts()
	_btn_home.text = home_btn_text if not home_btn_text.is_empty() else I18n.t("btn_home")
	_rest_box.visible = true
	_parent_box.visible = false
	visible = true
	_refresh_countdown()


func _process(delta: float) -> void:
	if not visible:
		return
	_tick_accum += delta
	if _tick_accum >= 0.4:
		_tick_accum = 0.0
		_refresh_countdown()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _parent_box.visible:
		return
	if event is InputEventKey:
		var k: InputEventKey = event
		if not k.pressed or k.echo:
			return
		if k.keycode >= KEY_0 and k.keycode <= KEY_9:
			_append_digit(str(k.keycode - KEY_0))
			get_viewport().set_input_as_handled()
		elif k.keycode >= KEY_KP_0 and k.keycode <= KEY_KP_9:
			_append_digit(str(k.keycode - KEY_KP_0))
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_BACKSPACE:
			_backspace()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
			_submit_answer()
			get_viewport().set_input_as_handled()


func _refresh_countdown() -> void:
	var rem: int = SaveManager.get_rest_remaining_sec()
	if rem <= 0:
		_countdown_lbl.text = I18n.t("rest_ready")
		_btn_continue.disabled = false
		_btn_continue.modulate.a = 1.0
	else:
		var mm: int = rem / 60
		var ss: int = rem % 60
		_countdown_lbl.text = I18n.t("rest_cd", [mm, ss])
		_btn_continue.disabled = true
		_btn_continue.modulate.a = 0.45


func _open_parent_verify() -> void:
	_sync_texts()
	_rest_box.visible = false
	_parent_box.visible = true
	_new_question()


func _new_question() -> void:
	var pool_a: Array[int] = []
	for x: int in range(12, 49):
		if x % 10 != 0:
			pool_a.append(x)
	var pool_b: Array[int] = []
	for y: int in range(12, 29):
		if y % 10 != 0:
			pool_b.append(y)
	_factor_a = pool_a[randi() % pool_a.size()]
	_factor_b = pool_b[randi() % pool_b.size()]
	_typed_ans = ""
	_eq_lbl.text = "%d × %d = ?" % [_factor_a, _factor_b]
	_ans_lbl.text = I18n.t("parent_placeholder")
	_err_lbl.text = ""


func _append_digit(d: String) -> void:
	if _typed_ans.length() >= 4:
		return
	_typed_ans += d
	_ans_lbl.text = _typed_ans
	_err_lbl.text = ""


func _backspace() -> void:
	if _typed_ans.length() > 0:
		_typed_ans = _typed_ans.substr(0, _typed_ans.length() - 1)
	_ans_lbl.text = _typed_ans if _typed_ans.length() > 0 else I18n.t("parent_placeholder")


func _submit_answer() -> void:
	if _typed_ans.is_empty():
		_err_lbl.text = I18n.t("parent_empty")
		return
	var expected: int = _factor_a * _factor_b
	if int(_typed_ans) == expected:
		SaveManager.parent_unlock_endless()
		AudioManager.play_victory()
		visible = false
		unlocked.emit()
	else:
		AudioManager.play_too_big()
		_new_question()
		_err_lbl.text = I18n.t("parent_wrong")


func _make_label(txt: String, font_size: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _make_btn(txt: String, bg: Color, min_sz: Vector2, font_size: int) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(18)
	b.add_theme_stylebox_override("normal", sb)
	return b

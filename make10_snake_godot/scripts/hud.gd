class_name GameHUD
extends Control

## 局内顶部 HUD：进度条、连击徽章、无尽护眼倒计时、B方案顶部居中超大目标牌、果篮十格阵与防误触按钮

signal pause_requested()

var _target_label: Label
var _progress_bar: ProgressBar
var _progress_text: Label
var _combo_panel: PanelContainer
var _combo_label: Label
var _hunger_panel: PanelContainer
var _hunger_bar: ProgressBar
var _timer_panel: PanelContainer
var _timer_label: Label
var _mode_badge: Label
var _sound_btn: Button
var _music_btn: Button
var _fs_btn: Button

var _center_target_panel: PanelContainer
var _center_target_label: Label
var _last_center_target: int = -1

var _intro_backdrop: ColorRect
var _intro_card: PanelContainer
var _intro_subtitle: Label
var _intro_number: Label
var _intro_tween: Tween

var _ten_frame_panel: PanelContainer
var _tf_cells: Array[ColorRect] = []
var _tf_head_num: int = 7
var _tf_visible: bool = true
var _shake_timer: float = 0.0
var _overflow_beans: Array[Dictionary] = []

var _toast_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 24.0
	top_bar.offset_right = -24.0
	top_bar.offset_top = 12.0
	top_bar.offset_bottom = 132.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 14)
	add_child(top_bar)

	# 左侧：模式 + 进度 + 连击 + 饱食
	var left_box: HBoxContainer = HBoxContainer.new()
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_theme_constant_override("separation", 10)
	top_bar.add_child(left_box)

	var target_panel: PanelContainer = _make_pill_panel(Color("#fff7ed"), Color("#fdba74"))
	var target_h: HBoxContainer = HBoxContainer.new()
	target_h.add_theme_constant_override("separation", 8)
	_mode_badge = _make_label("凑10", 26, Color("#c2410c"))
	_target_label = _make_label("第1关", 22, Color("#9a3412"))
	target_h.add_child(_mode_badge)
	target_h.add_child(_target_label)
	target_panel.add_child(target_h)
	left_box.add_child(target_panel)

	var prog_panel: PanelContainer = _make_pill_panel(Color("#ffffff"), Color("#7dd3fc"))
	var prog_h: HBoxContainer = HBoxContainer.new()
	prog_h.add_theme_constant_override("separation", 10)
	var star_lbl: Label = _make_label("★", 26, Color("#eab308"))
	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(128.0, 22.0)
	_progress_bar.show_percentage = false
	_progress_bar.max_value = 10.0
	_progress_text = _make_label("0/10", 24, Color("#0f172a"))
	prog_h.add_child(star_lbl)
	prog_h.add_child(_progress_bar)
	prog_h.add_child(_progress_text)
	prog_panel.add_child(prog_h)
	left_box.add_child(prog_panel)

	_combo_panel = _make_pill_panel(Color("#fef3c7"), Color("#f59e0b"))
	_combo_label = _make_label("3连击!", 24, Color("#b45309"))
	_combo_panel.add_child(_combo_label)
	_combo_panel.visible = false
	left_box.add_child(_combo_panel)

	_hunger_panel = _make_pill_panel(Color("#f0fdf4"), Color("#4ade80"))
	var h_box: HBoxContainer = HBoxContainer.new()
	h_box.add_theme_constant_override("separation", 8)
	var h_lbl: Label = _make_label(I18n.t("hud_fullness"), 22, Color("#15803d"))
	_hunger_bar = ProgressBar.new()
	_hunger_bar.custom_minimum_size = Vector2(96.0, 22.0)
	_hunger_bar.show_percentage = false
	_hunger_bar.max_value = 100.0
	_hunger_bar.value = 100.0
	h_box.add_child(h_lbl)
	h_box.add_child(_hunger_bar)
	_hunger_panel.add_child(h_box)
	_hunger_panel.visible = false
	left_box.add_child(_hunger_panel)

	# 中间弹性占位 + B方案醒目目标数牌 / 果篮十格阵
	var spacer_l: Control = Control.new()
	spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer_l)

	# B 方案顶部居中醒目目标数牌
	_center_target_panel = PanelContainer.new()
	_center_target_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ct_sb: StyleBoxFlat = StyleBoxFlat.new()
	ct_sb.bg_color = Color("#7c3aed")
	ct_sb.border_color = Color("#fde047")
	ct_sb.set_border_width_all(5)
	ct_sb.set_corner_radius_all(30)
	ct_sb.content_margin_left = 34.0
	ct_sb.content_margin_right = 34.0
	ct_sb.content_margin_top = 12.0
	ct_sb.content_margin_bottom = 12.0
	ct_sb.shadow_color = Color(0.49, 0.23, 0.93, 0.40)
	ct_sb.shadow_size = 12
	_center_target_panel.add_theme_stylebox_override("panel", ct_sb)
	_center_target_label = _make_label("当前目标：凑 12", 42, Color("#fef08a"))
	_center_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_target_panel.add_child(_center_target_label)
	_center_target_panel.visible = false
	top_bar.add_child(_center_target_panel)

	_ten_frame_panel = _make_pill_panel(Color("#fffbeb"), Color("#f59e0b"))
	var tf_grid: GridContainer = GridContainer.new()
	tf_grid.columns = 5
	tf_grid.add_theme_constant_override("h_separation", 8)
	tf_grid.add_theme_constant_override("v_separation", 8)
	for i: int in range(10):
		var cell: ColorRect = ColorRect.new()
		cell.custom_minimum_size = Vector2(36.0, 36.0)
		cell.color = Color("#e2e8f0")
		tf_grid.add_child(cell)
		_tf_cells.append(cell)
	_ten_frame_panel.add_child(tf_grid)
	top_bar.add_child(_ten_frame_panel)

	var spacer_r: Control = Control.new()
	spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer_r)

	# 右侧：无尽护眼倒计时 + 音频与暂停按钮（mouse_filter = STOP 严格拦截防误触摇杆）
	var right_box: HBoxContainer = HBoxContainer.new()
	right_box.add_theme_constant_override("separation", 10)
	top_bar.add_child(right_box)

	_timer_panel = _make_pill_panel(Color("#eff6ff"), Color("#38bdf8"))
	_timer_label = _make_label("限时 10:00", 24, Color("#0369a1"))
	_timer_panel.add_child(_timer_label)
	_timer_panel.visible = false
	right_box.add_child(_timer_panel)

	_music_btn = _make_icon_btn("乐")
	_music_btn.pressed.connect(_on_toggle_music)
	right_box.add_child(_music_btn)

	_sound_btn = _make_icon_btn("音")
	_sound_btn.pressed.connect(_on_toggle_sound)
	right_box.add_child(_sound_btn)

	if not GameManager.is_mobile_device():
		_fs_btn = _make_icon_btn("全")
		_fs_btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			GameManager.toggle_fullscreen()
		)
		GameManager.fullscreen_changed.connect(_sync_fs_icon)
		right_box.add_child(_fs_btn)
		_sync_fs_icon(GameManager.is_fullscreen())

	var pause_btn: Button = _make_icon_btn("||")
	pause_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		pause_requested.emit()
	)
	right_box.add_child(pause_btn)

	# 成就弹窗容器
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_box.offset_left = -300.0
	_toast_box.offset_right = 300.0
	_toast_box.offset_top = 136.0
	_toast_box.offset_bottom = 276.0
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

	# 进阶模式目标登场动画遮罩（短暂暂停展示本轮目标）
	_intro_backdrop = ColorRect.new()
	_intro_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_backdrop.color = Color(0.06, 0.10, 0.22, 0.36)
	_intro_backdrop.visible = false
	add_child(_intro_backdrop)

	var ic: CenterContainer = CenterContainer.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_backdrop.add_child(ic)

	_intro_card = PanelContainer.new()
	_intro_card.custom_minimum_size = Vector2(520.0, 250.0)
	_intro_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var isb: StyleBoxFlat = StyleBoxFlat.new()
	isb.bg_color = Color("#7c3aed")
	isb.border_color = Color("#fde047")
	isb.set_border_width_all(8)
	isb.set_corner_radius_all(38)
	isb.content_margin_left = 44.0
	isb.content_margin_right = 44.0
	isb.content_margin_top = 28.0
	isb.content_margin_bottom = 28.0
	isb.shadow_color = Color(0.49, 0.23, 0.93, 0.55)
	isb.shadow_size = 22
	_intro_card.add_theme_stylebox_override("panel", isb)
	ic.add_child(_intro_card)

	var ivb: VBoxContainer = VBoxContainer.new()
	ivb.alignment = BoxContainer.ALIGNMENT_CENTER
	ivb.add_theme_constant_override("separation", 10)
	_intro_card.add_child(ivb)

	_intro_subtitle = _make_label("本轮目标", 34, Color("#e9d5ff"))
	_intro_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ivb.add_child(_intro_subtitle)

	_intro_number = _make_label("凑 12", 84, Color("#fef08a"))
	_intro_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ivb.add_child(_intro_number)

	_sync_audio_icons()


func play_target_intro(target_val: int, is_first: bool, on_done: Callable) -> void:
	hide_target_intro()
	_intro_subtitle.text = I18n.t("intro_first") if is_first else I18n.t("intro_switch")
	_intro_number.text = I18n.t("intro_num", [target_val])
	_intro_backdrop.visible = true
	_intro_backdrop.modulate.a = 0.0
	_intro_card.pivot_offset = _intro_card.custom_minimum_size * 0.5
	_intro_card.scale = Vector2(0.35, 0.35)

	_intro_tween = create_tween()
	_intro_tween.set_parallel(true)
	_intro_tween.tween_property(_intro_backdrop, "modulate:a", 1.0, 0.18)
	_intro_tween.tween_property(_intro_card, "scale", Vector2(1.12, 1.12), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro_tween.chain().tween_property(_intro_card, "scale", Vector2.ONE, 0.12)
	_intro_tween.chain().tween_interval(0.70)
	_intro_tween.chain().set_parallel(true)
	_intro_tween.tween_property(_intro_card, "scale", Vector2(0.55, 0.55), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_intro_tween.tween_property(_intro_backdrop, "modulate:a", 0.0, 0.22)
	_intro_tween.chain().tween_callback(func() -> void:
		_intro_backdrop.visible = false
		if on_done.is_valid():
			on_done.call()
	)


func hide_target_intro() -> void:
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	if _intro_backdrop != null:
		_intro_backdrop.visible = false


func update_state(stage_title: String, target_sum: int, correct: int, goal: int, combo: int, head_num: int, hint_visible: bool, hunger_ratio: float = -1.0, show_center_target: bool = false, endless_remain_sec: float = -1.0) -> void:
	_mode_badge.text = I18n.t("hud_make", [target_sum])
	_target_label.text = stage_title
	if goal > 0:
		_progress_bar.max_value = float(goal)
		_progress_bar.value = float(correct)
		_progress_text.text = "%d/%d" % [correct, goal]
	else:
		_progress_bar.max_value = 10.0
		_progress_bar.value = float(correct % 10)
		_progress_text.text = I18n.t("hud_segs", [correct])

	_combo_panel.visible = combo >= 2
	_combo_label.text = I18n.t("hud_combo", [combo])

	if hunger_ratio >= 0.0:
		_hunger_panel.visible = true
		_hunger_bar.value = clampf(hunger_ratio * 100.0, 0.0, 100.0)
		_hunger_panel.modulate = Color("#fca5a5") if hunger_ratio < 0.34 else Color.WHITE
	else:
		_hunger_panel.visible = false

	# 无尽模式 10 分钟护眼倒计时
	if endless_remain_sec >= 0.0:
		_timer_panel.visible = true
		var secs: int = maxi(0, int(ceilf(endless_remain_sec)))
		var mm: int = secs / 60
		var ss: int = secs % 60
		_timer_label.text = I18n.t("hud_timer", [mm, ss])
		_timer_panel.modulate = Color("#fca5a5") if secs <= 60 else Color.WHITE
	else:
		_timer_panel.visible = false

	# 顶部居中醒目目标牌
	_center_target_panel.visible = show_center_target
	if show_center_target:
		_center_target_label.text = I18n.t("hud_target_big", [target_sum])
		if _last_center_target != target_sum:
			_last_center_target = target_sum
			_center_target_panel.pivot_offset = _center_target_panel.size * 0.5
			var tw: Tween = create_tween()
			tw.tween_property(_center_target_panel, "scale", Vector2(1.18, 1.18), 0.14)
			tw.tween_property(_center_target_panel, "scale", Vector2.ONE, 0.18)
	else:
		_last_center_target = -1

	_tf_head_num = clampi(head_num, 0, 10)
	_tf_visible = hint_visible and not show_center_target
	_ten_frame_panel.visible = _tf_visible
	_refresh_ten_frame_colors()


func _refresh_ten_frame_colors() -> void:
	for i: int in range(10):
		if i < _tf_head_num:
			_tf_cells[i].color = Color("#38bdf8")
		else:
			_tf_cells[i].color = Color("#fef08a")


## 吃大了：多出的糖豆从果篮满溢蹦出来
func trigger_bean_overflow(extra_count: int) -> void:
	if not _tf_visible:
		return
	var origin: Vector2 = _ten_frame_panel.global_position + _ten_frame_panel.size * 0.5
	for i: int in range(clampi(extra_count, 1, 9)):
		var ang: float = randf_range(-PI * 0.85, -PI * 0.15)
		var spd: float = randf_range(240.0, 420.0)
		_overflow_beans.append({
			"pos": origin + Vector2(randf_range(-40.0, 40.0), 0.0),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": 1.0,
		})


## 吃小了：果篮剩余空格晃动闪烁
func trigger_empty_shake() -> void:
	if not _tf_visible:
		return
	_shake_timer = 0.55


func show_toast(text: String) -> void:
	var panel: PanelContainer = _make_pill_panel(Color("#fef08a"), Color("#f59e0b"))
	var lbl: Label = _make_label(text, 24, Color("#78350f"))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(lbl)
	_toast_box.add_child(panel)
	var tw: Tween = create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.45)
	tw.tween_callback(panel.queue_free)


func _process(delta: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var pulse: float = 0.5 + 0.5 * sin(_shake_timer * 28.0)
		for i: int in range(_tf_head_num, 10):
			_tf_cells[i].color = Color("#fef08a").lerp(Color("#fb923c"), pulse)
		if _shake_timer <= 0.0:
			_refresh_ten_frame_colors()

	if not _overflow_beans.is_empty():
		for i: int in range(_overflow_beans.size() - 1, -1, -1):
			var b: Dictionary = _overflow_beans[i]
			var vel: Vector2 = b["vel"]
			vel.y += 900.0 * delta
			b["vel"] = vel
			b["pos"] = Vector2(b["pos"]) + vel * delta
			b["life"] = float(b["life"]) - delta * 1.1
			if float(b["life"]) <= 0.0:
				_overflow_beans.remove_at(i)
		queue_redraw()


func _draw() -> void:
	for b: Dictionary in _overflow_beans:
		var a: float = clampf(float(b["life"]), 0.0, 1.0)
		var p: Vector2 = b["pos"]
		draw_circle(p, 14.0, Color(0.98, 0.45, 0.52, a))
		draw_circle(p + Vector2(-4.0, -4.0), 4.0, Color(1.0, 1.0, 1.0, 0.65 * a))


func _on_toggle_sound() -> void:
	var cur: bool = bool(SaveManager.get_setting("sfx_enabled", true))
	SaveManager.set_setting("sfx_enabled", not cur)
	AudioManager.apply_volume_settings()
	_sync_audio_icons()


func _on_toggle_music() -> void:
	var cur: bool = bool(SaveManager.get_setting("bgm_enabled", true))
	SaveManager.set_setting("bgm_enabled", not cur)
	AudioManager.apply_volume_settings()
	_sync_audio_icons()


func _sync_fs_icon(is_fs: bool) -> void:
	if _fs_btn != null:
		_fs_btn.text = I18n.t("hud_fs_off") if is_fs else I18n.t("hud_fs_on")


func _sync_audio_icons() -> void:
	var sfx_on: bool = bool(SaveManager.get_setting("sfx_enabled", true))
	var bgm_on: bool = bool(SaveManager.get_setting("bgm_enabled", true))
	_music_btn.text = I18n.t("hud_music_icon")
	_sound_btn.text = I18n.t("hud_sound_on") if sfx_on else I18n.t("hud_sound_off")
	_sound_btn.modulate.a = 1.0 if sfx_on else 0.45
	_music_btn.modulate.a = 1.0 if bgm_on else 0.45
	_sync_fs_icon(GameManager.is_fullscreen())


func _make_pill_panel(bg: Color, border: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_label(txt: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_icon_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(76.0, 76.0)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 32)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#ffffff")
	sb.border_color = Color("#cbd5e1")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(38)
	b.add_theme_stylebox_override("normal", sb)
	return b

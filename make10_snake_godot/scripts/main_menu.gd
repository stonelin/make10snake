class_name MainMenuUI
extends Control

## 主界面与全部弹窗面板（中英双语实时切换 + 隐藏0颗星 + 12套皮肤 + 4套清爽背景 + PC全屏）

var _bg_rect: TextureRect
var _bg_fallback: ColorRect
var _modal_overlay: ColorRect
var _modal_scroll: ScrollContainer
var _modal_content: VBoxContainer
var _modal_title: Label
var _stats_label: Label
var _tip_label: Label
var _fs_btn: Button
var _lang_btn: Button

var _btn_stage: Button
var _btn_endless: Button
var _btn_adv: Button
var _btn_book: Button
var _btn_skin: Button
var _btn_rank: Button
var _btn_weak: Button
var _btn_set: Button

var _joy_buttons: Dictionary[String, Button] = {}
var _rest_overlay: RestGuardOverlay
var _pending_endless_mode: GameManager.RunMode = GameManager.RunMode.ENDLESS

var _scroll_dragging: bool = false
var _scroll_last_y: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_menu()
	I18n.language_changed.connect(func(_l: String) -> void: _sync_menu_texts())
	_sync_menu_texts()


func _build_menu() -> void:
	_bg_fallback = ColorRect.new()
	_bg_fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_fallback.color = Color("#e0f2fe")
	add_child(_bg_fallback)

	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_bg_rect)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card: PanelContainer = _make_card(Color(1.0, 1.0, 1.0, 0.92), Color("#7dd3fc"), Vector2(1080.0, 730.0))
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	var logo_tex: Texture2D = GameData.load_texture_or_null("res://assets/ui/logo_make10_snake.png")
	if logo_tex != null:
		var logo_rect: TextureRect = TextureRect.new()
		logo_rect.texture = logo_tex
		logo_rect.custom_minimum_size = Vector2(560.0, 220.0)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(logo_rect)
	else:
		var title: Label = _make_label(I18n.t("app_title"), 72, Color("#16a34a"))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(title)

	_stats_label = _make_label("", 30, Color("#334155"))
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_stats_label)

	var play_row: HBoxContainer = HBoxContainer.new()
	play_row.alignment = BoxContainer.ALIGNMENT_CENTER
	play_row.add_theme_constant_override("separation", 28)
	vbox.add_child(play_row)

	_btn_stage = _make_btn("", Color("#22c55e"), Vector2(296.0, 110.0), 34)
	_btn_stage.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_stage_select()
	)
	play_row.add_child(_btn_stage)

	_btn_endless = _make_btn("", Color("#0ea5e9"), Vector2(296.0, 110.0), 34)
	_btn_endless.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_on_endless_clicked(GameManager.RunMode.ENDLESS)
	)
	play_row.add_child(_btn_endless)

	_btn_adv = _make_btn("", Color("#ec4899"), Vector2(296.0, 110.0), 34)
	_btn_adv.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_advanced_modes()
	)
	play_row.add_child(_btn_adv)

	var sub_row: HBoxContainer = HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 16)
	vbox.add_child(sub_row)

	_btn_book = _make_btn("", Color("#f43f5e"), Vector2(186.0, 88.0), 25)
	_btn_book.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_fruit_book()
	)
	sub_row.add_child(_btn_book)

	_btn_skin = _make_btn("", Color("#a855f7"), Vector2(186.0, 88.0), 25)
	_btn_skin.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_wardrobe("skins")
	)
	sub_row.add_child(_btn_skin)

	_btn_rank = _make_btn("", Color("#0284c7"), Vector2(186.0, 88.0), 25)
	_btn_rank.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_leaderboard("endless_classic")
	)
	sub_row.add_child(_btn_rank)

	_btn_weak = _make_btn("", Color("#f59e0b"), Vector2(186.0, 88.0), 25)
	_btn_weak.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_weakness_board()
	)
	sub_row.add_child(_btn_weak)

	_btn_set = _make_btn("", Color("#64748b"), Vector2(186.0, 88.0), 25)
	_btn_set.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_open_settings()
	)
	sub_row.add_child(_btn_set)

	_tip_label = _make_label("", 22, Color("#475569"))
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_tip_label)

	# 右上角：语言一键切换 + PC 全屏按钮
	var top_right: HBoxContainer = HBoxContainer.new()
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -360.0
	top_right.offset_right = -24.0
	top_right.offset_top = 24.0
	top_right.offset_bottom = 82.0
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 12)
	add_child(top_right)

	_lang_btn = _make_btn("EN", Color("#8b5cf6"), Vector2(108.0, 56.0), 22)
	_lang_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		I18n.toggle_language()
	)
	top_right.add_child(_lang_btn)

	if not GameManager.is_mobile_device():
		_fs_btn = _make_btn("", Color("#0284c7"), Vector2(186.0, 56.0), 21)
		_fs_btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			GameManager.toggle_fullscreen()
		)
		GameManager.fullscreen_changed.connect(_sync_fs_button)
		top_right.add_child(_fs_btn)

	_modal_overlay = ColorRect.new()
	_modal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_overlay.color = Color(0.06, 0.12, 0.22, 0.55)
	_modal_overlay.visible = false
	add_child(_modal_overlay)

	var m_center: CenterContainer = CenterContainer.new()
	m_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_overlay.add_child(m_center)

	var m_card: PanelContainer = _make_card(Color("#ffffff"), Color("#bae6fd"), Vector2(1140.0, 800.0))
	m_center.add_child(m_card)

	var m_outer: VBoxContainer = VBoxContainer.new()
	m_outer.add_theme_constant_override("separation", 16)
	m_card.add_child(m_outer)

	var m_head: HBoxContainer = HBoxContainer.new()
	m_outer.add_child(m_head)
	_modal_title = _make_label("", 36, Color("#0f172a"))
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_head.add_child(_modal_title)

	var btn_close: Button = _make_btn("×", Color("#ef4444"), Vector2(62.0, 62.0), 32)
	btn_close.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_modal_overlay.visible = false
		refresh_summary()
	)
	m_head.add_child(btn_close)

	_modal_scroll = ScrollContainer.new()
	_modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	m_outer.add_child(_modal_scroll)

	_modal_content = VBoxContainer.new()
	_modal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_content.add_theme_constant_override("separation", 16)
	_modal_scroll.add_child(_modal_content)

	_rest_overlay = RestGuardOverlay.new()
	_rest_overlay.unlocked.connect(func() -> void:
		_on_endless_clicked(_pending_endless_mode)
	)
	_rest_overlay.go_home_requested.connect(func() -> void:
		_rest_overlay.visible = false
	)
	add_child(_rest_overlay)


func _sync_menu_texts() -> void:
	_btn_stage.text = I18n.t("btn_stage")
	_btn_endless.text = I18n.t("btn_endless")
	_btn_adv.text = I18n.t("btn_advanced")
	_btn_book.text = I18n.t("btn_book")
	_btn_skin.text = I18n.t("btn_wardrobe")
	_btn_rank.text = I18n.t("btn_rank")
	_btn_weak.text = I18n.t("btn_weakness")
	_btn_set.text = I18n.t("btn_settings")
	_lang_btn.text = I18n.t("btn_lang_switch")
	_tip_label.text = I18n.t("tip_mobile") if GameManager.is_mobile_device() else I18n.t("tip_pc")
	_sync_fs_button(GameManager.is_fullscreen())
	refresh_summary()


func _sync_fs_button(is_fs: bool) -> void:
	if _fs_btn != null:
		_fs_btn.text = I18n.t("btn_exit_fullscreen") if is_fs else I18n.t("btn_fullscreen")


func _input(event: InputEvent) -> void:
	if not visible or not _modal_overlay.visible or _rest_overlay.visible:
		_scroll_dragging = false
		return
	var rect: Rect2 = _modal_scroll.get_global_rect()
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and rect.has_point(mb.position):
				_scroll_dragging = true
				_scroll_last_y = mb.position.y
			elif not mb.pressed:
				_scroll_dragging = false
	elif event is InputEventMouseMotion and _scroll_dragging:
		var mm: InputEventMouseMotion = event
		var dy: float = mm.position.y - _scroll_last_y
		_scroll_last_y = mm.position.y
		_modal_scroll.scroll_vertical = maxi(0, _modal_scroll.scroll_vertical - int(dy))
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed and rect.has_point(st.position):
			_scroll_dragging = true
			_scroll_last_y = st.position.y
		elif not st.pressed:
			_scroll_dragging = false
	elif event is InputEventScreenDrag and _scroll_dragging:
		var sd: InputEventScreenDrag = event
		var dy2: float = sd.position.y - _scroll_last_y
		_scroll_last_y = sd.position.y
		_modal_scroll.scroll_vertical = maxi(0, _modal_scroll.scroll_vertical - int(dy2))


func refresh_summary() -> void:
	var skin: SkinData = GameData.get_skin(String(SaveManager.data["equipped_skin"]))
	var bg_info: Dictionary = GameData.get_background(SaveManager.get_equipped_background())
	var stars: int = SaveManager.get_total_stars()
	var books: int = SaveManager.get_unlocked_fruit_book_count()

	var parts: Array[String] = []
	if stars > 0:
		parts.append(I18n.t("stats_stars", [stars]))
	parts.append(I18n.t("stats_book", [books]))
	parts.append(I18n.t("skin_" + skin.id))
	parts.append(I18n.t("bg_" + String(bg_info["id"])))
	_stats_label.text = "   |   ".join(parts)

	var bg_id: String = String(bg_info["id"])
	var tex: Texture2D = null
	if bg_id == "orchard":
		tex = GameData.load_texture_or_null("res://assets/bg/bg_menu_hero.png")
	if tex == null:
		tex = GameData.load_texture_or_null(String(bg_info["texture_path"]))
	_bg_rect.texture = tex
	_bg_rect.visible = tex != null
	_bg_fallback.color = Color(bg_info["fallback_color"])


func _clear_modal(title: String) -> void:
	_modal_title.text = title
	_joy_buttons.clear()
	_modal_scroll.scroll_vertical = 0
	for ch: Node in _modal_content.get_children():
		ch.queue_free()
	_modal_overlay.visible = true


func _on_endless_clicked(mode: GameManager.RunMode) -> void:
	_pending_endless_mode = mode
	if SaveManager.is_endless_rest_locked():
		_modal_overlay.visible = false
		_rest_overlay.open_rest_guard(I18n.t("btn_got_it"))
		return

	var mode_key: String = GameManager.get_mode_key(mode)
	var mode_name: String = GameManager.get_mode_display_name(mode_key)
	if not SaveManager.has_endless_snapshot(mode_key):
		_modal_overlay.visible = false
		GameManager.start_endless(false, mode)
		return

	var snap: Dictionary = SaveManager.get_endless_snapshot(mode_key)
	var segs: int = int(snap.get("segments_count", 0))
	_clear_modal(I18n.t("resume_title", [mode_name]))
	var info: Label = _make_label(I18n.t("resume_info", [segs]), 28, Color("#0f172a"))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_content.add_child(info)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_modal_content.add_child(row)

	var b_cont: Button = _make_btn(I18n.t("btn_resume_run", [segs]), Color("#22c55e"), Vector2(360.0, 92.0), 28)
	b_cont.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_modal_overlay.visible = false
		GameManager.start_endless(true, mode)
	)
	row.add_child(b_cont)

	var b_new: Button = _make_btn(I18n.t("btn_restart"), Color("#0ea5e9"), Vector2(260.0, 92.0), 28)
	b_new.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_modal_overlay.visible = false
		GameManager.start_endless(false, mode)
	)
	row.add_child(b_new)


func _open_advanced_modes() -> void:
	_clear_modal(I18n.t("adv_title"))

	var modes: Array[Dictionary] = [
		{
			"title": I18n.t("adv_target20_title"),
			"desc": I18n.t("adv_target20_desc"),
			"stage_mode": GameManager.RunMode.ADVANCED_TARGET20,
			"endless_mode": GameManager.RunMode.ADVANCED_TARGET20_ENDLESS,
			"bg": Color("#f5f3ff"),
			"border": Color("#8b5cf6"),
			"btn_stage_col": Color("#8b5cf6"),
			"btn_end_col": Color("#7c3aed"),
		},
		{
			"title": I18n.t("adv_subtract_title"),
			"desc": I18n.t("adv_subtract_desc"),
			"stage_mode": GameManager.RunMode.ADVANCED_SUBTRACT,
			"endless_mode": GameManager.RunMode.ADVANCED_SUBTRACT_ENDLESS,
			"bg": Color("#f0f9ff"),
			"border": Color("#0ea5e9"),
			"btn_stage_col": Color("#0ea5e9"),
			"btn_end_col": Color("#0284c7"),
		},
	]

	for m: Dictionary in modes:
		var mcard: PanelContainer = _make_card(m["bg"], m["border"], Vector2(1020.0, 224.0))
		var mv: VBoxContainer = VBoxContainer.new()
		mv.add_theme_constant_override("separation", 16)
		mcard.add_child(mv)

		var t_lbl: Label = _make_label(String(m["title"]), 34, Color("#0f172a"))
		mv.add_child(t_lbl)

		var d_lbl: Label = _make_label(String(m["desc"]), 25, Color("#334155"))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mv.add_child(d_lbl)

		var btn_row: HBoxContainer = HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 24)
		mv.add_child(btn_row)

		var st_mode: GameManager.RunMode = m["stage_mode"]
		var en_mode: GameManager.RunMode = m["endless_mode"]

		var b_stage: Button = _make_btn(I18n.t("btn_adv_stage"), m["btn_stage_col"], Vector2(340.0, 78.0), 28)
		b_stage.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_modal_overlay.visible = false
			GameManager.start_advanced(st_mode)
		)
		btn_row.add_child(b_stage)

		var b_endless: Button = _make_btn(I18n.t("btn_adv_endless"), m["btn_end_col"], Vector2(340.0, 78.0), 28)
		b_endless.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_on_endless_clicked(en_mode)
		)
		btn_row.add_child(b_endless)

		_modal_content.add_child(mcard)


func _open_leaderboard(selected_key: String) -> void:
	_clear_modal(I18n.t("lb_title"))

	var tab_grid: GridContainer = GridContainer.new()
	tab_grid.columns = 4
	tab_grid.add_theme_constant_override("h_separation", 12)
	tab_grid.add_theme_constant_override("v_separation", 12)
	_modal_content.add_child(tab_grid)

	for item: Array in GameManager.LEADERBOARD_MODES:
		var mkey: String = String(item[0])
		var mname: String = GameManager.get_mode_display_name(mkey)
		var active: bool = (mkey == selected_key)
		var tb: Button = _make_btn(mname, Color("#0284c7") if active else Color("#94a3b8"), Vector2(242.0, 58.0), 20)
		tb.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_open_leaderboard(mkey)
		)
		tab_grid.add_child(tb)

	var entries: Array = SaveManager.get_leaderboard(selected_key)
	var sub_lbl: Label = _make_label("%s · Top 10" % GameManager.get_mode_display_name(selected_key), 26, Color("#0369a1"))
	_modal_content.add_child(sub_lbl)

	if entries.is_empty():
		var empty_card: PanelContainer = _make_card(Color("#f8fafc"), Color("#cbd5e1"), Vector2(1020.0, 140.0))
		var e_lbl: Label = _make_label(I18n.t("lb_empty"), 26, Color("#64748b"))
		e_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_card.add_child(e_lbl)
		_modal_content.add_child(empty_card)
		return

	for i: int in range(entries.size()):
		var row_d: Dictionary = entries[i]
		var rank: int = i + 1
		var bg: Color = Color("#fef9c3") if rank == 1 else (Color("#f1f5f9") if rank == 2 else (Color("#ffedd5") if rank == 3 else Color("#ffffff")))
		var bd: Color = Color("#eab308") if rank == 1 else (Color("#94a3b8") if rank == 2 else (Color("#fb923c") if rank == 3 else Color("#e2e8f0")))
		var rcard: PanelContainer = _make_card(bg, bd, Vector2(1020.0, 74.0))
		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 18)
		rcard.add_child(rh)

		var r_lbl: Label = _make_label(I18n.t("lb_rank", [rank]), 26, Color("#b45309") if rank == 1 else Color("#0f172a"))
		r_lbl.custom_minimum_size = Vector2(110.0, 0.0)
		rh.add_child(r_lbl)

		var s_lbl: Label = _make_label(I18n.t("lb_score", [int(row_d.get("score", 0))]), 28, Color("#dc2626") if rank == 1 else Color("#0284c7"))
		s_lbl.custom_minimum_size = Vector2(150.0, 0.0)
		rh.add_child(s_lbl)

		var detail_txt: String = I18n.t("lb_detail", [
			int(row_d.get("correct", 0)),
			int(row_d.get("best_combo", 0)),
			int(row_d.get("wrong", 0)),
		])
		var d_lbl: Label = _make_label(detail_txt, 22, Color("#334155"))
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(d_lbl)

		var dt_lbl: Label = _make_label(String(row_d.get("date", "")), 20, Color("#64748b"))
		rh.add_child(dt_lbl)

		_modal_content.add_child(rcard)


func _open_stage_select() -> void:
	_clear_modal(I18n.t("stage_select_title"))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	_modal_content.add_child(grid)

	var max_unlocked: int = int(SaveManager.data["max_unlocked_stage"])
	for st: StageData in GameData.stages:
		var unlocked: bool = st.id <= max_unlocked
		var stars: int = SaveManager.get_stage_stars(st.id)
		var star_str: String = "★".repeat(stars) + "☆".repeat(3 - stars)
		var txt: String = "%s\n%s" % [I18n.stage_name(st.id), star_str] if unlocked else I18n.t("stage_locked", [st.id])
		var col: Color = Color("#22c55e") if unlocked else Color("#94a3b8")
		var btn: Button = _make_btn(txt, col, Vector2(246.0, 120.0), 20)
		btn.disabled = not unlocked
		var target_id: int = st.id
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_modal_overlay.visible = false
			GameManager.start_stage(target_id)
		)
		grid.add_child(btn)


func _open_fruit_book() -> void:
	_clear_modal(I18n.t("book_title"))
	var feedback_lbl: Label = _make_label(I18n.t("book_prompt"), 24, Color("#0284c7"))
	feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_content.add_child(feedback_lbl)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	_modal_content.add_child(grid)

	for fd: FruitData in GameData.fruits:
		var tier: int = SaveManager.get_fruit_tier(fd.id)
		var count: int = SaveManager.get_fruit_count(fd.id)
		var partner_id: int = GameData.TARGET_SUM - fd.id
		var fname: String = I18n.t("fruit_%d" % fd.id)
		var pname: String = I18n.t("fruit_%d" % partner_id)

		var badge: String = I18n.t("book_locked", [count])
		var col: Color = Color("#94a3b8")
		if tier == 1:
			badge = I18n.t("book_unlocked", [count])
			col = fd.color
		elif tier == 2:
			badge = I18n.t("book_gold", [count])
			col = Color("#eab308")

		var btn: Button = _make_btn(I18n.t("book_card_title", [fd.id, fname, badge]), col, Vector2(330.0, 136.0), 20)
		var f_tex: Texture2D = GameData.load_texture_or_null(fd.card_path if tier >= 1 else fd.texture_path)
		if f_tex != null:
			btn.icon = f_tex
			btn.expand_icon = true
		var cur_id: int = fd.id
		var cur_tier: int = tier
		btn.pressed.connect(func() -> void:
			AudioManager.play_correct(cur_id)
			if cur_tier >= 1:
				feedback_lbl.text = I18n.t("book_partner_msg", [cur_id, fname, partner_id, pname])
			else:
				feedback_lbl.text = I18n.t("book_locked_msg", [fname, cur_id])
		)
		grid.add_child(btn)


func _open_wardrobe(tab: String) -> void:
	_clear_modal(I18n.t("wardrobe_title"))

	var tabs_row: HBoxContainer = HBoxContainer.new()
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_row.add_theme_constant_override("separation", 16)
	_modal_content.add_child(tabs_row)

	for t_opt: Array in [
		["skins", I18n.t("tab_skins", [GameData.skins.size()])],
		["bgs", I18n.t("tab_bgs", [GameData.backgrounds.size()])],
		["achs", I18n.t("tab_achs")],
	]:
		var t_key: String = String(t_opt[0])
		var active: bool = (t_key == tab)
		var tb: Button = _make_btn(String(t_opt[1]), Color("#a855f7") if active else Color("#94a3b8"), Vector2(280.0, 62.0), 24)
		tb.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_open_wardrobe(t_key)
		)
		tabs_row.add_child(tb)

	if tab == "skins":
		_build_skins_tab()
	elif tab == "bgs":
		_build_backgrounds_tab()
	else:
		_build_achievements_tab()


func _build_skins_tab() -> void:
	var equipped: String = String(SaveManager.data["equipped_skin"])
	var skin_grid: GridContainer = GridContainer.new()
	skin_grid.columns = 3
	skin_grid.add_theme_constant_override("h_separation", 16)
	skin_grid.add_theme_constant_override("v_separation", 16)
	_modal_content.add_child(skin_grid)

	for s: SkinData in GameData.skins:
		var unlocked: bool = SaveManager.is_skin_unlocked(s.id)
		var is_eq: bool = s.id == equipped
		var sname: String = I18n.t("skin_" + s.id)
		var udesc: String = I18n.t("unlock_" + s.id)
		var state_str: String = I18n.t("state_equipped") if is_eq else (I18n.t("state_tap_equip") if unlocked else udesc)
		var col: Color = Color("#fef9c3") if is_eq else (s.head_color if unlocked else Color("#cbd5e1"))
		var btn: Button = _make_btn("%s\n%s" % [sname, state_str], col, Vector2(330.0, 146.0), 20)
		var s_tex: Texture2D = GameData.get_skin_texture(s.id, "skin_card_preview.png")
		if s_tex != null:
			btn.icon = s_tex
			btn.expand_icon = true
		if is_eq:
			_apply_equipped_highlight(btn)
		elif not unlocked:
			btn.disabled = true
			var lk_sb: StyleBoxFlat = StyleBoxFlat.new()
			lk_sb.bg_color = Color("#e2e8f0")
			lk_sb.border_color = Color("#94a3b8")
			lk_sb.set_border_width_all(2)
			lk_sb.set_corner_radius_all(20)
			btn.add_theme_stylebox_override("disabled", lk_sb)
			btn.add_theme_color_override("font_disabled_color", Color("#475569"))
		var target_sid: String = s.id
		btn.pressed.connect(func() -> void:
			if not is_eq and unlocked:
				SaveManager.equip_skin(target_sid)
				AudioManager.play_correct(4)
				refresh_summary()
				_open_wardrobe("skins")
			elif is_eq:
				AudioManager.play_ui_click()
		)
		skin_grid.add_child(btn)


func _build_backgrounds_tab() -> void:
	var eq_bg: String = SaveManager.get_equipped_background()
	var bg_grid: GridContainer = GridContainer.new()
	bg_grid.columns = 2
	bg_grid.add_theme_constant_override("h_separation", 20)
	bg_grid.add_theme_constant_override("v_separation", 20)
	_modal_content.add_child(bg_grid)

	for b: Dictionary in GameData.backgrounds:
		var bid: String = String(b["id"])
		var bname: String = I18n.t("bg_" + bid)
		var is_eq: bool = (bid == eq_bg)
		var state_str: String = I18n.t("state_equipped") if is_eq else I18n.t("state_tap_bg")
		var btn: Button = _make_btn("%s\n%s" % [bname, state_str], Color(b["card_color"]), Vector2(490.0, 176.0), 24)
		var b_tex: Texture2D = GameData.load_texture_or_null(String(b["texture_path"]))
		if b_tex != null:
			btn.icon = b_tex
			btn.expand_icon = true
		if is_eq:
			_apply_equipped_highlight(btn)
		else:
			btn.add_theme_color_override("font_color", Color("#0f172a"))
			btn.add_theme_color_override("font_hover_color", Color("#0f172a"))
		btn.pressed.connect(func() -> void:
			if not is_eq:
				SaveManager.equip_background(bid)
				AudioManager.play_correct(5)
				refresh_summary()
				_open_wardrobe("bgs")
			else:
				AudioManager.play_ui_click()
		)
		bg_grid.add_child(btn)


func _build_achievements_tab() -> void:
	var ach_head: Label = _make_label(I18n.t("ach_header", [SaveManager.data["unlocked_achievements"].size(), GameData.achievements.size()]), 26, Color("#b45309"))
	_modal_content.add_child(ach_head)

	var ach_grid: GridContainer = GridContainer.new()
	ach_grid.columns = 2
	ach_grid.add_theme_constant_override("h_separation", 14)
	ach_grid.add_theme_constant_override("v_separation", 12)
	_modal_content.add_child(ach_grid)

	var unlocked_achs: Array = SaveManager.data["unlocked_achievements"]
	for a: AchievementData in GameData.achievements:
		var done: bool = unlocked_achs.has(a.id)
		var p: PanelContainer = _make_card(Color("#fef9c3") if done else Color("#f1f5f9"), Color("#f59e0b") if done else Color("#cbd5e1"), Vector2(500.0, 74.0))
		var lbl: Label = _make_label("%s %s — %s" % [I18n.t("ach_done") if done else I18n.t("ach_todo"), I18n.t("ach_" + a.id + "_t"), I18n.t("ach_" + a.id + "_d")], 20, Color("#1e293b"))
		p.add_child(lbl)
		ach_grid.add_child(p)


func _apply_equipped_highlight(btn: Button) -> void:
	var hl_sb: StyleBoxFlat = StyleBoxFlat.new()
	hl_sb.bg_color = Color("#fef9c3")
	hl_sb.border_color = Color("#f59e0b")
	hl_sb.set_border_width_all(6)
	hl_sb.set_corner_radius_all(22)
	hl_sb.shadow_color = Color(0.96, 0.62, 0.04, 0.45)
	hl_sb.shadow_size = 10
	btn.add_theme_stylebox_override("normal", hl_sb)
	btn.add_theme_stylebox_override("hover", hl_sb)
	btn.add_theme_stylebox_override("pressed", hl_sb)
	btn.add_theme_color_override("font_color", Color("#b45309"))
	btn.add_theme_color_override("font_hover_color", Color("#b45309"))


func _open_weakness_board() -> void:
	_clear_modal(I18n.t("weak_title", [int(SaveManager.data["weakness_medals"])]))

	var top_weak: Array[int] = WeaknessTracker.get_top_weak_numbers()
	var focus_str: String = ""
	for n: int in top_weak:
		focus_str += "[%d+%d] " % [n, 10 - n]

	var top_act: HBoxContainer = HBoxContainer.new()
	top_act.add_theme_constant_override("separation", 16)
	_modal_content.add_child(top_act)

	var btn_train: Button = _make_btn(I18n.t("weak_start_btn", [focus_str]), Color("#f59e0b"), Vector2(720.0, 76.0), 24)
	btn_train.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_modal_overlay.visible = false
		GameManager.start_weakness_training()
	)
	top_act.add_child(btn_train)

	var reset_armed: Array[bool] = [false]
	var btn_reset_w: Button = _make_btn(I18n.t("weak_reset"), Color("#64748b"), Vector2(260.0, 76.0), 24)
	btn_reset_w.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		if not reset_armed[0]:
			reset_armed[0] = true
			btn_reset_w.text = I18n.t("weak_reset_confirm")
			var sb: StyleBoxFlat = btn_reset_w.get_theme_stylebox("normal").duplicate()
			sb.bg_color = Color("#ef4444")
			btn_reset_w.add_theme_stylebox_override("normal", sb)
		else:
			SaveManager.reset_weakness_only()
			_open_weakness_board()
	)
	top_act.add_child(btn_reset_w)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_modal_content.add_child(grid)

	for i: int in range(1, 10):
		var status: String = WeaknessTracker.get_mastery_status(i)
		var slot: Dictionary = WeaknessTracker.get_slot(i)
		var icon: String = I18n.t("weak_bud")
		var bg: Color = Color("#f1f5f9")
		if status == "green":
			icon = I18n.t("weak_green")
			bg = Color("#dcfce7")
		elif status == "yellow":
			icon = I18n.t("weak_yellow")
			bg = Color("#fef9c3")
		elif status == "red":
			icon = I18n.t("weak_red")
			bg = Color("#fee2e2")
		var card: PanelContainer = _make_card(bg, Color("#cbd5e1"), Vector2(330.0, 105.0))
		var lbl: Label = _make_label(I18n.t("weak_card", [i, 10 - i, icon, int(slot["attempts"]), int(slot["wrong_count"])]), 21, Color("#0f172a"))
		card.add_child(lbl)
		grid.add_child(card)


func _open_settings() -> void:
	_clear_modal(I18n.t("settings_title"))

	# 语言切换行
	var lang_card: PanelContainer = _make_card(Color("#f8fafc"), Color("#cbd5e1"), Vector2(1020.0, 88.0))
	var lang_row: HBoxContainer = HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 14)
	lang_card.add_child(lang_row)
	var lang_lbl: Label = _make_label(I18n.t("set_lang"), 28, Color("#0f172a"))
	lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lang_row.add_child(lang_lbl)
	for lopt: Array in [["zh", "简体中文"], ["en", "English"]]:
		var lcode: String = String(lopt[0])
		var lb: Button = _make_btn(String(lopt[1]), Color("#8b5cf6") if I18n.lang == lcode else Color("#64748b"), Vector2(168.0, 62.0), 24)
		lb.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			I18n.set_language(lcode)
			_open_settings()
		)
		lang_row.add_child(lb)
	_modal_content.add_child(lang_card)

	_add_toggle_row(I18n.t("set_wall"), "wall_deadly")
	_add_toggle_row(I18n.t("set_self"), "self_deadly")
	_add_toggle_row(I18n.t("set_zero"), "zero_seg_fail")
	_add_toggle_row(I18n.t("set_hunger"), "endless_hunger_enabled")
	_add_toggle_row(I18n.t("set_weak_boost"), "weakness_boost")
	_add_toggle_row(I18n.t("set_bgm"), "bgm_enabled")
	_add_toggle_row(I18n.t("set_sfx"), "sfx_enabled")

	var joy_card: PanelContainer = _make_card(Color("#f8fafc"), Color("#cbd5e1"), Vector2(1020.0, 92.0))
	var joy_row: HBoxContainer = HBoxContainer.new()
	joy_row.add_theme_constant_override("separation", 14)
	joy_card.add_child(joy_row)

	var joy_lbl: Label = _make_label(I18n.t("set_joystick"), 28, Color("#0f172a"))
	joy_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	joy_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	joy_row.add_child(joy_lbl)

	for opt: Array in [["floating", I18n.t("joy_floating")], ["fixed_left", I18n.t("joy_left")], ["fixed_right", I18n.t("joy_right")]]:
		var mode_key: String = String(opt[0])
		var b: Button = _make_btn(String(opt[1]), Color("#64748b"), Vector2(168.0, 62.0), 23)
		_joy_buttons[mode_key] = b
		b.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			SaveManager.set_setting("joystick_mode", mode_key)
			_refresh_joystick_mode_buttons()
		)
		joy_row.add_child(b)
	_modal_content.add_child(joy_card)
	_refresh_joystick_mode_buttons()

	var reset_btn: Button = _make_btn(I18n.t("btn_reset_all"), Color("#dc2626"), Vector2(300.0, 66.0), 26)
	reset_btn.pressed.connect(func() -> void:
		SaveManager.reset_save()
		AudioManager.apply_volume_settings()
		refresh_summary()
		_open_settings()
	)
	_modal_content.add_child(reset_btn)


func _refresh_joystick_mode_buttons() -> void:
	var cur_j: String = String(SaveManager.get_setting("joystick_mode", "floating"))
	for k: String in _joy_buttons.keys():
		var btn: Button = _joy_buttons[k]
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color("#0284c7") if k == cur_j else Color("#64748b")
		sb.border_color = Color("#0369a1") if k == cur_j else Color("#475569")
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(18)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)


func _add_toggle_row(label_text: String, key: String) -> void:
	var row_card: PanelContainer = _make_card(Color("#f8fafc"), Color("#cbd5e1"), Vector2(1020.0, 88.0))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row_card.add_child(row)

	var lbl: Label = _make_label(label_text, 28, Color("#0f172a"))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)

	var sw: Button = Button.new()
	sw.custom_minimum_size = Vector2(164.0, 62.0)
	sw.add_theme_font_size_override("font_size", 26)
	sw.add_theme_color_override("font_color", Color.WHITE)
	sw.add_theme_color_override("font_hover_color", Color.WHITE)
	sw.add_theme_color_override("font_pressed_color", Color.WHITE)
	var cur_val: bool = bool(SaveManager.get_setting(key, false))
	_style_switch_button(sw, cur_val)
	sw.pressed.connect(func() -> void:
		var next_val: bool = not bool(SaveManager.get_setting(key, false))
		SaveManager.set_setting(key, next_val)
		_style_switch_button(sw, next_val)
		AudioManager.apply_volume_settings()
		AudioManager.play_ui_click()
	)
	row.add_child(sw)
	_modal_content.add_child(row_card)


func _style_switch_button(btn: Button, is_on: bool) -> void:
	btn.text = I18n.t("sw_on") if is_on else I18n.t("sw_off")
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#16a34a") if is_on else Color("#475569")
	sb.border_color = Color("#14532d") if is_on else Color("#1e293b")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(30)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)


func _make_card(bg: Color, border: Color, min_sz: Vector2) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = min_sz
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 24.0
	sb.content_margin_right = 24.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 16.0
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_btn(txt: String, bg: Color, min_sz: Vector2, font_size: int) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(20)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.16)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0.0, 4.0)
	b.add_theme_stylebox_override("normal", sb)
	return b


func _make_label(txt: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

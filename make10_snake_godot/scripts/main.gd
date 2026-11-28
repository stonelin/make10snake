extends Node

## 主场景根节点：管理 MainMenu、GameWorld、VirtualJoystick（HUD 下方）、GameHUD、暂停/结算与护眼休息弹窗

var _game_world: GameWorld
var _ui_layer: CanvasLayer
var _joystick: CandyJoystick
var _dash_btn: DashButton
var _hud: GameHUD
var _main_menu: MainMenuUI

var _pause_overlay: ColorRect
var _pause_title: Label
var _pause_resume_btn: Button
var _pause_settle_btn: Button
var _pause_restart_btn: Button
var _pause_home_btn: Button
var _result_overlay: ColorRect
var _res_title: Label
var _res_detail: Label
var _res_rank: Label
var _res_primary_btn: Button
var _res_retry_btn: Button
var _res_home_btn: Button
var _rest_overlay: RestGuardOverlay


func _ready() -> void:
	_game_world = GameWorld.new()
	_game_world.name = "GameWorld"
	_game_world.visible = false
	add_child(_game_world)

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UILayer"
	add_child(_ui_layer)

	# 严格遵循 GDD v1.3 防误触层级：VirtualJoystick 位于 HUD 下方
	_joystick = CandyJoystick.new()
	_joystick.name = "VirtualJoystick"
	_joystick.visible = false
	_ui_layer.add_child(_joystick)

	_dash_btn = DashButton.new()
	_dash_btn.name = "DashButton"
	_dash_btn.visible = false
	_ui_layer.add_child(_dash_btn)

	_hud = GameHUD.new()
	_hud.name = "GameHUD"
	_hud.visible = false
	_ui_layer.add_child(_hud)

	_game_world.setup_ui_refs(_joystick, _dash_btn, _hud)
	_game_world.game_finished.connect(_on_game_finished)
	_game_world.pause_pressed.connect(_open_pause)
	_game_world.rest_required.connect(_on_rest_required)

	_main_menu = MainMenuUI.new()
	_main_menu.name = "MainMenu"
	_ui_layer.add_child(_main_menu)

	_build_pause_overlay()
	_build_result_overlay()

	_rest_overlay = RestGuardOverlay.new()
	_rest_overlay.name = "RestGuardOverlay"
	_rest_overlay.unlocked.connect(func() -> void:
		if _game_world.is_running:
			_game_world.resume_after_rest()
	)
	_rest_overlay.go_home_requested.connect(func() -> void:
		GameManager.go_menu()
	)
	_ui_layer.add_child(_rest_overlay)

	GameManager.request_start_game.connect(_on_start_game)
	GameManager.request_show_menu.connect(_on_show_menu)

	AudioManager.play_bgm("bgm_menu.mp3")


func _unhandled_input(event: InputEvent) -> void:
	if _rest_overlay.visible:
		return
	if event.is_action_pressed("ui_cancel") and _game_world.is_running:
		if _game_world.is_paused:
			_close_pause()
		else:
			_open_pause()


func _on_start_game() -> void:
	_main_menu.visible = false
	_pause_overlay.visible = false
	_result_overlay.visible = false
	_rest_overlay.visible = false
	_game_world.visible = true
	_joystick.reset_state()
	_joystick.visible = true
	_dash_btn.reset_state()
	_dash_btn.visible = true
	_hud.visible = true
	_game_world.start_run()


func _restore_cursor() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_show_menu() -> void:
	_restore_cursor()
	_game_world.save_endless_progress()
	_game_world.is_running = false
	_game_world.intro_pause = false
	_hud.hide_target_intro()
	_game_world.visible = false
	_joystick.visible = false
	_dash_btn.visible = false
	_hud.visible = false
	_pause_overlay.visible = false
	_result_overlay.visible = false
	_rest_overlay.visible = false
	_main_menu.refresh_summary()
	_main_menu.visible = true
	AudioManager.play_bgm("bgm_menu.mp3")


func _on_rest_required() -> void:
	_restore_cursor()
	_pause_overlay.visible = false
	_rest_overlay.open_rest_guard(I18n.t("btn_home"))


func _open_pause() -> void:
	if not _game_world.is_running or _rest_overlay.visible:
		return
	_restore_cursor()
	_game_world.is_paused = true
	var is_endless: bool = GameManager.is_endless_mode()
	_pause_title.text = I18n.t("pause_title")
	_pause_resume_btn.text = I18n.t("btn_resume")
	_pause_settle_btn.text = I18n.t("btn_settle")
	_pause_restart_btn.text = I18n.t("btn_restart")
	_pause_settle_btn.visible = is_endless
	_pause_home_btn.text = I18n.t("btn_save_home") if is_endless else I18n.t("btn_home")
	_pause_overlay.visible = true


func _close_pause() -> void:
	_pause_overlay.visible = false
	_game_world.is_paused = false


func _on_game_finished(res: Dictionary) -> void:
	_restore_cursor()
	var won: bool = bool(res["won"])
	var stars: int = int(res["stars"])
	var endless_settle: bool = bool(res.get("endless_settle", false))
	if endless_settle:
		_res_title.text = I18n.t("res_endless_done")
	elif won:
		if GameManager.current_mode == GameManager.RunMode.WEAKNESS_TRAINING:
			_res_title.text = I18n.t("res_weak_done")
		else:
			_res_title.text = I18n.t("res_win", ["★".repeat(stars)])
	else:
		var reason: String = String(res.get("reason", ""))
		if reason == "wall":
			_res_title.text = I18n.t("res_fail_wall")
		elif reason == "self":
			_res_title.text = I18n.t("res_fail_self")
		elif reason == "hunger":
			_res_title.text = I18n.t("res_fail_hunger")
		else:
			_res_title.text = I18n.t("res_fail_zero")

	_res_detail.text = I18n.t("res_detail", [int(res["correct"]), int(res["wrong"]), int(res["best_combo"])])

	var lb_info: Dictionary = res.get("lb_info", {})
	var lb_score: int = int(lb_info.get("score", 0))
	var lb_rank: int = int(lb_info.get("rank", 0))
	if lb_score > 0:
		var mode_name: String = GameManager.get_mode_display_name(GameManager.get_mode_key())
		if bool(lb_info.get("is_new_best", false)):
			_res_rank.text = I18n.t("res_new_best", [mode_name, lb_score])
		elif lb_rank > 0:
			_res_rank.text = I18n.t("res_ranked", [mode_name, lb_score, lb_rank])
		else:
			_res_rank.text = I18n.t("res_unranked", [mode_name, lb_score])
		_res_rank.visible = true
	else:
		_res_rank.visible = false

	var has_next_stage: bool = won and GameManager.current_mode == GameManager.RunMode.STAGE and GameManager.current_stage_id < GameData.stages.size()
	_res_primary_btn.text = I18n.t("btn_next_stage") if has_next_stage else I18n.t("btn_play_again")
	_res_retry_btn.text = I18n.t("btn_retry_3star")
	_res_home_btn.text = I18n.t("btn_home")
	_result_overlay.visible = true


func _build_pause_overlay() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.color = Color(0.06, 0.12, 0.22, 0.55)
	_pause_overlay.visible = false
	_ui_layer.add_child(_pause_overlay)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(cc)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	cc.add_child(vb)

	_pause_title = Label.new()
	_pause_title.text = I18n.t("pause_title")
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title.add_theme_font_size_override("font_size", 46)
	vb.add_child(_pause_title)

	_pause_resume_btn = _make_overlay_btn(I18n.t("btn_resume"), Color("#22c55e"))
	_pause_resume_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_close_pause()
	)
	vb.add_child(_pause_resume_btn)

	_pause_settle_btn = _make_overlay_btn(I18n.t("btn_settle"), Color("#f59e0b"))
	_pause_settle_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_pause_overlay.visible = false
		_game_world.finish_endless_and_submit()
	)
	_pause_settle_btn.visible = false
	vb.add_child(_pause_settle_btn)

	_pause_restart_btn = _make_overlay_btn(I18n.t("btn_restart"), Color("#0ea5e9"))
	_pause_restart_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		if GameManager.is_endless_mode():
			GameManager.resume_endless = false
			SaveManager.clear_endless_snapshot(GameManager.get_mode_key())
		_on_start_game()
	)
	vb.add_child(_pause_restart_btn)

	_pause_home_btn = _make_overlay_btn(I18n.t("btn_home"), Color("#64748b"))
	_pause_home_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		GameManager.go_menu()
	)
	vb.add_child(_pause_home_btn)


func _build_result_overlay() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_overlay.color = Color(0.06, 0.12, 0.22, 0.62)
	_result_overlay.visible = false
	_ui_layer.add_child(_result_overlay)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(cc)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 20)
	cc.add_child(vb)

	_res_title = Label.new()
	_res_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_title.add_theme_font_size_override("font_size", 48)
	vb.add_child(_res_title)

	_res_detail = Label.new()
	_res_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_detail.add_theme_font_size_override("font_size", 26)
	vb.add_child(_res_detail)

	_res_rank = Label.new()
	_res_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_rank.add_theme_font_size_override("font_size", 28)
	_res_rank.add_theme_color_override("font_color", Color("#fde047"))
	_res_rank.visible = false
	vb.add_child(_res_rank)

	_res_primary_btn = _make_overlay_btn(I18n.t("btn_next_stage"), Color("#22c55e"))
	_res_primary_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		if _res_primary_btn.text == I18n.t("btn_next_stage"):
			GameManager.start_stage(GameManager.current_stage_id + 1)
		elif GameManager.is_endless_mode() and SaveManager.is_endless_rest_locked():
			_result_overlay.visible = false
			_rest_overlay.open_rest_guard(I18n.t("btn_home"))
		else:
			_on_start_game()
	)
	vb.add_child(_res_primary_btn)

	_res_retry_btn = _make_overlay_btn(I18n.t("btn_retry_3star"), Color("#0ea5e9"))
	_res_retry_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		if GameManager.is_endless_mode() and SaveManager.is_endless_rest_locked():
			_result_overlay.visible = false
			_rest_overlay.open_rest_guard(I18n.t("btn_home"))
		else:
			_on_start_game()
	)
	vb.add_child(_res_retry_btn)

	_res_home_btn = _make_overlay_btn(I18n.t("btn_home"), Color("#64748b"))
	_res_home_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		GameManager.go_menu()
	)
	vb.add_child(_res_home_btn)


func _make_overlay_btn(txt: String, col: Color) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(360.0, 74.0)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", Color.WHITE)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(20)
	b.add_theme_stylebox_override("normal", sb)
	return b

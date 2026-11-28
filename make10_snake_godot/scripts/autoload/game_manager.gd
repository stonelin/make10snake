extends Node

## 全局对局路由、当前模式上下文与 PC 全屏快捷键管理

enum RunMode {
	STAGE,
	ENDLESS,
	WEAKNESS_TRAINING,
	ADVANCED_TARGET20,
	ADVANCED_TARGET20_ENDLESS,
	ADVANCED_SUBTRACT,
	ADVANCED_SUBTRACT_ENDLESS,
}

const LEADERBOARD_MODES: Array[Array] = [
	["endless_classic", "经典无尽"],
	["endless_target20", "20目标·无尽"],
	["endless_subtract", "加减混合·无尽"],
	["adv_target20", "20目标·闯关"],
	["adv_subtract", "加减混合·闯关"],
	["stage", "闯关冒险"],
	["weakness", "弱项特训"],
]

var current_mode: RunMode = RunMode.STAGE
var current_stage_id: int = 1
var training_pool: Array[int] = []
var resume_endless: bool = false

signal request_show_menu()
signal request_start_game()
signal fullscreen_changed(is_fs: bool)


func _unhandled_input(event: InputEvent) -> void:
	if is_mobile_device():
		return
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.pressed and not k.echo:
			if k.keycode == KEY_F11 or (k.alt_pressed and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER)):
				toggle_fullscreen()
				get_viewport().set_input_as_handled()


func is_fullscreen() -> bool:
	var m: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func toggle_fullscreen() -> void:
	if is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		fullscreen_changed.emit(false)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		fullscreen_changed.emit(true)


func is_endless_mode(mode: RunMode = current_mode) -> bool:
	return mode == RunMode.ENDLESS or mode == RunMode.ADVANCED_TARGET20_ENDLESS or mode == RunMode.ADVANCED_SUBTRACT_ENDLESS


func is_target20_mode(mode: RunMode = current_mode) -> bool:
	return mode == RunMode.ADVANCED_TARGET20 or mode == RunMode.ADVANCED_TARGET20_ENDLESS


func is_subtract_mode(mode: RunMode = current_mode) -> bool:
	return mode == RunMode.ADVANCED_SUBTRACT or mode == RunMode.ADVANCED_SUBTRACT_ENDLESS


func get_mode_key(mode: RunMode = current_mode) -> String:
	match mode:
		RunMode.STAGE:
			return "stage"
		RunMode.ENDLESS:
			return "endless_classic"
		RunMode.WEAKNESS_TRAINING:
			return "weakness"
		RunMode.ADVANCED_TARGET20:
			return "adv_target20"
		RunMode.ADVANCED_TARGET20_ENDLESS:
			return "endless_target20"
		RunMode.ADVANCED_SUBTRACT:
			return "adv_subtract"
		RunMode.ADVANCED_SUBTRACT_ENDLESS:
			return "endless_subtract"
	return "stage"


func get_mode_display_name(mode_key: String) -> String:
	return I18n.t("mode_" + mode_key)


func is_mobile_device() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or DisplayServer.is_touchscreen_available()


func start_stage(stage_id: int) -> void:
	current_mode = RunMode.STAGE
	current_stage_id = clampi(stage_id, 1, GameData.stages.size())
	training_pool.clear()
	resume_endless = false
	request_start_game.emit()


func start_endless(p_resume: bool = false, mode: RunMode = RunMode.ENDLESS) -> void:
	current_mode = mode
	training_pool.clear()
	resume_endless = p_resume
	if not p_resume:
		SaveManager.clear_endless_snapshot(get_mode_key(mode))
	request_start_game.emit()


func start_weakness_training() -> void:
	current_mode = RunMode.WEAKNESS_TRAINING
	training_pool = WeaknessTracker.get_top_weak_numbers()
	resume_endless = false
	request_start_game.emit()


func start_advanced(mode: RunMode) -> void:
	current_mode = mode
	training_pool.clear()
	resume_endless = false
	request_start_game.emit()


func go_menu() -> void:
	request_show_menu.emit()

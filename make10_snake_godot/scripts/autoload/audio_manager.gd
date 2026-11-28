extends Node

## 音频管理器（预缓存零 GC 兜底音效 + BGM 平滑 Ducking + MP3/WAV 全平台热替换）

const PENTATONIC_HZ: Array[float] = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.51]
const BGM_BASE_DB: float = -8.0

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _last_bounce_ms: int = 0
var _duck_tween: Tween
var _synth_cache: Dictionary[String, AudioStreamWAV] = {}


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"BGM"
	add_child(_bgm_player)

	for i: int in range(8):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_players.append(p)

	if DisplayServer.get_name() != "headless":
		_prebuild_synth_cache()

	apply_volume_settings()


func _prebuild_synth_cache() -> void:
	for i: int in range(8):
		_synth_cache["correct_%d" % (i + 1)] = _build_sine_wav(PENTATONIC_HZ[i], PENTATONIC_HZ[i] * 1.25, 0.20, 0.20)
	_synth_cache["too_big"] = _build_sine_wav(210.0, 125.0, 0.36, 0.22)
	_synth_cache["too_small"] = _build_sine_wav(260.0, 180.0, 0.30, 0.18)
	_synth_cache["tail_pop"] = _build_sine_wav(320.0, 260.0, 0.12, 0.12)
	_synth_cache["wall_bounce"] = _build_sine_wav(280.0, 420.0, 0.14, 0.14)
	_synth_cache["self_bonk"] = _build_sine_wav(360.0, 240.0, 0.16, 0.16)
	_synth_cache["cloud_escape"] = _build_sine_wav(420.0, 680.0, 0.24, 0.14)
	_synth_cache["ui_click"] = _build_sine_wav(660.0, 700.0, 0.06, 0.10)
	_synth_cache["fail"] = _build_sine_wav(380.0, 220.0, 0.35, 0.18)


func apply_volume_settings() -> void:
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	if bgm_idx >= 0:
		AudioServer.set_bus_mute(bgm_idx, not bool(SaveManager.get_setting("bgm_enabled", true)))
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, not bool(SaveManager.get_setting("sfx_enabled", true)))


func duck_bgm(hold_sec: float = 0.75) -> void:
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	if bgm_idx < 0:
		return
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	AudioServer.set_bus_volume_db(bgm_idx, BGM_BASE_DB - 6.0)
	_duck_tween = create_tween()
	_duck_tween.tween_interval(hold_sec)
	_duck_tween.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(bgm_idx, v), BGM_BASE_DB - 6.0, BGM_BASE_DB, 0.35)


func play_bgm(file_name: String) -> void:
	var path: String = "res://assets/audio/bgm/" + file_name
	if not ResourceLoader.exists(path):
		return
	var stream: Resource = load(path)
	if stream is AudioStream and _bgm_player.stream != stream:
		_bgm_player.stream = stream
		_bgm_player.play()


func play_correct(combo: int) -> void:
	var idx: int = clampi(combo, 1, 8)
	if _try_play_file("res://assets/audio/sfx/sfx_eat_correct_%d.mp3" % idx, 0.0):
		return
	_play_cached("correct_%d" % idx, 0.0)


func play_too_big() -> void:
	duck_bgm(0.7)
	var variant: int = (randi() % 2) + 1
	if _try_play_file("res://assets/audio/sfx/sfx_eat_too_big_%d.mp3" % variant, 0.0):
		return
	_play_cached("too_big", 0.0)


func play_too_small() -> void:
	duck_bgm(0.7)
	var variant: int = (randi() % 2) + 1
	if _try_play_file("res://assets/audio/sfx/sfx_eat_too_small_%d.mp3" % variant, 0.0):
		return
	_play_cached("too_small", 0.0)


func play_tail_pop_delayed() -> void:
	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree():
		return
	if _try_play_file("res://assets/audio/sfx/sfx_tail_pop.mp3", -4.0):
		return
	_play_cached("tail_pop", -4.0)


func play_wall_bounce() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_bounce_ms < 150:
		return
	_last_bounce_ms = now
	if _try_play_file("res://assets/audio/sfx/sfx_wall_bounce.mp3", -2.0):
		return
	_play_cached("wall_bounce", -2.0)


func play_self_bonk() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_bounce_ms < 150:
		return
	_last_bounce_ms = now
	if _try_play_file("res://assets/audio/sfx/sfx_self_bonk.mp3", -1.0):
		return
	_play_cached("self_bonk", -1.0)


func play_cloud_escape() -> void:
	if _try_play_file("res://assets/audio/sfx/sfx_cloud_escape.mp3", -2.0):
		return
	_play_cached("cloud_escape", -2.0)


func play_ui_click() -> void:
	if _try_play_file("res://assets/audio/sfx/sfx_ui_click.mp3", -2.0):
		return
	_play_cached("ui_click", -2.0)


func play_victory() -> void:
	duck_bgm(1.2)
	if _try_play_file("res://assets/audio/bgm/bgm_victory_jingle.mp3", 0.0):
		return
	# 错峰 4 音欢呼琶音
	var steps: Array[int] = [1, 3, 5, 6]
	for idx_i: int in range(steps.size()):
		_play_cached("correct_%d" % steps[idx_i], 0.0)
		await get_tree().create_timer(0.11).timeout
		if not is_inside_tree():
			return


func play_fail() -> void:
	duck_bgm(0.9)
	if _try_play_file("res://assets/audio/bgm/bgm_retry_jingle.mp3", 0.0):
		return
	_play_cached("fail", 0.0)


func _get_free_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			return p
	return _sfx_players[0]


func _try_play_file(path: String, volume_db: float) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var res: Resource = load(path)
	if res is AudioStream:
		var p: AudioStreamPlayer = _get_free_player()
		p.stream = res
		p.volume_db = volume_db
		p.play()
		return true
	return false


func _play_cached(key: String, vol_db: float) -> void:
	if not bool(SaveManager.get_setting("sfx_enabled", true)):
		return
	if not _synth_cache.has(key):
		return
	var p: AudioStreamPlayer = _get_free_player()
	p.stream = _synth_cache[key]
	p.volume_db = vol_db
	p.play()


func _build_sine_wav(f0: float, f1: float, duration: float, amp: float) -> AudioStreamWAV:
	var mix_rate: int = 22050
	var count: int = maxi(1, int(mix_rate * duration))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(f0, f1, t)
		var env: float = sin(t * PI)
		phase += TAU * freq / float(mix_rate)
		var sample: int = clampi(int(sin(phase) * amp * env * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, sample)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = bytes
	return wav

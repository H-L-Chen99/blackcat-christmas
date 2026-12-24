extends Node

## 全域音效與背景音樂管理器（Autoload: AudioManager）
## 支援獨立調整 BGM 與 SFX 音量，並提供全場景共用的音量控制彈窗。

const SFX_POOL_SIZE: int = 10
const AUDIO_CFG_PATH: String = "user://blackcat_audio.json"

signal mute_changed(muted: bool)

var is_muted: bool = false
var bgm_volume: float = 0.28   # 0.0 ~ 1.0 (預設柔和背景音)
var sfx_volume: float = 0.72   # 0.0 ~ 1.0

var _sfx_streams: Dictionary = {}
var _bgm_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _current_bgm: String = ""

var _vol_layer: CanvasLayer = null
var _bgm_slider: HSlider = null
var _sfx_slider: HSlider = null
var _bgm_val_lbl: Label = null
var _sfx_val_lbl: Label = null
var _mute_toggle_btn: Button = null


func _ready() -> void:
	_load_audio_settings()
	_load_audio_assets()

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	for i: int in range(SFX_POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)

	_apply_volumes()
	_build_volume_dialog()


func _load_audio_assets() -> void:
	var sfx_names: Array[String] = [
		"coin", "bell", "star", "jump", "double_jump",
		"click", "buy", "countdown", "go", "finish", "bonk"
	]
	for s_name: String in sfx_names:
		var stream: AudioStream = _load_first_existing_audio(s_name)
		if stream != null:
			_sfx_streams[s_name] = stream

	for b_name: String in ["bgm_menu", "bgm_game"]:
		var stream: AudioStream = _load_first_existing_audio(b_name)
		if stream != null:
			_bgm_streams[b_name] = stream


func _load_first_existing_audio(base_name: String) -> AudioStream:
	for ext: String in ["mp3", "ogg", "wav"]:
		var path: String = "res://assets/audio/%s.%s" % [base_name, ext]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


func _apply_volumes() -> void:
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, is_muted)
	if _bgm_player != null:
		# 首頁 bgm_menu 因方波較厚實，額外再 * 0.9 讓音量與遊戲中一致柔和
		var track_scale: float = 0.9 if _current_bgm == "bgm_menu" else 1.0
		_bgm_player.volume_db = -80.0 if bgm_volume <= 0.005 else (linear_to_db(bgm_volume * 0.8 * track_scale) - 3.0)


func set_bgm_volume(val: float) -> void:
	bgm_volume = clampf(val, 0.0, 1.0)
	_apply_volumes()
	_save_audio_settings()


func set_sfx_volume(val: float) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	_save_audio_settings()


func toggle_mute() -> void:
	is_muted = not is_muted
	_apply_volumes()
	_save_audio_settings()
	mute_changed.emit(is_muted)
	_sync_dialog_ui()


func play_sfx(sfx_name: String, pitch_variation: float = 0.04, volume_offset_db: float = 0.0) -> void:
	if is_muted or sfx_volume <= 0.005 or not _sfx_streams.has(sfx_name):
		return
	var stream: AudioStream = _sfx_streams[sfx_name] as AudioStream
	if stream == null:
		return

	var player: AudioStreamPlayer = _get_free_sfx_player()
	player.stream = stream
	player.volume_db = linear_to_db(sfx_volume) + volume_offset_db
	if pitch_variation > 0.0:
		player.pitch_scale = randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	else:
		player.pitch_scale = 1.0
	player.play()


func play_bgm(track_name: String, pitch_scale: float = 1.0) -> void:
	if not _bgm_streams.has(track_name):
		return
	if _current_bgm == track_name and _bgm_player.playing:
		_bgm_player.pitch_scale = pitch_scale
		return
	_current_bgm = track_name
	_bgm_player.stream = _bgm_streams[track_name] as AudioStream
	_bgm_player.pitch_scale = pitch_scale
	_apply_volumes()
	_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm = ""
	if _bgm_player != null:
		_bgm_player.stop()


func _on_bgm_finished() -> void:
	if not _current_bgm.is_empty() and _bgm_player != null and _bgm_player.stream != null:
		_bgm_player.play()


func _get_free_sfx_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			return p
	return _sfx_players[0]


# ==============================================================================
# 全場景共用音量調整彈窗
# ==============================================================================
func open_volume_dialog() -> void:
	if _vol_layer == null:
		_build_volume_dialog()
	_sync_dialog_ui()
	_vol_layer.visible = true


func close_volume_dialog() -> void:
	if _vol_layer != null:
		_vol_layer.visible = false


func _build_volume_dialog() -> void:
	_vol_layer = CanvasLayer.new()
	_vol_layer.layer = 100
	_vol_layer.visible = false
	add_child(_vol_layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.04, 0.1, 0.55)
	_vol_layer.add_child(dimmer)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -210
	panel.offset_top = -125
	panel.offset_right = 210
	panel.offset_bottom = 125
	_vol_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "🔊 音量設定"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.91, 0.52, 1))
	vbox.add_child(title)

	# BGM Row
	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 10)
	vbox.add_child(bgm_row)
	var bgm_lbl := Label.new()
	bgm_lbl.text = "🎵 背景音樂"
	bgm_lbl.custom_minimum_size = Vector2(105, 0)
	bgm_row.add_child(bgm_lbl)
	_bgm_slider = HSlider.new()
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 100.0
	_bgm_slider.step = 1.0
	_bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_slider.value_changed.connect(func(v: float):
		set_bgm_volume(v / 100.0)
		_bgm_val_lbl.text = "%d%%" % int(v)
	)
	bgm_row.add_child(_bgm_slider)
	_bgm_val_lbl = Label.new()
	_bgm_val_lbl.custom_minimum_size = Vector2(48, 0)
	_bgm_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bgm_row.add_child(_bgm_val_lbl)

	# SFX Row
	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 10)
	vbox.add_child(sfx_row)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "🔔 遊戲音效"
	sfx_lbl.custom_minimum_size = Vector2(105, 0)
	sfx_row.add_child(sfx_lbl)
	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 100.0
	_sfx_slider.step = 1.0
	_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_slider.value_changed.connect(func(v: float):
		set_sfx_volume(v / 100.0)
		_sfx_val_lbl.text = "%d%%" % int(v)
	)
	_sfx_slider.drag_ended.connect(func(_changed: bool): play_sfx("coin", 0.0))
	sfx_row.add_child(_sfx_slider)
	_sfx_val_lbl = Label.new()
	_sfx_val_lbl.custom_minimum_size = Vector2(48, 0)
	_sfx_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sfx_row.add_child(_sfx_val_lbl)

	# Buttons
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	_mute_toggle_btn = Button.new()
	_mute_toggle_btn.custom_minimum_size = Vector2(140, 40)
	_mute_toggle_btn.pressed.connect(func(): toggle_mute())
	btn_row.add_child(_mute_toggle_btn)

	var close_btn := Button.new()
	close_btn.text = "確定關閉"
	close_btn.custom_minimum_size = Vector2(120, 40)
	close_btn.pressed.connect(func():
		play_sfx("click")
		close_volume_dialog()
	)
	btn_row.add_child(close_btn)


func _sync_dialog_ui() -> void:
	if _bgm_slider != null:
		_bgm_slider.set_value_no_signal(round(bgm_volume * 100.0))
		_bgm_val_lbl.text = "%d%%" % int(round(bgm_volume * 100.0))
	if _sfx_slider != null:
		_sfx_slider.set_value_no_signal(round(sfx_volume * 100.0))
		_sfx_val_lbl.text = "%d%%" % int(round(sfx_volume * 100.0))
	if _mute_toggle_btn != null:
		_mute_toggle_btn.text = "🔊 取消靜音" if is_muted else "🔇 全部靜音"


func _save_audio_settings() -> void:
	var f := FileAccess.open(AUDIO_CFG_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"is_muted": is_muted,
			"bgm_volume": bgm_volume,
			"sfx_volume": sfx_volume,
		}))
		f.close()


func _load_audio_settings() -> void:
	if not FileAccess.file_exists(AUDIO_CFG_PATH):
		return
	var f := FileAccess.open(AUDIO_CFG_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		is_muted = bool(parsed.get("is_muted", false))
		bgm_volume = clampf(float(parsed.get("bgm_volume", 0.28)), 0.0, 1.0)
		sfx_volume = clampf(float(parsed.get("sfx_volume", 0.72)), 0.0, 1.0)

extends Node2D

const GAME_DURATION := 30.0
const GROUND_Y := 428.0
const CEILING_Y := 92.0
const MIN_X := 95.0
const MAX_X := 825.0

const MOVE_SPEED := 360.0
const MOVE_ACCEL := 2200.0
const MOVE_FRICTION := 1800.0

const GRAVITY := 1100.0
const FALL_GRAVITY_MULT := 1.28
const JUMP_VELOCITY := -620.0
const DOUBLE_JUMP_VELOCITY := -580.0
const MAX_JUMPS := 2

const BASE_COIN_SPEED := 310.0
const PICKUP_RADIUS := 78.0
const MAGNET_RADIUS := 250.0

@onready var backdrop: Node2D = $Backdrop
@onready var collectibles_layer: Node2D = $CollectiblesLayer
@onready var player_sleigh: Node2D = $PlayerSleigh
@onready var effects_layer: Node2D = $EffectsLayer
@onready var mobile_controls: MobileControls = $MobileControls

@onready var player_label: Label = $HUD/TopMargin/TopPanel/HBox/PlayerLabel
@onready var fever_label: Label = $HUD/TopMargin/TopPanel/HBox/FeverLabel
@onready var score_label: Label = $HUD/TopMargin/TopPanel/HBox/ScoreLabel
@onready var timer_label: Label = $HUD/TopMargin/TopPanel/HBox/TimerLabel
@onready var touch_toggle_btn: Button = $HUD/TopMargin/TopPanel/HBox/TouchToggleBtn
@onready var mute_btn: Button = $HUD/TopMargin/TopPanel/HBox/MuteBtn
@onready var center_banner: Label = $HUD/CenterBanner

@onready var result_panel: PanelContainer = $HUD/ResultPanel
@onready var result_score: Label = $HUD/ResultPanel/VBox/ResultScore
@onready var result_sub: Label = $HUD/ResultPanel/VBox/ResultSub
@onready var retry_btn: Button = $HUD/ResultPanel/VBox/Btns/RetryBtn
@onready var shop_btn: Button = $HUD/ResultPanel/VBox/Btns/ShopBtn
@onready var rank_btn: Button = $HUD/ResultPanel/VBox/Btns/RankBtn

var _coin_textures: Array[Texture2D] = []
var _bell_tex: Texture2D
var _star_tex: Texture2D
var _coal_tex: Texture2D

var _state: String = "countdown"  # countdown, playing, finished
var _countdown: float = 2.6
var _last_banner_stage: int = -1
var _time_left: float = GAME_DURATION
var _score: int = 0
var _fever_timer: float = 0.0
var _spawn_timer: float = 0.0
var _coal_timer: float = 2.6
var _hurt_flash_timer: float = 0.0
var _anim_time: float = 0.0

# 物理狀態（左右移動＋跳躍／二段跳）
var _vel: Vector2 = Vector2.ZERO
var _jumps_used: int = 0
var _is_on_ground: bool = true

# Each item: {node: Sprite2D, kind: String, value: int, speed: float, base_y: float, phase: float}
var _items: Array = []


func _ready() -> void:
	for i in range(4):
		_coin_textures.append(load("res://assets/sprites/coin_%d.png" % i))
	_bell_tex = load("res://assets/sprites/bonus_bell.png")
	_star_tex = load("res://assets/sprites/bonus_star.png")
	_coal_tex = load("res://assets/sprites/hazard_coal.png")

	var acc := GameData.get_current_account()
	player_label.text = "[%s] %s" % [str(acc.get("id", "00")), str(acc.get("name", "玩家"))]
	player_sleigh.apply_equipped(acc.get("equipped", {}))
	player_sleigh.position = Vector2(220.0, GROUND_Y)

	touch_toggle_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.03, -6.0)
		mobile_controls.set_controls_visible(not mobile_controls.is_controls_visible())
	)
	mute_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		AudioManager.open_volume_dialog()
	)
	AudioManager.mute_changed.connect(func(_m): _update_mute_btn())
	_update_mute_btn()

	retry_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().reload_current_scene()
	)
	shop_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/dressup.tscn")
	)
	rank_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/leaderboard.tscn")
	)

	AudioManager.play_bgm("bgm_game", 1.0)


func _update_mute_btn() -> void:
	mute_btn.text = "🔇 音量" if AudioManager.is_muted else "🔊 音量"


func _process(delta: float) -> void:
	_anim_time += delta

	if _state == "countdown":
		_countdown -= delta
		var stage := 0
		if _countdown > 1.7:
			stage = 3
			center_banner.text = "3"
		elif _countdown > 0.9:
			stage = 2
			center_banner.text = "2"
		elif _countdown > 0.2:
			stage = 1
			center_banner.text = "1"
		elif _countdown > -0.35:
			stage = 0
			center_banner.text = "GO! 🎄"
		else:
			center_banner.visible = false
			_state = "playing"
			return

		if stage != _last_banner_stage:
			_last_banner_stage = stage
			if stage == 0:
				AudioManager.play_sfx("go", 0.0, -2.0)
			else:
				AudioManager.play_sfx("countdown", 0.0, -4.0)

		_update_player(delta)
		return

	if _state == "finished":
		return

	# Playing state
	_time_left = maxf(0.0, _time_left - delta)
	timer_label.text = "⏱ %.1fs" % _time_left
	if _time_left <= 5.0:
		timer_label.add_theme_color_override("font_color", Color(1, 0.35, 0.35, 1))

	if _fever_timer > 0.0:
		_fever_timer = maxf(0.0, _fever_timer - delta)
		backdrop.base_scroll_speed = 360.0
		AudioManager.play_bgm("bgm_game", 1.12)
		fever_label.text = "⭐ 無敵磁鐵加速中！可撞飛煤炭 (%.1fs)" % _fever_timer
	else:
		backdrop.base_scroll_speed = 240.0
		AudioManager.play_bgm("bgm_game", 1.0)
		fever_label.text = "💰+10 ｜ 🔔+50 ｜ ⭐+100(無敵磁鐵) ｜ ⚫煤炭-30"

	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)
		player_sleigh.modulate = Color(1.0, 0.42, 0.42, 1.0) if int(_hurt_flash_timer * 20.0) % 2 == 0 else Color(1, 1, 1, 1)
	else:
		player_sleigh.modulate = Color(1, 1, 1, 1)

	_update_player(delta)
	_update_spawner(delta)
	_update_coal_spawner(delta)
	_update_items(delta)

	if _time_left <= 0.0:
		_finish_game()


func _update_player(delta: float) -> void:
	# 1. 左右移動（手機左虛擬搖桿 move_left/move_right 或鍵盤 A/D、←/→）
	var axis_x := Input.get_axis("move_left", "move_right")
	if absf(axis_x) > 0.01:
		_vel.x = move_toward(_vel.x, axis_x * MOVE_SPEED, MOVE_ACCEL * delta)
	else:
		_vel.x = move_toward(_vel.x, 0.0, MOVE_FRICTION * delta)

	# 2. 跳躍與二段跳（手機右下「跳躍」按鈕或空白鍵／W／↑）
	if Input.is_action_just_pressed("jump") and _jumps_used < MAX_JUMPS:
		if _jumps_used == 0:
			_vel.y = JUMP_VELOCITY
			AudioManager.play_sfx("jump", 0.05, -3.0)
			_spawn_sparkle(player_sleigh.position + Vector2(0, 32), Color(0.92, 0.96, 1.0, 0.9))
		else:
			_vel.y = DOUBLE_JUMP_VELOCITY
			AudioManager.play_sfx("double_jump", 0.05, -2.0)
			_spawn_sparkle(player_sleigh.position + Vector2(0, 20), Color(1.0, 0.92, 0.45, 1.0))
		_jumps_used += 1
		_is_on_ground = false

	# 3. 重力與落地
	if not _is_on_ground:
		var g := GRAVITY * (FALL_GRAVITY_MULT if _vel.y > 0.0 else 1.0)
		_vel.y += g * delta

	player_sleigh.position += _vel * delta
	player_sleigh.position.x = clampf(player_sleigh.position.x, MIN_X, MAX_X)

	if player_sleigh.position.y < CEILING_Y:
		player_sleigh.position.y = CEILING_Y
		if _vel.y < 0.0:
			_vel.y = 0.0

	if player_sleigh.position.y >= GROUND_Y:
		player_sleigh.position.y = GROUND_Y
		_vel.y = 0.0
		_is_on_ground = true
		_jumps_used = 0

	# 4. 雪橇抬頭／俯衝動態傾斜感
	var target_rot := 0.0
	if not _is_on_ground:
		target_rot = clampf(_vel.y * 0.00042, -0.26, 0.22)
	else:
		target_rot = sin(_anim_time * 8.0) * 0.018
	player_sleigh.rotation = lerpf(player_sleigh.rotation, target_rot, delta * 14.0)


func _update_spawner(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return

	var progress := 1.0 - (_time_left / GAME_DURATION)
	_spawn_timer = lerpf(0.88, 0.54, progress)

	var pattern := randi() % 5
	var start_x := 1010.0

	match pattern:
		0:
			# 跳躍弧形金幣串（6枚，剛好一段跳吃滿）
			for i in range(6):
				var t := float(i) / 5.0
				var y := GROUND_Y - 24.0 - sin(t * PI) * 145.0
				_spawn_item("coin", start_x + i * 54.0, clampf(y, CEILING_Y + 20.0, GROUND_Y - 12.0))
		1:
			# 地面衝刺排＋高空二段跳金鈴鐺
			for i in range(5):
				_spawn_item("coin", start_x + i * 52.0, GROUND_Y - 16.0)
			_spawn_item("bell", start_x + 2 * 52.0, GROUND_Y - 220.0)
		2:
			# 雙層波浪金幣＋金鈴鐺
			var mid_y := randf_range(220.0, 340.0)
			for i in range(4):
				_spawn_item("coin", start_x + i * 54.0, clampf(mid_y - 42.0, CEILING_Y + 20.0, GROUND_Y - 16.0))
				_spawn_item("coin", start_x + i * 54.0, clampf(mid_y + 42.0, CEILING_Y + 20.0, GROUND_Y - 16.0))
			_spawn_item("bell", start_x + 4 * 54.0 + 16.0, mid_y)
		3:
			# 階梯跳躍衝刺＋高空聖誕星（二段跳輕鬆可吃到！）
			for i in range(5):
				var y := clampf(GROUND_Y - 20.0 - i * 48.0, CEILING_Y + 40.0, GROUND_Y - 16.0)
				_spawn_item("coin", start_x + i * 52.0, y)
			if randf() < 0.72:
				_spawn_item("star", start_x + 5 * 52.0 + 18.0, 185.0)
		4:
			# 聖誕驚喜菱形金幣群
			var cy := randf_range(210.0, 325.0)
			var offsets := [
				Vector2(0, 0), Vector2(46, -42), Vector2(46, 42),
				Vector2(92, -76), Vector2(92, 0), Vector2(92, 76),
				Vector2(138, -42), Vector2(138, 42), Vector2(184, 0)
			]
			for off in offsets:
				var kind := "bell" if off == Vector2(92, 0) else "coin"
				_spawn_item(kind, start_x + off.x, clampf(cy + off.y, CEILING_Y + 20.0, GROUND_Y - 14.0))


func _update_coal_spawner(delta: float) -> void:
	_coal_timer -= delta
	if _coal_timer > 0.0:
		return
	_coal_timer = randf_range(2.3, 3.6)
	var coal_y := GROUND_Y - 14.0 if randf() < 0.55 else randf_range(215.0, 345.0)
	_spawn_item("coal", 1040.0, coal_y)


func _spawn_item(kind: String, x: float, y: float) -> void:
	var sp := Sprite2D.new()
	sp.position = Vector2(x, y)
	var val := 10
	if kind == "coin":
		sp.texture = _coin_textures[0]
		sp.scale = Vector2(0.9, 0.9)
		val = 10
	elif kind == "bell":
		sp.texture = _bell_tex
		sp.scale = Vector2(0.95, 0.95)
		val = 50
	elif kind == "star":
		sp.texture = _star_tex
		sp.scale = Vector2(1.05, 1.05)
		val = 100
	elif kind == "coal":
		sp.texture = _coal_tex
		sp.scale = Vector2(1.0, 1.0)
		val = -30

	collectibles_layer.add_child(sp)
	_items.append({
		"node": sp,
		"kind": kind,
		"value": val,
		"speed": BASE_COIN_SPEED * (1.12 if kind == "coal" else 1.0),
		"base_y": y,
		"phase": randf() * TAU,
	})


func _update_items(delta: float) -> void:
	var speed_mult := 1.38 if _fever_timer > 0.0 else 1.0
	var frame_idx := int(_anim_time * 9.0) % 4
	var player_pos := player_sleigh.position

	for i in range(_items.size() - 1, -1, -1):
		var it: Dictionary = _items[i]
		var sp: Sprite2D = it["node"]
		sp.position.x -= it["speed"] * speed_mult * delta

		if it["kind"] == "coin":
			sp.texture = _coin_textures[frame_idx]
		elif it["kind"] == "coal":
			sp.rotation -= delta * 4.5
		else:
			sp.position.y = it["base_y"] + sin(_anim_time * 4.5 + it["phase"]) * 8.0

		var dist := sp.position.distance_to(player_pos)
		# 磁鐵只吸加分道具，絕不吸煤炭！
		if _fever_timer > 0.0 and it["kind"] != "coal" and dist < MAGNET_RADIUS:
			sp.position = sp.position.lerp(player_pos, delta * 11.0)
			dist = sp.position.distance_to(player_pos)

		var hit_radius := 56.0 if it["kind"] == "coal" else PICKUP_RADIUS
		if dist <= hit_radius:
			_collect_item(it)
			sp.queue_free()
			_items.remove_at(i)
		elif sp.position.x < -80.0:
			sp.queue_free()
			_items.remove_at(i)


func _collect_item(it: Dictionary) -> void:
	var pos: Vector2 = it["node"].position

	if it["kind"] == "coal":
		if _fever_timer > 0.0:
			AudioManager.play_sfx("double_jump", 0.05, -2.0)
			_spawn_popup(pos, "💥 撞飛煤炭!", Color(0.55, 0.96, 1, 1))
			_spawn_sparkle(pos, Color(1.0, 0.78, 0.3, 1.0))
		else:
			_score = maxi(0, _score - 30)
			score_label.text = "💰 +%d" % _score
			_hurt_flash_timer = 0.55
			AudioManager.play_sfx("bonk", 0.06, -1.0)
			_spawn_popup(pos, "-30 ⚫煤炭!", Color(1.0, 0.35, 0.35, 1.0))
			_spawn_sparkle(pos, Color(1.0, 0.38, 0.25, 1.0))
		return

	var val: int = int(it["value"])
	_score += val
	score_label.text = "💰 +%d" % _score

	var col := Color(1, 0.92, 0.4, 1)
	var txt := "+%d" % val
	if it["kind"] == "coin":
		AudioManager.play_sfx("coin", 0.06, -5.0)
	elif it["kind"] == "bell":
		AudioManager.play_sfx("bell", 0.04, -2.0)
		col = Color(1, 0.65, 0.35, 1)
		txt = "+50 🔔"
	elif it["kind"] == "star":
		AudioManager.play_sfx("star", 0.02, -1.0)
		_fever_timer = 4.0
		col = Color(0.55, 0.96, 1, 1)
		txt = "+100 ⭐無敵磁鐵!"

	_spawn_popup(pos, txt, col)
	_spawn_sparkle(pos, col)


func _spawn_popup(pos: Vector2, text_str: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.position = pos - Vector2(28, 22)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2, 1))
	lbl.add_theme_constant_override("outline_size", 4)
	effects_layer.add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 42.0, 0.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(lbl.queue_free)


func _spawn_sparkle(pos: Vector2, col: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 10
	p.lifetime = 0.4
	p.spread = 180.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 120.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 5.5
	p.color = col
	effects_layer.add_child(p)
	p.emitting = true
	get_tree().create_timer(0.5).timeout.connect(p.queue_free)


func _finish_game() -> void:
	_state = "finished"
	backdrop.base_scroll_speed = 40.0
	mobile_controls.set_controls_visible(false)
	AudioManager.play_sfx("finish", 0.0, -1.0)
	AudioManager.play_bgm("bgm_menu", 1.0)
	GameData.record_run_result(_score)

	var acc := GameData.get_current_account()
	result_score.text = "本局獲得：💰 %d 金幣" % _score
	if GameData.last_run_is_record:
		result_sub.text = "🎉 刷新個人最高紀錄！目前總金幣：%d" % int(acc.get("coins", 0))
	else:
		result_sub.text = "金幣已存入錢包！目前總金幣：%d（最高：%d）" % [int(acc.get("coins", 0)), int(acc.get("best_score", 0))]

	result_panel.visible = true

class_name MobileControls
extends CanvasLayer

## 手機端虛擬觸控介面（參考鋼鐵刺蝟專案：左下虛擬搖桿對應 move_left / move_right，右下 TouchScreenButton 對應 jump）
## 手機／平板網頁版自動顯示；PC 端可按 F9 或上方「📱 觸控」按鈕切換顯示測試。

signal visibility_toggled(is_visible: bool)

const JOY_RING_RADIUS: float = 56.0
const JOY_KNOB_RADIUS: float = 22.0
const JOY_MAX_OFFSET: float = 46.0
const JOY_DEADZONE: float = 0.16

var _force_visible: bool = false
var _joy_touch_index: int = -1
var _joy_offset: Vector2 = Vector2.ZERO
var _joy_pressing_left: bool = false
var _joy_pressing_right: bool = false

@onready var controls_root: Control = $ControlsRoot
@onready var joystick_zone: Control = $ControlsRoot/JoystickZone
@onready var joystick_canvas: Control = $ControlsRoot/JoystickZone/JoystickCanvas
@onready var btn_jump: TouchScreenButton = $ControlsRoot/BtnJump


func _ready() -> void:
	add_to_group("mobile_controls")
	var tex_jump: ImageTexture = _make_circle_texture(104, Color(0.18, 0.52, 0.34, 0.65), Color(0.75, 1.0, 0.82, 0.9))
	btn_jump.texture_normal = tex_jump
	btn_jump.pressed.connect(_on_jump_pressed)
	btn_jump.released.connect(_on_jump_released)

	joystick_canvas.draw.connect(_on_joystick_draw)

	# 手機／平板裝置（含 Android/iOS 網頁版與 iPad）自動顯示；桌機預設隱藏，可按 F9 或上方按鈕切換
	var is_mobile_device: bool = (
		OS.has_feature("web_android")
		or OS.has_feature("web_ios")
		or OS.has_feature("mobile")
		or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())
	)
	_force_visible = is_mobile_device
	controls_root.visible = _force_visible
	joystick_canvas.queue_redraw()


func _exit_tree() -> void:
	_release_joystick()


func _on_jump_pressed() -> void:
	btn_jump.modulate.a = 0.45


func _on_jump_released() -> void:
	btn_jump.modulate.a = 1.0


func set_controls_visible(show_controls: bool) -> void:
	_force_visible = show_controls
	controls_root.visible = _force_visible
	if not _force_visible:
		_release_joystick()
		btn_jump.modulate.a = 1.0
	else:
		joystick_canvas.queue_redraw()
	visibility_toggled.emit(_force_visible)


func is_controls_visible() -> bool:
	return _force_visible


func _input(event: InputEvent) -> void:
	if not _force_visible or not controls_root.visible:
		return

	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			if _joy_touch_index == -1 and _is_point_in_joystick_zone(touch.position):
				_joy_touch_index = touch.index
				_update_joystick_from_screen_pos(touch.position)
				get_viewport().set_input_as_handled()
		else:
			if touch.index == _joy_touch_index:
				_release_joystick()
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _joy_touch_index:
			_update_joystick_from_screen_pos(drag.position)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if (event as InputEventKey).keycode == KEY_F9:
			set_controls_visible(not _force_visible)


func _is_point_in_joystick_zone(screen_pos: Vector2) -> bool:
	var local_pos: Vector2 = joystick_zone.get_global_transform_with_canvas().affine_inverse() * screen_pos
	return Rect2(Vector2.ZERO, joystick_zone.size).has_point(local_pos)


func _update_joystick_from_screen_pos(screen_pos: Vector2) -> void:
	var local_pos: Vector2 = joystick_canvas.get_global_transform_with_canvas().affine_inverse() * screen_pos
	var center: Vector2 = joystick_canvas.size * 0.5
	var delta_vec: Vector2 = local_pos - center
	if delta_vec.length() > JOY_MAX_OFFSET:
		delta_vec = delta_vec.normalized() * JOY_MAX_OFFSET
	_joy_offset = delta_vec
	_apply_joystick_actions()
	joystick_canvas.queue_redraw()


func _apply_joystick_actions() -> void:
	var norm_x: float = clampf(_joy_offset.x / JOY_MAX_OFFSET, -1.0, 1.0)
	if norm_x < -JOY_DEADZONE:
		var strength: float = clampf((absf(norm_x) - JOY_DEADZONE) / (0.55 - JOY_DEADZONE), 0.45, 1.0)
		if _joy_pressing_right:
			Input.action_release("move_right")
			_joy_pressing_right = false
		Input.action_press("move_left", strength)
		_joy_pressing_left = true
	elif norm_x > JOY_DEADZONE:
		var strength: float = clampf((norm_x - JOY_DEADZONE) / (0.55 - JOY_DEADZONE), 0.45, 1.0)
		if _joy_pressing_left:
			Input.action_release("move_left")
			_joy_pressing_left = false
		Input.action_press("move_right", strength)
		_joy_pressing_right = true
	else:
		_release_direction_actions_only()


func _release_direction_actions_only() -> void:
	if _joy_pressing_left:
		Input.action_release("move_left")
		_joy_pressing_left = false
	if _joy_pressing_right:
		Input.action_release("move_right")
		_joy_pressing_right = false


func _release_joystick() -> void:
	_joy_touch_index = -1
	_joy_offset = Vector2.ZERO
	_release_direction_actions_only()
	if joystick_canvas != null:
		joystick_canvas.queue_redraw()


func _on_joystick_draw() -> void:
	var center: Vector2 = joystick_canvas.size * 0.5
	var is_active: bool = (_joy_touch_index != -1)

	# 底盤半透明圓形與柔和外圈光暈
	joystick_canvas.draw_circle(center, JOY_RING_RADIUS, Color(0.08, 0.1, 0.16, 0.28 if is_active else 0.20))
	joystick_canvas.draw_arc(center, JOY_RING_RADIUS + 1.2, 0.0, TAU, 64, Color(1.0, 0.94, 0.72, 0.22), 4.0, true)
	joystick_canvas.draw_arc(center, JOY_RING_RADIUS, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.82 if is_active else 0.65), 2.2, true)

	# 左右兩側 < > 方向提示箭頭
	var norm_x: float = _joy_offset.x / JOY_MAX_OFFSET
	var left_col: Color = Color(1.0, 0.95, 0.65, 0.95) if norm_x < -JOY_DEADZONE else Color(1.0, 1.0, 1.0, 0.55)
	var right_col: Color = Color(1.0, 0.95, 0.65, 0.95) if norm_x > JOY_DEADZONE else Color(1.0, 1.0, 1.0, 0.55)

	var arrow_offset_x: float = JOY_RING_RADIUS - 13.0
	var arrow_half_w: float = 4.0
	var arrow_half_h: float = 6.5

	var lc: Vector2 = center + Vector2(-arrow_offset_x, 0.0)
	var left_pts: PackedVector2Array = PackedVector2Array([
		lc + Vector2(arrow_half_w, -arrow_half_h),
		lc + Vector2(-arrow_half_w, 0.0),
		lc + Vector2(arrow_half_w, arrow_half_h)
	])
	joystick_canvas.draw_polyline(left_pts, left_col, 2.2, true)

	var rc: Vector2 = center + Vector2(arrow_offset_x, 0.0)
	var right_pts: PackedVector2Array = PackedVector2Array([
		rc + Vector2(-arrow_half_w, -arrow_half_h),
		rc + Vector2(arrow_half_w, 0.0),
		rc + Vector2(-arrow_half_w, arrow_half_h)
	])
	joystick_canvas.draw_polyline(right_pts, right_col, 2.2, true)

	# 搖桿白色圓球（跟隨手指移動，放開回正）
	var knob_pos: Vector2 = center + _joy_offset
	joystick_canvas.draw_circle(knob_pos + Vector2(0.0, 2.0), JOY_KNOB_RADIUS + 1.5, Color(0.0, 0.0, 0.0, 0.25))
	joystick_canvas.draw_circle(knob_pos, JOY_KNOB_RADIUS, Color(1.0, 1.0, 1.0, 0.90 if is_active else 0.74))


func _make_circle_texture(diameter: int, fill_color: Color, border_color: Color) -> ImageTexture:
	var img: Image = Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var center: float = float(diameter - 1) * 0.5
	var radius: float = float(diameter) * 0.5 - 1.0
	var inner_radius: float = radius - 3.0
	for y: int in range(diameter):
		for x: int in range(diameter):
			var dist: float = Vector2(float(x) - center, float(y) - center).length()
			if dist <= inner_radius:
				img.set_pixel(x, y, fill_color)
			elif dist <= radius:
				img.set_pixel(x, y, border_color)
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)

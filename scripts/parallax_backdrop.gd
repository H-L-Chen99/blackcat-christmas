extends Node2D

@export var base_scroll_speed: float = 120.0

var _layers: Array = []  # Array of {a: Sprite2D, b: Sprite2D, mult: float, width: float}


func _ready() -> void:
	_add_layer("res://assets/backgrounds/bg_far_sky_seamless.png", 0.25)
	_add_layer("res://assets/backgrounds/bg_mid_village_seamless.png", 0.6)
	_add_layer("res://assets/backgrounds/bg_fore_snow_seamless.png", 1.15)
	_add_snow_particles()


func _add_layer(tex_path: String, speed_mult: float) -> void:
	var tex: Texture2D = load(tex_path)
	if not tex:
		return
	var w: float = float(tex.get_width())
	var sp_a := Sprite2D.new()
	sp_a.texture = tex
	sp_a.centered = false
	sp_a.position = Vector2(0, 0)
	add_child(sp_a)

	var sp_b := Sprite2D.new()
	sp_b.texture = tex
	sp_b.centered = false
	sp_b.position = Vector2(w, 0)
	add_child(sp_b)

	_layers.append({"a": sp_a, "b": sp_b, "mult": speed_mult, "width": w})


func _add_snow_particles() -> void:
	var snow := CPUParticles2D.new()
	snow.position = Vector2(480, -10)
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.emission_rect_extents = Vector2(520, 10)
	snow.amount = 65
	snow.lifetime = 6.0
	snow.preprocess = 4.0
	snow.direction = Vector2(-0.4, 1.0)
	snow.spread = 20.0
	snow.gravity = Vector2(-15, 22)
	snow.initial_velocity_min = 25.0
	snow.initial_velocity_max = 65.0
	snow.scale_amount_min = 2.0
	snow.scale_amount_max = 4.5
	snow.color = Color(0.95, 0.98, 1.0, 0.85)
	add_child(snow)


func _process(delta: float) -> void:
	for layer in _layers:
		var dx: float = base_scroll_speed * layer["mult"] * delta
		var w: float = layer["width"]
		var a: Sprite2D = layer["a"]
		var b: Sprite2D = layer["b"]
		a.position.x -= dx
		b.position.x -= dx
		if a.position.x <= -w:
			a.position.x = b.position.x + w
		if b.position.x <= -w:
			b.position.x = a.position.x + w

extends Node2D

@onready var underglow_sprite: Sprite2D = $UnderglowSprite
@onready var rear_deco_sprite: Sprite2D = $RearDecoSprite
@onready var sleigh_back_sprite: Sprite2D = $SleighBackSprite
@onready var cat_sprite: Sprite2D = $CatSprite
@onready var sleigh_front_sprite: Sprite2D = $SleighFrontSprite
@onready var neck_sprite: Sprite2D = $NeckSprite
@onready var hat_sprite: Sprite2D = $HatSprite
@onready var front_deco_sprite: Sprite2D = $FrontDecoSprite
@onready var companion_sprite: Sprite2D = $CompanionSprite

var _comp_bob_time: float = 0.0
const COMPANION_BASE_POS := Vector2(-92, -88)

# 各裝飾的精準對齊偏移位置
const REAR_OFFSETS := {
	"deco_spoiler_red": Vector2(-82, -50),
	"deco_spoiler_gold": Vector2(-82, -50),
	"deco_rocket": Vector2(-98, 4),
	"deco_gift_sack": Vector2(-50, -52),
}

const FRONT_OFFSETS := {
	"deco_holly_lantern": Vector2(54, 4),
	"deco_reindeer_hood": Vector2(74, -30),
	"deco_lights": Vector2(6, -6),
	"deco_underglow": Vector2(0, 48),
}

const HAT_OFFSETS := {
	"hat_santa": Vector2(8, -78),
	"hat_antlers": Vector2(10, -80),
	"hat_crown": Vector2(10, -77),
	"hat_beanie": Vector2(9, -77),
}

const NECK_OFFSETS := {
	"face_sunglasses": Vector2(20, -40),
	"neck_scarf_red": Vector2(0, -10),
	"neck_bell_collar": Vector2(14, -12),
	"neck_gold_chain": Vector2(14, -10),
}


func apply_equipped(equipped: Dictionary) -> void:
	# 1. 雪橇顏色（前後分層：背板與座椅在貓後面，近側雕花擋板在貓前面）
	var sleigh_id: String = str(equipped.get("sleigh_color", "sleigh_red"))
	var sleigh_item := GameData.get_catalog_item("sleigh_color", sleigh_id)
	if sleigh_item.is_empty():
		sleigh_item = GameData.get_catalog_item("sleigh_color", "sleigh_red")
	if not sleigh_item.is_empty():
		var back_path: String = str(sleigh_item["tex"])
		var front_path: String = back_path.replace(".png", "_front.png")
		sleigh_back_sprite.texture = load(back_path)
		if ResourceLoader.exists(front_path):
			sleigh_front_sprite.texture = load(front_path)
			sleigh_front_sprite.visible = true
		else:
			sleigh_front_sprite.visible = false

	# 2. 雪橇尾翼 / 後裝
	var rear_id: String = str(equipped.get("sleigh_rear", "none"))
	if rear_id == "none" or rear_id.is_empty():
		rear_deco_sprite.visible = false
	else:
		var item := GameData.get_catalog_item("sleigh_rear", rear_id)
		if not item.is_empty() and not str(item["tex"]).is_empty():
			rear_deco_sprite.texture = load(item["tex"])
			rear_deco_sprite.position = REAR_OFFSETS.get(rear_id, Vector2(-82, -48))
			rear_deco_sprite.visible = true
		else:
			rear_deco_sprite.visible = false

	# 3. 雪橇前飾 / 霓虹燈效
	var front_id: String = str(equipped.get("sleigh_front", "none"))
	underglow_sprite.visible = false
	front_deco_sprite.visible = false
	if front_id != "none" and not front_id.is_empty():
		var item := GameData.get_catalog_item("sleigh_front", front_id)
		if not item.is_empty() and not str(item["tex"]).is_empty():
			if front_id == "deco_underglow":
				underglow_sprite.texture = load(item["tex"])
				underglow_sprite.position = FRONT_OFFSETS.get(front_id, Vector2(0, 48))
				underglow_sprite.visible = true
			else:
				front_deco_sprite.texture = load(item["tex"])
				front_deco_sprite.position = FRONT_OFFSETS.get(front_id, Vector2(54, 4))
				front_deco_sprite.visible = true

	# 4. 貓咪頭飾
	var hat_id: String = str(equipped.get("hat", "none"))
	if hat_id == "none" or hat_id.is_empty():
		hat_sprite.visible = false
	else:
		var item := GameData.get_catalog_item("hat", hat_id)
		if not item.is_empty() and not str(item["tex"]).is_empty():
			hat_sprite.texture = load(item["tex"])
			hat_sprite.position = HAT_OFFSETS.get(hat_id, Vector2(8, -78))
			hat_sprite.visible = true
		else:
			hat_sprite.visible = false

	# 5. 貓咪臉/脖飾
	var neck_id: String = str(equipped.get("neck", "none"))
	if neck_id == "none" or neck_id.is_empty():
		neck_sprite.visible = false
	else:
		var item := GameData.get_catalog_item("neck", neck_id)
		if not item.is_empty() and not str(item["tex"]).is_empty():
			neck_sprite.texture = load(item["tex"])
			neck_sprite.position = NECK_OFFSETS.get(neck_id, Vector2(0, -10))
			neck_sprite.visible = true
		else:
			neck_sprite.visible = false

	# 6. 冒險夥伴貓咪（漂浮在雪橇後方陪飛！）
	var comp_id: String = str(equipped.get("companion", "none"))
	if comp_id == "none" or comp_id.is_empty():
		companion_sprite.visible = false
	else:
		var item := GameData.get_catalog_item("companion", comp_id)
		if not item.is_empty() and not str(item["tex"]).is_empty():
			companion_sprite.texture = load(item["tex"])
			companion_sprite.position = COMPANION_BASE_POS
			companion_sprite.visible = true
		else:
			companion_sprite.visible = false


func _process(delta: float) -> void:
	if companion_sprite != null and companion_sprite.visible:
		_comp_bob_time += delta * 3.8
		companion_sprite.position.y = COMPANION_BASE_POS.y + sin(_comp_bob_time) * 7.0
		companion_sprite.rotation = sin(_comp_bob_time * 0.7) * 0.06

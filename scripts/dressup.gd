extends Control

@onready var preview_pivot: Node2D = $PreviewPivot
@onready var player_sleigh: Node2D = $PreviewPivot/PlayerSleigh

@onready var back_btn: Button = $Margin/VBox/TopBar/HBox/BackBtn
@onready var account_label: Label = $Margin/VBox/TopBar/HBox/AccountLabel
@onready var rename_btn: Button = $Margin/VBox/TopBar/HBox/RenameBtn
@onready var coins_label: Label = $Margin/VBox/TopBar/HBox/CoinsLabel
@onready var best_label: Label = $Margin/VBox/TopBar/HBox/BestLabel
@onready var leaderboard_btn: Button = $Margin/VBox/TopBar/HBox/LeaderboardBtn
@onready var mute_btn: Button = $Margin/VBox/TopBar/HBox/MuteBtn

@onready var toast_label: Label = $Margin/VBox/Body/LeftArea/PreviewPanel/PVBox/ToastLabel
@onready var action_btn: Button = $Margin/VBox/Body/LeftArea/PreviewPanel/PVBox/ActionRow/ActionBtn
@onready var reset_preview_btn: Button = $Margin/VBox/Body/LeftArea/PreviewPanel/PVBox/ActionRow/ResetPreviewBtn
@onready var start_btn: Button = $Margin/VBox/Body/LeftArea/StartBtn

@onready var tabs_box: HBoxContainer = $Margin/VBox/Body/ShopPanel/ShopVBox/Tabs
@onready var item_grid: GridContainer = $Margin/VBox/Body/ShopPanel/ShopVBox/Scroll/ItemGrid

@onready var rename_dialog: PanelContainer = $RenameDialog
@onready var rename_input: LineEdit = $RenameDialog/VBox/RenameInput
@onready var cancel_rename_btn: Button = $RenameDialog/VBox/Btns/CancelRenameBtn
@onready var ok_rename_btn: Button = $RenameDialog/VBox/Btns/OkRenameBtn

var _categories := ["sleigh_color", "sleigh_rear", "sleigh_front", "hat", "neck", "companion"]
var _current_category := "sleigh_color"
var _tab_buttons := {}
var _bob_time: float = 0.0
var _base_pivot_y: float = 248.0

# 預覽試穿狀態（點右側物品只先預覽，按左側購買／換裝鈕才真正扣款或裝備）
var _preview_equipped: Dictionary = {}
var _selected_category: String = ""
var _selected_item_id: String = ""


func _ready() -> void:
	_base_pivot_y = preview_pivot.position.y
	_preview_equipped = GameData.get_current_account().get("equipped", {}).duplicate(true)

	back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/login.tscn")
	)
	leaderboard_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/leaderboard.tscn")
	)
	start_btn.pressed.connect(func():
		AudioManager.play_sfx("go", 0.0, -3.0)
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	)
	mute_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		AudioManager.open_volume_dialog()
	)
	AudioManager.mute_changed.connect(func(_m): _update_mute_btn())
	_update_mute_btn()

	action_btn.pressed.connect(_on_action_btn_pressed)
	reset_preview_btn.pressed.connect(_on_reset_preview)

	rename_btn.pressed.connect(_on_open_rename)
	cancel_rename_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		rename_dialog.visible = false
	)
	ok_rename_btn.pressed.connect(_on_confirm_rename)
	rename_input.text_submitted.connect(func(_t): _on_confirm_rename())

	_build_tabs()
	GameData.data_updated.connect(_refresh_all)
	AudioManager.play_bgm("bgm_menu", 1.0)
	_refresh_all()


func _update_mute_btn() -> void:
	mute_btn.text = "🔇 音量" if AudioManager.is_muted else "🔊 音量"


func _process(delta: float) -> void:
	_bob_time += delta * 2.4
	preview_pivot.position.y = _base_pivot_y + sin(_bob_time) * 7.0
	preview_pivot.rotation = sin(_bob_time * 0.7) * 0.025


func _build_tabs() -> void:
	for cat in _categories:
		var b := Button.new()
		b.text = GameData.CATEGORY_LABELS.get(cat, cat)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_on_select_tab.bind(cat))
		tabs_box.add_child(b)
		_tab_buttons[cat] = b


func _on_select_tab(cat: String) -> void:
	AudioManager.play_sfx("click")
	_current_category = cat
	_refresh_items()


func _refresh_all() -> void:
	var acc := GameData.get_current_account()
	account_label.text = "[%s] %s" % [str(acc.get("id", "00")), str(acc.get("name", "玩家"))]
	coins_label.text = "💰 %d" % int(acc.get("coins", 0))
	best_label.text = "🏆 最高 %d" % int(acc.get("best_score", 0))
	player_sleigh.apply_equipped(_preview_equipped)
	_refresh_items()
	_refresh_action_bar()


func _refresh_items() -> void:
	for cat in _tab_buttons:
		var tb: Button = _tab_buttons[cat]
		tb.disabled = (cat == _current_category)

	for child in item_grid.get_children():
		child.queue_free()

	var acc := GameData.get_current_account()
	var real_equipped: Dictionary = acc.get("equipped", {})
	var real_eq_id: String = str(real_equipped.get(_current_category, "none"))
	var prev_eq_id: String = str(_preview_equipped.get(_current_category, real_eq_id))

	for item in GameData.CATALOG.get(_current_category, []):
		var item_id: String = str(item["id"])
		var owned := GameData.is_item_owned(acc, item_id)
		var is_real_eq := (real_eq_id == item_id)
		var is_previewing := (prev_eq_id == item_id and _selected_category == _current_category and _selected_item_id == item_id)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 68)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.expand_icon = true
		if not str(item["tex"]).is_empty():
			btn.icon = load(item["tex"])

		var status_txt := ""
		if is_real_eq:
			status_txt = "✔ 已裝備"
		elif owned:
			status_txt = "已擁有（點擊預覽）"
		else:
			status_txt = "💰 %d（點擊試穿）" % int(item["price"])

		var prefix := "👀 " if is_previewing else ""
		btn.text = "%s%s\n%s" % [prefix, str(item["name"]), status_txt]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_on_item_preview_clicked.bind(_current_category, item_id))
		item_grid.add_child(btn)


func _on_item_preview_clicked(category: String, item_id: String) -> void:
	AudioManager.play_sfx("click")
	_selected_category = category
	_selected_item_id = item_id
	_preview_equipped[category] = item_id
	player_sleigh.apply_equipped(_preview_equipped)
	_refresh_items()
	_refresh_action_bar()


func _refresh_action_bar() -> void:
	var acc := GameData.get_current_account()
	var real_equipped: Dictionary = acc.get("equipped", {})

	if _selected_category.is_empty() or _selected_item_id.is_empty():
		toast_label.text = "點右側物品可先試穿預覽，再按購買或換裝！"
		action_btn.text = "請選擇右側物品"
		action_btn.disabled = true
		return

	var item := GameData.get_catalog_item(_selected_category, _selected_item_id)
	if item.is_empty():
		return

	var owned := GameData.is_item_owned(acc, _selected_item_id)
	var is_real_eq := (str(real_equipped.get(_selected_category, "none")) == _selected_item_id)
	var item_name: String = str(item["name"])
	var price: int = int(item["price"])
	var coins: int = int(acc.get("coins", 0))

	if is_real_eq:
		toast_label.text = "預覽中：%s（已裝備在身上）" % item_name
		action_btn.text = "✔ 目前裝備中"
		action_btn.disabled = true
	elif owned:
		toast_label.text = "預覽中：%s（已擁有，按下方換裝）" % item_name
		action_btn.text = "✨ 換上「%s」" % item_name
		action_btn.disabled = false
	else:
		toast_label.text = "試穿預覽：%s（售價 💰 %d）" % [item_name, price]
		if coins >= price:
			action_btn.text = "💰 購買並換上（%d 幣）" % price
			action_btn.disabled = false
		else:
			action_btn.text = "金幣不足（還差 %d 幣）" % (price - coins)
			action_btn.disabled = true


func _on_action_btn_pressed() -> void:
	if _selected_category.is_empty() or _selected_item_id.is_empty():
		return
	var acc := GameData.get_current_account()
	var was_owned := GameData.is_item_owned(acc, _selected_item_id)
	var res := GameData.buy_or_equip(_selected_category, _selected_item_id)
	if res.get("ok", false):
		AudioManager.play_sfx("click" if was_owned else "buy")
		# 購買或換裝成功後同步預覽狀態中的此分類
		_preview_equipped[_selected_category] = _selected_item_id
	else:
		AudioManager.play_sfx("click", 0.0, -4.0)
	toast_label.text = str(res.get("msg", ""))
	_refresh_all()


func _on_reset_preview() -> void:
	AudioManager.play_sfx("click")
	_preview_equipped = GameData.get_current_account().get("equipped", {}).duplicate(true)
	_selected_category = ""
	_selected_item_id = ""
	player_sleigh.apply_equipped(_preview_equipped)
	_refresh_all()


func _on_open_rename() -> void:
	AudioManager.play_sfx("click")
	var acc := GameData.get_current_account()
	rename_input.text = str(acc.get("name", ""))
	rename_dialog.visible = true
	rename_input.grab_focus()


func _on_confirm_rename() -> void:
	AudioManager.play_sfx("click")
	GameData.rename_current_account(rename_input.text)
	rename_dialog.visible = false
	toast_label.text = "已更新暱稱！"
	_refresh_all()

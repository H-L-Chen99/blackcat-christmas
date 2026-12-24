extends Control

const ACCOUNTS_PER_PAGE := 12

@onready var account_grid: GridContainer = $Margin/VBox/GridPanel/AccountGrid
@onready var prev_btn: Button = $Margin/VBox/FooterPanel/Footer/PrevBtn
@onready var next_btn: Button = $Margin/VBox/FooterPanel/Footer/NextBtn
@onready var page_label: Label = $Margin/VBox/FooterPanel/Footer/PageLabel
@onready var status_label: Label = $Margin/VBox/FooterPanel/Footer/StatusLabel
@onready var add_account_btn: Button = $Margin/VBox/FooterPanel/Footer/AddAccountBtn
@onready var leaderboard_btn: Button = $Margin/VBox/Header/LeaderboardBtn
@onready var volume_btn: Button = $Margin/VBox/Header/VolumeBtn

@onready var add_dialog: PanelContainer = $AddDialog
@onready var name_input: LineEdit = $AddDialog/VBox/NameInput
@onready var cancel_add_btn: Button = $AddDialog/VBox/Btns/CancelAddBtn
@onready var confirm_add_btn: Button = $AddDialog/VBox/Btns/ConfirmAddBtn

var _current_page: int = 0


func _ready() -> void:
	prev_btn.pressed.connect(_on_prev_page)
	next_btn.pressed.connect(_on_next_page)
	add_account_btn.pressed.connect(_on_open_add_dialog)
	leaderboard_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/leaderboard.tscn")
	)
	volume_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		AudioManager.open_volume_dialog()
	)

	cancel_add_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		add_dialog.visible = false
	)
	confirm_add_btn.pressed.connect(_on_confirm_add)
	name_input.text_submitted.connect(func(_t): _on_confirm_add())

	GameData.data_updated.connect(_refresh_grid)
	GameData.cloud_status_changed.connect(func(txt: String): status_label.text = txt)

	if GameData.gas_url.is_empty():
		status_label.text = "本機存檔模式"
	else:
		status_label.text = "☁️ 已連接雲端資料庫"

	AudioManager.play_bgm("bgm_menu", 1.0)
	_refresh_grid()


func _get_total_pages() -> int:
	return max(1, int(ceil(float(GameData.accounts.size()) / float(ACCOUNTS_PER_PAGE))))


func _refresh_grid() -> void:
	for child in account_grid.get_children():
		child.queue_free()

	var total_pages := _get_total_pages()
	_current_page = clampi(_current_page, 0, total_pages - 1)

	var start_idx := _current_page * ACCOUNTS_PER_PAGE
	var end_idx := mini(start_idx + ACCOUNTS_PER_PAGE, GameData.accounts.size())

	for i in range(start_idx, end_idx):
		var acc: Dictionary = GameData.accounts[i]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var id_str: String = str(acc.get("id", "00"))
		var acc_name: String = str(acc.get("name", "玩家 " + id_str))
		var coins: int = int(acc.get("coins", 0))
		var best: int = int(acc.get("best_score", 0))
		btn.text = "[%s] %s\n💰 %d   🏆 %d" % [id_str, acc_name, coins, best]
		btn.pressed.connect(_on_account_selected.bind(id_str))
		account_grid.add_child(btn)

	# 補齊空格讓版面整齊
	for _k in range(end_idx - start_idx, ACCOUNTS_PER_PAGE):
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		account_grid.add_child(spacer)

	page_label.text = "第 %d / %d 頁" % [_current_page + 1, total_pages]
	prev_btn.disabled = (_current_page <= 0)
	next_btn.disabled = (_current_page >= total_pages - 1)


func _on_prev_page() -> void:
	AudioManager.play_sfx("click")
	_current_page = max(0, _current_page - 1)
	_refresh_grid()


func _on_next_page() -> void:
	AudioManager.play_sfx("click")
	_current_page = min(_get_total_pages() - 1, _current_page + 1)
	_refresh_grid()


func _on_account_selected(account_id: String) -> void:
	AudioManager.play_sfx("click")
	GameData.select_account(account_id)
	get_tree().change_scene_to_file("res://scenes/dressup.tscn")


func _on_open_add_dialog() -> void:
	AudioManager.play_sfx("click")
	name_input.text = ""
	add_dialog.visible = true
	name_input.grab_focus()


func _on_confirm_add() -> void:
	AudioManager.play_sfx("buy")
	var new_acc := GameData.add_account(name_input.text)
	add_dialog.visible = false
	GameData.select_account(str(new_acc["id"]))
	get_tree().change_scene_to_file("res://scenes/dressup.tscn")

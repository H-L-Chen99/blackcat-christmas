extends Control

@onready var rank_list: VBoxContainer = $Margin/VBox/ListPanel/Scroll/RankList
@onready var refresh_btn: Button = $Margin/VBox/Header/RefreshBtn
@onready var play_again_btn: Button = $Margin/VBox/Footer/PlayAgainBtn
@onready var dressup_btn: Button = $Margin/VBox/Footer/DressUpBtn
@onready var login_btn: Button = $Margin/VBox/Footer/LoginBtn


func _ready() -> void:
	refresh_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameData.sync_from_cloud()
	)
	play_again_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	)
	dressup_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/dressup.tscn")
	)
	login_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/login.tscn")
	)

	GameData.data_updated.connect(_refresh_ranks)
	AudioManager.play_bgm("bgm_menu", 1.0)
	_refresh_ranks()


func _refresh_ranks() -> void:
	for child in rank_list.get_children():
		child.queue_free()

	var ranked := GameData.get_ranked_accounts()
	var current_id := GameData.current_account_id

	for i in range(ranked.size()):
		var acc: Dictionary = ranked[i]
		var rank_num := i + 1
		var medal := "  #%d" % rank_num
		if rank_num == 1:
			medal = "🥇 第 1 名"
		elif rank_num == 2:
			medal = "🥈 第 2 名"
		elif rank_num == 3:
			medal = "🥉 第 3 名"

		var row := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		row.add_child(hbox)

		var lbl_rank := Label.new()
		lbl_rank.custom_minimum_size = Vector2(115, 0)
		lbl_rank.text = medal
		lbl_rank.add_theme_font_size_override("font_size", 18 if rank_num <= 3 else 16)
		if rank_num == 1:
			lbl_rank.add_theme_color_override("font_color", Color(1, 0.88, 0.35, 1))
		hbox.add_child(lbl_rank)

		var acc_id: String = str(acc.get("id", "00"))
		var acc_name: String = str(acc.get("name", "玩家"))
		var lbl_name := Label.new()
		lbl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_name.text = "[%s] %s%s" % [acc_id, acc_name, "  ◀ 目前登入" if acc_id == current_id else ""]
		lbl_name.add_theme_font_size_override("font_size", 17)
		if acc_id == current_id:
			lbl_name.add_theme_color_override("font_color", Color(0.6, 0.96, 1, 1))
		hbox.add_child(lbl_name)

		var lbl_best := Label.new()
		lbl_best.custom_minimum_size = Vector2(170, 0)
		lbl_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl_best.text = "🏆 最高：%d 幣" % int(acc.get("best_score", 0))
		lbl_best.add_theme_color_override("font_color", Color(1, 0.92, 0.45, 1))
		lbl_best.add_theme_font_size_override("font_size", 17)
		hbox.add_child(lbl_best)

		var lbl_wallet := Label.new()
		lbl_wallet.custom_minimum_size = Vector2(150, 0)
		lbl_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl_wallet.text = "💰 錢包：%d" % int(acc.get("coins", 0))
		lbl_wallet.add_theme_color_override("font_color", Color(0.85, 0.92, 1, 0.9))
		hbox.add_child(lbl_wallet)

		rank_list.add_child(row)

	# 最下方獨立顯示「管理員分數」（999 不計入正式名次）
	var admin_acc := GameData.get_account("999")
	if not admin_acc.is_empty() and str(admin_acc.get("id", "")) == "999":
		var sep := HSeparator.new()
		rank_list.add_child(sep)

		var sec_lbl := Label.new()
		sec_lbl.text = "👑 管理員分數（不計入正式名次）"
		sec_lbl.add_theme_font_size_override("font_size", 15)
		sec_lbl.add_theme_color_override("font_color", Color(0.85, 0.78, 1.0, 0.95))
		rank_list.add_child(sec_lbl)

		var admin_row := PanelContainer.new()
		var ahbox := HBoxContainer.new()
		ahbox.add_theme_constant_override("separation", 14)
		admin_row.add_child(ahbox)

		var lbl_tag := Label.new()
		lbl_tag.custom_minimum_size = Vector2(115, 0)
		lbl_tag.text = "👑 管理員"
		lbl_tag.add_theme_font_size_override("font_size", 17)
		lbl_tag.add_theme_color_override("font_color", Color(0.95, 0.78, 1.0, 1))
		ahbox.add_child(lbl_tag)

		var lbl_aname := Label.new()
		lbl_aname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_aname.text = "[999] %s%s" % [str(admin_acc.get("name", "管理員")), "  ◀ 目前登入" if current_id == "999" else ""]
		lbl_aname.add_theme_font_size_override("font_size", 17)
		if current_id == "999":
			lbl_aname.add_theme_color_override("font_color", Color(0.6, 0.96, 1, 1))
		ahbox.add_child(lbl_aname)

		var lbl_abest := Label.new()
		lbl_abest.custom_minimum_size = Vector2(170, 0)
		lbl_abest.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl_abest.text = "🏆 最高：%d 幣" % int(admin_acc.get("best_score", 0))
		lbl_abest.add_theme_color_override("font_color", Color(1, 0.92, 0.45, 1))
		lbl_abest.add_theme_font_size_override("font_size", 17)
		ahbox.add_child(lbl_abest)

		var lbl_awallet := Label.new()
		lbl_awallet.custom_minimum_size = Vector2(150, 0)
		lbl_awallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl_awallet.text = "💰 錢包：%d" % int(admin_acc.get("coins", 0))
		lbl_awallet.add_theme_color_override("font_color", Color(0.85, 0.92, 1, 0.9))
		ahbox.add_child(lbl_awallet)

		rank_list.add_child(admin_row)

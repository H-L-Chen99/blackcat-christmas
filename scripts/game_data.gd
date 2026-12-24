extends Node

# ==============================================================================
# Google Sheets (Apps Script Web App) 設定
# 部署完 google_apps_script/Code.gs 後，將「網頁應用程式網址」貼在這裡即可雲端同步！
# 若留空，遊戲會自動使用本機/瀏覽器 IndexedDB 存檔，可立即離線遊玩測試。
# ==============================================================================
const DEFAULT_GAS_URL := "https://script.google.com/macros/s/AKfycby39Ob_74PVJ4qsTdhXzHFL0QgllF6sOuyVBD8xnwgE2VQJQNuWlJ4GtbJ5r5IHRU13/exec"
const SAVE_PATH := "user://blackcat_christmas_save.json"
const INITIAL_COINS := 10000
const BUILTIN_ACCOUNT_COUNT := 12
const BUILTIN_NAMES := [
	"蟹肉包",
	"西瓜",
	"滷蛋的室友",
	"R",
	"長榮大學-J",
	"薯條加大",
	"嫂子",
	"C寶",
	"阿龍 ㄉㄨㄚˋ欸",
	"木2.0",
	"ban我啊",
	"可愛の黑貓貓",
]

signal data_updated
signal cloud_status_changed(status_text: String)

var gas_url: String = DEFAULT_GAS_URL
var accounts: Array = []          # Array of Dictionary
var leaderboard: Array = []       # Array of Dictionary {account_id, account_name, score, timestamp, equipped}
var current_account_id: String = "00"
var last_run_score: int = 0
var last_run_is_record: bool = false

var _http_get: HTTPRequest
var _http_post: HTTPRequest
var _is_syncing: bool = false

# 商店與換裝型錄
const CATALOG := {
	"sleigh_color": [
		{"id": "sleigh_red", "name": "經典聖誕紅", "price": 0, "tex": "res://assets/sleighs/sleigh_red.png"},
		{"id": "sleigh_blue", "name": "冰晶雪藍", "price": 1500, "tex": "res://assets/sleighs/sleigh_blue.png"},
		{"id": "sleigh_green", "name": "森林松綠", "price": 1500, "tex": "res://assets/sleighs/sleigh_green.png"},
		{"id": "sleigh_pink", "name": "莓果粉紅", "price": 2000, "tex": "res://assets/sleighs/sleigh_pink.png"},
		{"id": "sleigh_purple", "name": "星空魅紫", "price": 2500, "tex": "res://assets/sleighs/sleigh_purple.png"},
		{"id": "sleigh_white", "name": "冰雪純白", "price": 3000, "tex": "res://assets/sleighs/sleigh_white.png"},
		{"id": "sleigh_gold", "name": "土豪純金", "price": 5000, "tex": "res://assets/sleighs/sleigh_gold.png"},
	],
	"sleigh_rear": [
		{"id": "none", "name": "無尾裝", "price": 0, "tex": ""},
		{"id": "deco_spoiler_red", "name": "跑車大尾翼", "price": 2000, "tex": "res://assets/accessories/deco_spoiler_red.png"},
		{"id": "deco_spoiler_gold", "name": "黃金 GT 尾翼", "price": 4500, "tex": "res://assets/accessories/deco_spoiler_gold.png"},
		{"id": "deco_rocket", "name": "噴射火箭渦輪", "price": 3500, "tex": "res://assets/accessories/deco_rocket.png"},
		{"id": "deco_gift_sack", "name": "聖誕禮物袋", "price": 1200, "tex": "res://assets/accessories/deco_gift_sack.png"},
	],
	"sleigh_front": [
		{"id": "none", "name": "無前飾", "price": 0, "tex": ""},
		{"id": "deco_holly_lantern", "name": "冬青葉提燈", "price": 1000, "tex": "res://assets/accessories/deco_holly_lantern.png"},
		{"id": "deco_reindeer_hood", "name": "金麋鹿車頭徽章", "price": 2800, "tex": "res://assets/accessories/deco_reindeer_hood.png"},
		{"id": "deco_lights", "name": "七彩聖誕燈串", "price": 1800, "tex": "res://assets/accessories/deco_lights.png"},
		{"id": "deco_underglow", "name": "車底霓虹燈", "price": 3200, "tex": "res://assets/accessories/deco_underglow.png"},
	],
	"hat": [
		{"id": "none", "name": "不戴帽子", "price": 0, "tex": ""},
		{"id": "hat_santa", "name": "聖誕帽", "price": 800, "tex": "res://assets/accessories/hat_santa.png"},
		{"id": "hat_beanie", "name": "保暖毛帽", "price": 1000, "tex": "res://assets/accessories/hat_beanie.png"},
		{"id": "hat_antlers", "name": "麋鹿角髮箍", "price": 1200, "tex": "res://assets/accessories/hat_antlers.png"},
		{"id": "hat_crown", "name": "黃金皇冠", "price": 4000, "tex": "res://assets/accessories/hat_crown.png"},
	],
	"neck": [
		{"id": "none", "name": "無配件", "price": 0, "tex": ""},
		{"id": "neck_scarf_red", "name": "聖誕紅圍巾", "price": 900, "tex": "res://assets/accessories/neck_scarf_red.png"},
		{"id": "neck_bell_collar", "name": "金鈴鐺項圈", "price": 1100, "tex": "res://assets/accessories/neck_bell_collar.png"},
		{"id": "face_sunglasses", "name": "酷炫墨鏡", "price": 1800, "tex": "res://assets/accessories/face_sunglasses.png"},
		{"id": "neck_gold_chain", "name": "土豪金項鍊", "price": 3500, "tex": "res://assets/accessories/neck_gold_chain.png"},
	],
	"companion": [
		{"id": "none", "name": "無夥伴", "price": 0, "tex": ""},
		{"id": "cat_orange", "name": "橘貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_orange.png"},
		{"id": "cat_tabby", "name": "虎斑貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_tabby.png"},
		{"id": "cat_orange_white", "name": "橘白貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_orange_white.png"},
		{"id": "cat_black", "name": "小黑貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_black.png"},
		{"id": "cat_calico", "name": "三花貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_calico.png"},
		{"id": "cat_tortie", "name": "玳瑁貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_tortie.png"},
		{"id": "cat_tuxedo", "name": "賓士貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_tuxedo.png"},
		{"id": "cat_cow", "name": "乳牛貓夥伴", "price": 1800, "tex": "res://assets/companions/cat_cow.png"},
	],
}

const CATEGORY_LABELS := {
	"sleigh_color": "雪橇色",
	"sleigh_rear": "尾翼/後裝",
	"sleigh_front": "前飾/燈效",
	"hat": "頭飾",
	"neck": "臉/脖飾",
	"companion": "夥伴貓",
}


func _ready() -> void:
	_http_get = HTTPRequest.new()
	add_child(_http_get)
	_http_get.request_completed.connect(_on_get_completed)

	_http_post = HTTPRequest.new()
	add_child(_http_post)
	_http_post.request_completed.connect(_on_post_completed)

	load_local()
	_ensure_builtin_accounts()
	save_local()

	if not gas_url.is_empty():
		sync_from_cloud()


func _make_default_account(idx: int, custom_name: String = "") -> Dictionary:
	var id_str: String = "%02d" % idx
	var default_label: String = str(BUILTIN_NAMES[idx]) if (idx >= 0 and idx < BUILTIN_NAMES.size()) else ("玩家 %s" % id_str)
	var display_name: String = custom_name if not custom_name.is_empty() else default_label
	return {
		"id": id_str,
		"name": display_name,
		"coins": INITIAL_COINS,
		"best_score": 0,
		"owned": ["sleigh_red", "none"],
		"equipped": {
			"sleigh_color": "sleigh_red",
			"sleigh_rear": "none",
			"sleigh_front": "none",
			"hat": "none",
			"neck": "none",
			"companion": "none",
		}
	}


func _ensure_builtin_accounts(sync_renamed_to_cloud: bool = false) -> void:
	var existing_ids := {}
	for acc in accounts:
		var id_str := str(acc.get("id", ""))
		existing_ids[id_str] = true
		if id_str == "999":
			if str(acc.get("name", "")) == "測試帳號 999" or str(acc.get("name", "")).is_empty():
				acc["name"] = "管理員"
				if sync_renamed_to_cloud:
					push_account_to_cloud(acc)
			continue
		# 自動將舊版佔位名稱「玩家 00」~「玩家 11」升級為聚會名單
		var idx := int(id_str)
		if idx >= 0 and idx < BUILTIN_NAMES.size():
			var cur_name := str(acc.get("name", ""))
			if cur_name == ("玩家 %02d" % idx) or cur_name.is_empty():
				acc["name"] = BUILTIN_NAMES[idx]
				if sync_renamed_to_cloud:
					push_account_to_cloud(acc)
	for i in range(BUILTIN_ACCOUNT_COUNT):
		var id_str := "%02d" % i
		if not existing_ids.has(id_str):
			accounts.append(_make_default_account(i))
	if not existing_ids.has("999"):
		var test_acc := _make_default_account(999, "管理員")
		test_acc["coins"] = 99999
		accounts.append(test_acc)
	accounts.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))


func get_account(account_id: String) -> Dictionary:
	for acc in accounts:
		if str(acc.get("id", "")) == account_id:
			return acc
	if accounts.size() > 0:
		return accounts[0]
	return _make_default_account(0)


func get_current_account() -> Dictionary:
	return get_account(current_account_id)


func select_account(account_id: String) -> void:
	current_account_id = account_id
	data_updated.emit()


func add_account(custom_name: String = "") -> Dictionary:
	var max_num := -1
	for acc in accounts:
		var id_str := str(acc.get("id", "0"))
		if id_str == "999":
			continue
		var n := int(id_str)
		if n > max_num:
			max_num = n
	var next_num := max_num + 1
	var new_acc := _make_default_account(next_num, custom_name.strip_edges())
	accounts.append(new_acc)
	accounts.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	save_local()
	push_account_to_cloud(new_acc)
	data_updated.emit()
	return new_acc


func rename_current_account(new_name: String) -> void:
	var trimmed := new_name.strip_edges()
	if trimmed.is_empty():
		return
	var acc := get_current_account()
	acc["name"] = trimmed.substr(0, 14)
	save_local()
	push_account_to_cloud(acc)
	data_updated.emit()


func is_item_owned(account: Dictionary, item_id: String) -> bool:
	if item_id == "none" or item_id == "sleigh_red":
		return true
	var owned: Array = account.get("owned", [])
	return owned.has(item_id)


func get_catalog_item(category: String, item_id: String) -> Dictionary:
	for item in CATALOG.get(category, []):
		if item["id"] == item_id:
			return item
	return {}


func buy_or_equip(category: String, item_id: String) -> Dictionary:
	var acc := get_current_account()
	var item := get_catalog_item(category, item_id)
	if item.is_empty():
		return {"ok": false, "msg": "找不到該商品"}

	var owned: Array = acc.get("owned", [])
	var equipped: Dictionary = acc.get("equipped", {})

	if is_item_owned(acc, item_id):
		equipped[category] = item_id
		acc["equipped"] = equipped
		save_local()
		push_account_to_cloud(acc)
		data_updated.emit()
		return {"ok": true, "msg": "已裝備：%s" % item["name"]}

	var price: int = int(item["price"])
	var coins: int = int(acc.get("coins", 0))
	if coins < price:
		return {"ok": false, "msg": "金幣不足！（需要 %d，目前 %d）" % [price, coins]}

	acc["coins"] = coins - price
	owned.append(item_id)
	acc["owned"] = owned
	equipped[category] = item_id
	acc["equipped"] = equipped
	save_local()
	push_account_to_cloud(acc)
	data_updated.emit()
	return {"ok": true, "msg": "購買並裝備成功：%s！" % item["name"]}


func record_run_result(earned_coins: int) -> void:
	var acc := get_current_account()
	last_run_score = earned_coins
	acc["coins"] = int(acc.get("coins", 0)) + earned_coins

	var prev_best: int = int(acc.get("best_score", 0))
	if earned_coins > prev_best:
		acc["best_score"] = earned_coins
		last_run_is_record = true
	else:
		last_run_is_record = false

	var entry := {
		"account_id": acc["id"],
		"account_name": acc["name"],
		"score": earned_coins,
		"timestamp": Time.get_datetime_string_from_system(),
		"equipped": acc["equipped"].duplicate(true),
	}
	# 測試帳號 999 不計入正式聚會排行榜
	if str(acc.get("id", "")) != "999":
		leaderboard.append(entry)
		leaderboard.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
		if leaderboard.size() > 100:
			leaderboard.resize(100)
		push_score_to_cloud(entry)

	save_local()
	push_account_to_cloud(acc)
	data_updated.emit()


func get_ranked_accounts() -> Array:
	var list: Array = []
	for acc in accounts:
		if str(acc.get("id", "")) == "999":
			continue
		list.append(acc.duplicate(true))
	list.sort_custom(func(a, b):
		var sb := int(b.get("best_score", 0))
		var sa := int(a.get("best_score", 0))
		if sa != sb:
			return sa > sb
		return int(a.get("coins", 0)) > int(b.get("coins", 0))
	)
	return list


# ==============================================================================
# 本機存檔 (Desktop user:// 或 Web IndexedDB)
# ==============================================================================
func save_local() -> void:
	var payload := {
		"gas_url": gas_url,
		"accounts": accounts,
		"leaderboard": leaderboard,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func load_local() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		if parsed.has("gas_url") and not str(parsed["gas_url"]).is_empty():
			gas_url = str(parsed["gas_url"])
		if parsed.has("accounts") and typeof(parsed["accounts"]) == TYPE_ARRAY:
			accounts = parsed["accounts"]
		if parsed.has("leaderboard") and typeof(parsed["leaderboard"]) == TYPE_ARRAY:
			leaderboard = parsed["leaderboard"]


# ==============================================================================
# Google Sheets (Apps Script) 雲端同步
# ==============================================================================
func set_gas_url(url: String) -> void:
	gas_url = url.strip_edges()
	save_local()
	if not gas_url.is_empty():
		sync_from_cloud()
	else:
		cloud_status_changed.emit("離線本機模式")


func sync_from_cloud() -> void:
	if gas_url.is_empty():
		cloud_status_changed.emit("離線本機模式（可點右上角設定 Google Sheets）")
		return
	if _is_syncing:
		return
	_is_syncing = true
	cloud_status_changed.emit("☁️ 同步 Google Sheets 中...")
	var sep := "&" if gas_url.contains("?") else "?"
	var url := gas_url + sep + "action=get_all"
	var err := _http_get.request(url)
	if err != OK:
		_is_syncing = false
		cloud_status_changed.emit("⚠️ 雲端連線失敗（改用本機資料）")


func _on_get_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_syncing = false
	if response_code != 200:
		cloud_status_changed.emit("⚠️ Google Sheets 回應錯誤 (%d)" % response_code)
		return
	var txt := body.get_string_from_utf8()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.get("ok", false):
		cloud_status_changed.emit("⚠️ 試算表資料格式不符")
		return

	if parsed.has("accounts") and typeof(parsed["accounts"]) == TYPE_ARRAY and parsed["accounts"].size() > 0:
		accounts = parsed["accounts"]
		_ensure_builtin_accounts(true)
	if parsed.has("leaderboard") and typeof(parsed["leaderboard"]) == TYPE_ARRAY:
		leaderboard = parsed["leaderboard"]

	save_local()
	cloud_status_changed.emit("✅ 已同步 Google Sheets（%d 個帳號）" % accounts.size())
	data_updated.emit()


func push_account_to_cloud(acc: Dictionary) -> void:
	if gas_url.is_empty():
		return
	var payload := {
		"action": "upsert_account",
		"account": acc,
	}
	# 使用 text/plain 避免瀏覽器 CORS Preflight (OPTIONS) 被 Apps Script 擋下
	var headers := PackedStringArray(["Content-Type: text/plain;charset=utf-8"])
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(_r, code, _h, _b):
		if code == 200:
			cloud_status_changed.emit("✅ 已儲存至 Google Sheets")
		req.queue_free()
	)
	req.request(gas_url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))


func push_score_to_cloud(entry: Dictionary) -> void:
	if gas_url.is_empty():
		return
	var payload := {
		"action": "add_score",
		"entry": entry,
	}
	var headers := PackedStringArray(["Content-Type: text/plain;charset=utf-8"])
	# 獨立建立一次性 HTTPRequest 避免與 account POST 撞車
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(_r, _c, _h, _b): req.queue_free())
	req.request(gas_url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))


func _on_post_completed(_result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if response_code == 200:
		cloud_status_changed.emit("✅ 已儲存至 Google Sheets")

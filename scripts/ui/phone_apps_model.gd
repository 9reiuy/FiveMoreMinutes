class_name PhoneAppsModel
extends RefCounted

## Presentation reads the live profile; bedroom remains the sole purchase authority.
signal profile_changed
signal story_effect_requested(effect: StringName)
const CONFIG := preload("res://resources/demo_config.tres")
const FORMAT := preload("res://scripts/ui/display_format.gd")
const TEXT := preload("res://scripts/data/text_content.gd")
const CHAT_TEXT_LIMIT := 280
const CHAT_CONTACTS := {"mother": "妈妈", "work_lead": "部门主管"}
var chat_owner := "p1"
var profile: Dictionary = {}
var bedroom_phone: Control
var clock_provider: Callable

func configure(state: Dictionary, phone: Control = null, clock: Callable = Callable()) -> void:
	profile = state
	bedroom_phone = phone
	clock_provider = clock
	if chat_owner == "p1":
		sync_mother_messages(profile)

# Keep the story's delivery records in place: hunger events, vibration and old
# saves identify them by id. The conversation keeps the read state and replies.
static func is_mother_message(message: Dictionary) -> bool:
	var id := str(message.get("id", ""))
	return id.begins_with("mother_") or id.begins_with("mom_") or str(message.get("category", "")) in ["妈妈", "生活"]

static func _source_id(message: Dictionary) -> String:
	var id := str(message.get("id", ""))
	if id.begins_with("mother_") or id.begins_with("mom_"):
		return id
	var body := str(message.get("text", ""))
	for template in TEXT.get_phone_message_templates():
		if is_mother_message(template) and str(template.get("text", "")) == body:
			return str(template.id)
	return id if not id.is_empty() else "%d:%s" % [int(message.get("received_day_id", 0)), body]

static func _store_history(state: Dictionary, owner: String, contact_id: String, history: Array) -> void:
	var conversations: Dictionary = state.get("phone_conversations", {})
	var contacts: Dictionary = conversations.get(owner, {})
	contacts[contact_id] = history
	conversations[owner] = contacts
	state.phone_conversations = conversations

static func sync_mother_messages(state: Dictionary) -> void:
	var history: Array = state.get("phone_conversations", {}).get("p1", {}).get("mother", [])
	var delivered := {}
	for item: Dictionary in history:
		if item.has("source_id"):
			delivered[item.source_id] = item
	var received := false
	for message in state.get("online_messages", []):
		if not message is Dictionary or not is_mother_message(message):
			continue
		var source_id := _source_id(message)
		if not delivered.has(source_id):
			var day := int(message.get("received_day_id", 0))
			var item := {"text": str(message.get("text", "")), "outgoing": false,
					"source_id": source_id, "day": day, "sequence": int(message.get("message_sequence", 0)),
					"time": str(message.get("time", "第%d天" % (day + 1))), "is_read": false}
			history.append(item)
			delivered[source_id] = item
			received = true
		var entry: Dictionary = delivered[source_id]
		entry.is_read = bool(entry.is_read) or bool(message.get("is_read", false))
		message.is_read = entry.is_read
	if received:
		history.sort_custom(func(a: Dictionary, b: Dictionary):
			return a.day < b.day if a.day != b.day else a.sequence < b.sequence)
		_store_history(state, "p1", "mother", history)

func get_chat_history(contact_id: String) -> Array:
	return profile.get("phone_conversations", {}).get(chat_owner, {}).get(contact_id, [])

func get_chat_contacts() -> Array[Dictionary]:
	var contacts: Array[Dictionary] = []
	for contact_id: String in CHAT_CONTACTS:
		var history := get_chat_history(contact_id)
		var last: Dictionary = history.back() if not history.is_empty() else {}
		contacts.append({"id": contact_id, "name": CHAT_CONTACTS[contact_id],
				"preview": last.get("text", ""), "time": last.get("time", ""),
				"unread_count": _count_unread(history)})
	return contacts

static func _count_unread(history: Array) -> int:
	var count := 0
	for item: Dictionary in history:
		if not bool(item.get("outgoing", false)) and not bool(item.get("is_read", false)):
			count += 1
	return count

func get_chat_unread_count() -> int:
	var total := 0
	for contact_id: String in CHAT_CONTACTS:
		total += _count_unread(get_chat_history(contact_id))
	return total

func mark_chat_read(contact_id: String) -> void:
	var history := get_chat_history(contact_id)
	if _count_unread(history) == 0:
		return
	for item: Dictionary in history:
		if not bool(item.outgoing):
			item.is_read = true
	if chat_owner == "p1" and contact_id == "mother":
		sync_mother_messages(profile)
	profile_changed.emit()

func send_chat_message(contact_id: String, text: String) -> bool:
	var body := text.strip_edges()
	if not CHAT_CONTACTS.has(contact_id) or body.replace("　", " ").strip_edges().is_empty() or body.length() > CHAT_TEXT_LIMIT:
		return false
	var history := get_chat_history(contact_id)
	var day := int(profile.get("calendar_day_id", 0))
	var sequence := int(profile.get("online_message_sequence_next", 1))
	if not history.is_empty():
		sequence = maxi(sequence, int(history.back().sequence) + 1)
	var timestamp := str(get_status().time)
	if timestamp == "--:--":
		timestamp = "第%d天" % (day + 1)
	history.append({"text": body, "outgoing": true, "day": day, "sequence": sequence, "time": timestamp})
	profile.online_message_sequence_next = sequence + 1
	_store_history(profile, chat_owner, contact_id, history)
	profile_changed.emit()
	return true

func get_messages() -> Array:
	var result: Array = []
	for message in profile.get("online_messages", []):
		if message is Dictionary and not is_mother_message(message):
			result.append(message)
	result.sort_custom(func(a: Dictionary, b: Dictionary):
		var a_day := int(a.get("received_day_id", 0))
		var b_day := int(b.get("received_day_id", 0))
		return a_day > b_day if a_day != b_day else int(a.get("message_sequence", 0)) > int(b.get("message_sequence", 0)))
	return result

func get_unread_count() -> int:
	var count := 0
	for message in get_messages():
		if not bool(message.get("is_read", false)):
			count += 1
	return count

func open_messages() -> void:
	if is_instance_valid(bedroom_phone):
		bedroom_phone.call("_mark_online_messages_read")
		profile_changed.emit()
		return
	var changed := false
	for message in get_messages():
		# This existing story message deliberately remains unread until removed.
		if str(message.get("id", "")) == "day5_northern_times" and not bool(message.get("is_read", false)):
			continue
		changed = changed or not bool(message.get("is_read", false))
		message.is_read = true
		if str(message.get("id", "")) == "quicklink_news_debt_1993":
			profile.quicklink_news_read = true
	if changed:
		profile_changed.emit()

func get_message_text(message: Dictionary) -> String:
	if str(message.get("id", "")) == "day5_northern_times" and bool(profile.get("day5_northern_times_deleted", false)):
		return str(TEXT.get_dialogue(&"phone_deleted_message").get("lines", [{}])[0].get("text", ""))
	return str(message.get("text", ""))

func get_message_category(message: Dictionary) -> String:
	if str(message.get("id", "")) == "day5_northern_times" and bool(profile.get("day5_northern_times_deleted", false)):
		return str(TEXT.get_dialogue(&"phone_deleted_author").get("lines", [{}])[0].get("text", ""))
	return str(message.get("category", "讯息"))

func hover_message(message: Dictionary) -> void:
	if str(message.get("id", "")) != "day5_northern_times" or bool(profile.get("day5_northern_times_deleted", false)):
		return
	if is_instance_valid(bedroom_phone):
		bedroom_phone.call("_on_message_card_hovered", message)
	else:
		message.is_read = true
		profile.day5_northern_times_deleted = true
		story_effect_requested.emit(&"phone_message_glitch")
	profile_changed.emit()

func get_products() -> Array[Dictionary]:
	return [
		{"id": &"melatonin", "title": "OHI-MED", "price": CONFIG.melatonin_price, "description": "劳保助眠剂", "status": "库存 %d/%d" % [int(profile.get("melatonin_inventory", 0)), CONFIG.melatonin_inventory_cap]},
		{"id": &"cheap_meal", "title": "廉价便当", "price": CONFIG.cheap_meal_price, "description": "简单的能量摄入", "status": "配送中" if profile.get("delivery_state", "NONE") == "DELIVERING" else "今日 %d/%d" % [int(profile.get("cheap_meal_purchases_today", 0)), CONFIG.cheap_meal_daily_purchase_limit]},
		{"id": &"sunshade", "title": "遮阳帘", "price": CONFIG.sunshade_price, "description": "屏蔽闹钟白曝光", "status": "已购买" if bool(profile.get("sunshade_purchased", false)) else "限购一次"}
	]

func can_purchase() -> bool:
	return is_instance_valid(bedroom_phone) and not bool(bedroom_phone.get_meta("chapter_read_only_shop",false))

func purchase_hint() -> String:
	return "本章暂不开放购物" if is_instance_valid(bedroom_phone) and bool(bedroom_phone.get_meta("chapter_read_only_shop",false)) else "请回卧室购买"

func purchase(index: int) -> bool:
	if not can_purchase() or index < 0 or index >= 3:
		return false
	bedroom_phone.call(["_purchase_melatonin", "_purchase_cheap_meal", "_purchase_sunshade"][index])
	profile_changed.emit()
	return true

func get_balance_text() -> String:
	return FORMAT.format_currency(int(profile.get("balance", 0)))

func get_status() -> Dictionary:
	var status := {"time": "--:--", "battery": 1.0 - clampf(float(profile.get("stress_value", CONFIG.stress_default)) / maxf(float(CONFIG.stress_max), 1.0), 0, 1)}
	if clock_provider.is_valid():
		var provided: Variant = clock_provider.call()
		if provided is Dictionary:
			status.merge(provided, true)
		elif provided is String:
			status.time = provided
	elif is_instance_valid(bedroom_phone):
		var minutes := int(bedroom_phone.bedroom_time_minutes)
		status.time = "%02d:%02d" % [posmod(floori(float(minutes) / 60.0), 24), posmod(minutes, 60)]
	return status

func get_music_info(tree: SceneTree) -> Dictionary:
	var manager := tree.root.get_node_or_null("SFXManager")
	if manager == null or not is_instance_valid(manager.music_player):
		return {"title": "暂无音乐", "available": false, "paused": true}
	var id: StringName = manager.current_music_id
	var player: AudioStreamPlayer = manager.music_player
	var titles := {&"bedroom": "卧室背景音乐", &"bedroom_short": "卧室背景音乐", &"battle": "办公楼层音乐", &"battle_short": "办公楼层音乐", &"safe": "Sweet Vermouth", &"sweet_vermouth": "Sweet Vermouth", &"sing_swing_bada_bing": "Sing Swing Bada Bing", &"battle_sing_swing": "Sing Swing Bada Bing", &"groovy_ignition": "Groovy Ignition", &"battle_groovy": "Groovy Ignition", &"elevator": "降E大调夜曲Op.9 No.2", &"nocturne": "降E大调夜曲Op.9 No.2"}
	return {"title": titles.get(id, String(id) if not id.is_empty() else "暂无音乐"), "available": not id.is_empty() and player.stream != null, "paused": player.stream_paused}

func toggle_music(tree: SceneTree) -> void:
	var manager := tree.root.get_node_or_null("SFXManager")
	if manager != null and is_instance_valid(manager.music_player) and not String(manager.current_music_id).is_empty() and manager.music_player.stream != null:
		manager.music_player.stream_paused = not manager.music_player.stream_paused

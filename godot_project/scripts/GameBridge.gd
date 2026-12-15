extends Node

signal health_checked(ok: bool, info: Dictionary)
signal state_updated(state: Dictionary, walked_paths: Dictionary)
signal narration_received(text: String)
signal system_message_received(text: String)
signal combat_line_received(text: String)
signal dice_roll_received(roll: Dictionary)
signal vfx_events_received(floating_texts: Array, action_anims: Array)
signal level_up_options_received(options: Dictionary)
signal premise_generated(data: Dictionary)
signal flee_assessed(data: Dictionary)
signal busy_changed(is_busy: bool)
signal status_changed(text: String)
signal combat_alert_received(text: String)

const SERVER_URL := "http://localhost:8787"
const CONFIG_PATH := "user://iw_settings.cfg"
const SAVES_DIR := "user://saves"
const HERO_VAULT_PATH := "user://hero_vault.json"

var game_state: Dictionary = {}
var active_entity_id: String = ""
var pending_action: String = "move"
var pending_ability_id: String = ""
var gemini_api_key: String = ""
var selected_tts_voice: String = "onyx"
var graphics_bloom: bool = true
var graphics_fog: bool = true
var graphics_shadows: bool = true
var server_online: bool = false
var is_busy: bool = false
var last_narration_spoken: String = ""

var level_up_ready_ids: Array = []
var last_level_up_options: Dictionary = {}
var last_roll: Dictionary = {}
var tactical_query_seq: int = 0
var last_action_sig: String = ""
var last_action_msec: int = 0
var suppress_dm_followup: bool = false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)
	_load_config()
	check_health()


func _load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		gemini_api_key = str(cfg.get_value("settings", "gemini_api_key", ""))
		selected_tts_voice = str(cfg.get_value("settings", "tts_voice", "onyx"))
		graphics_bloom = bool(cfg.get_value("settings", "graphics_bloom", true))
		graphics_fog = bool(cfg.get_value("settings", "graphics_fog", true))
		graphics_shadows = bool(cfg.get_value("settings", "graphics_shadows", true))
		AudioManager.set_voice_enabled(bool(cfg.get_value("settings", "voice_enabled", true)))
		AudioManager.set_music_enabled(bool(cfg.get_value("settings", "music_enabled", true)))
		AudioManager.set_volumes(
			float(cfg.get_value("settings", "music_volume", 0.70)),
			float(cfg.get_value("settings", "sfx_volume", 0.85)),
			float(cfg.get_value("settings", "voice_volume", 1.0))
		)


func save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "gemini_api_key", gemini_api_key)
	cfg.set_value("settings", "tts_voice", selected_tts_voice)
	cfg.set_value("settings", "graphics_bloom", graphics_bloom)
	cfg.set_value("settings", "graphics_fog", graphics_fog)
	cfg.set_value("settings", "graphics_shadows", graphics_shadows)
	cfg.set_value("settings", "voice_enabled", AudioManager.voice_enabled)
	cfg.set_value("settings", "music_enabled", AudioManager.music_enabled)
	cfg.set_value("settings", "music_volume", AudioManager.music_volume)
	cfg.set_value("settings", "sfx_volume", AudioManager.sfx_volume)
	cfg.set_value("settings", "voice_volume", AudioManager.voice_volume)
	cfg.save(CONFIG_PATH)


func save_gemini_api_key(key_str: String, callback: Callable = Callable()) -> void:
	gemini_api_key = key_str.strip_edges()
	save_config()
	_post_json("/api/settings", {"geminiApiKey": gemini_api_key}, func(ok: bool, _code: int, data: Dictionary) -> void:
		check_health()
		if callback.is_valid():
			callback.call(ok, data)
	)
	status_changed.emit("Saved personal Gemini API key." if not gemini_api_key.is_empty() else "Cleared personal Gemini API key.")


func check_health() -> void:
	var req := HTTPRequest.new()
	req.timeout = 5.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		var ok := (result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300)
		var info := {}
		if ok:
			var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
			if typeof(parsed) == TYPE_DICTIONARY:
				info = parsed
		server_online = ok
		health_checked.emit(ok, info)
	)
	req.request(SERVER_URL + "/api/health")


func quick_start_crypt() -> void:
	game_state = {}
	active_entity_id = ""
	pending_action = "move"
	pending_ability_id = ""
	level_up_ready_ids = []
	send_action("starter", {}, true)


func start_custom_campaign(spec: Dictionary) -> void:
	var default_attrs := {
		"might": 14, "agility": 12, "resilience": 13,
		"intellect": 10, "awareness": 12, "presence": 12,
	}
	var raw_attrs: Variant = spec.get("attributes", default_attrs)
	var attrs: Dictionary = raw_attrs if typeof(raw_attrs) == TYPE_DICTIONARY else default_attrs
	var character := {
		"name": str(spec.get("name", "Brannoc Ironvow")),
		"pronouns": "they/them",
		"archetype": str(spec.get("archetype", "vanguard")).to_lower(),
		"race": str(spec.get("race", "human")).to_lower(),
		"origin": str(spec.get("origin", "exiled_noble")).to_lower(),
		"bio": str(spec.get("bio", "")),
		"attributes": attrs,
		"appearance": {
			"armorTheme": "medieval",
			"bodyType": "average",
			"weaponStyle": "sword_shield",
			"headgear": "none",
		},
	}
	var premise := {
		"id": "godot_custom",
		"title": spec.get("title", ""),
		"theme": str(spec.get("theme", "crypt")).to_lower(),
		"text": spec.get("premise", "You stand before the breached seal of an ancient catacomb."),
		"startingLevel": int(spec.get("level", 1)),
	}
	_set_busy(true)
	status_changed.emit("Architecting realm with AI Dungeon Master...")
	_post_json("/api/new-game", {"character": character, "premisePreset": premise}, func(ok: bool, code: int, data: Dictionary) -> void:
		_set_busy(false)
		if not ok or data.is_empty():
			var err_msg: String = str(data.get("message", "Could not start AI campaign (HTTP %d)." % code))
			status_changed.emit(err_msg)
			system_message_received.emit(err_msg)
			return
		if data.has("scene"):
			game_state = data
		elif data.has("state"):
			game_state = data["state"]
		_sync_active_entity(data)
		state_updated.emit(game_state, {})
		AudioManager.play_sfx("SFX_UiClick")
		var scene_dict: Dictionary = game_state.get("scene", {})
		AudioManager.play_music_for_context(str(scene_dict.get("theme", "crypt")))
		_speak_latest_dm_log(game_state)
	)


func send_action(action_name: String, extra_params: Dictionary = {}, speak_narration: bool = true) -> void:
	var sig := action_name + "|" + JSON.stringify(extra_params)
	var now := Time.get_ticks_msec()
	if sig == last_action_sig and (now - last_action_msec) < 120:
		return
	last_action_sig = sig
	last_action_msec = now

	var payload := extra_params.duplicate(true)
	payload["action"] = action_name
	if not active_entity_id.is_empty() and not payload.has("actorId"):
		payload["actorId"] = active_entity_id
	if not game_state.is_empty() and not payload.has("state"):
		payload["state"] = game_state

	_set_busy(true)
	_post_json("/api/ue/action", payload, func(ok: bool, code: int, data: Dictionary) -> void:
		_set_busy(false)
		if not ok or data.is_empty():
			status_changed.emit("Action '%s' failed (HTTP %d)." % [action_name, code])
			return
		_apply_engine_response(data, speak_narration)
	)


func send_dm_chat(message: String, kind: String = "action") -> void:
	var clean_msg := message.strip_edges()
	if clean_msg.is_empty():
		return
	var payload := {
		"state": game_state if not game_state.is_empty() else {},
		"message": clean_msg,
		"kind": kind,
		"actorId": active_entity_id,
	}
	_set_busy(true)
	status_changed.emit("AI Dungeon Master is weaving your fate...")
	_post_json("/api/ue/chat", payload, func(ok: bool, code: int, data: Dictionary) -> void:
		_set_busy(false)
		if not ok or data.is_empty():
			status_changed.emit("AI DM request failed (HTTP %d) — check Gemini API key." % code)
			return
		_apply_engine_response(data, true)
	)


func query_tactical(cell_x: int, cell_z: int, callback: Callable) -> void:
	if game_state.is_empty():
		return
	tactical_query_seq += 1
	var my_seq := tactical_query_seq
	var payload := {
		"state": game_state,
		"actorId": active_entity_id,
		"cellX": cell_x,
		"cellZ": cell_z,
	}
	if not pending_ability_id.is_empty():
		payload["abilityId"] = pending_ability_id
	_post_json("/api/ue/tactical-query", payload, func(ok: bool, _code: int, data: Dictionary) -> void:
		if ok and my_seq == tactical_query_seq and callback.is_valid():
			callback.call(data)
	)


func request_tts(text: String) -> void:
	if not AudioManager.voice_enabled:
		return
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	if clean.length() > 420:
		clean = clean.substr(0, 420)

	var req := HTTPRequest.new()
	req.timeout = 20.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
			AudioManager.play_narrator_wav(body)
	)
	var headers := _build_headers()
	var body_str := JSON.stringify({"text": clean, "voice": selected_tts_voice})
	req.request(SERVER_URL + "/api/tts", headers, HTTPClient.METHOD_POST, body_str)


func save_to_slot(slot_idx: int) -> bool:
	if game_state.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)
	var scene: Dictionary = game_state.get("scene", {})
	var entities: Dictionary = game_state.get("entities", {})
	var leader_name := "Party"
	if entities.has(active_entity_id):
		leader_name = str(entities[active_entity_id].get("name", "Hero"))
	var payload := {
		"slot": slot_idx,
		"savedAt": Time.get_datetime_string_from_system(false, true),
		"zone": str(scene.get("name", "Realm")),
		"leader": leader_name,
		"state": game_state,
	}
	var f := FileAccess.open("%s/slot_%d.json" % [SAVES_DIR, slot_idx], FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	AudioManager.play_sfx("SFX_UiClick")
	system_message_received.emit("Saved adventure to Slot %d (%s)." % [slot_idx, str(scene.get("name", "Realm"))])
	return true


func load_from_slot(slot_idx: int) -> bool:
	var p := "%s/slot_%d.json" % [SAVES_DIR, slot_idx]
	if not FileAccess.file_exists(p):
		return false
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("state"):
		return false
	game_state = parsed["state"]
	_sync_active_entity({})
	state_updated.emit(game_state, {})
	AudioManager.play_sfx("SFX_UiClick")
	system_message_received.emit("Loaded adventure from Slot %d." % slot_idx)
	return true


func list_save_slots() -> Array:
	var out: Array = []
	for i in range(1, 6):
		var p := "%s/slot_%d.json" % [SAVES_DIR, i]
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			var parsed: Variant = JSON.parse_string(f.get_as_text()) if f else null
			if f:
				f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				out.append({
					"slot": i,
					"empty": false,
					"zone": str(parsed.get("zone", "Saved Realm")),
					"leader": str(parsed.get("leader", "Hero")),
					"savedAt": str(parsed.get("savedAt", "")),
				})
				continue
		out.append({"slot": i, "empty": true})
	return out


func request_generate_premise(current_prompt: String, style: String = "standard") -> void:
	_set_busy(true)
	var payload := {
		"theme": "premise_driven",
		"tone": "Absurd Comedy & Satire" if style == "silly" else "Premise Driven",
		"prompt": current_prompt,
		"style": style,
	}
	_post_json("/api/generate-premise", payload, func(ok: bool, _code: int, data: Dictionary) -> void:
		_set_busy(false)
		if ok and not data.is_empty():
			premise_generated.emit(data)
		else:
			status_changed.emit("Could not generate premise spark.")
	)


func load_hero_vault() -> Array:
	if not FileAccess.file_exists(HERO_VAULT_PATH):
		return []
	var f := FileAccess.open(HERO_VAULT_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_ARRAY else []


func save_hero_to_vault(hero_spec: Dictionary) -> Array:
	var vault := load_hero_vault()
	var updated: Array = []
	var new_name := str(hero_spec.get("name", "")).to_lower()
	updated.append(hero_spec.duplicate(true))
	for item in vault:
		if typeof(item) == TYPE_DICTIONARY and str(item.get("name", "")).to_lower() != new_name:
			updated.append(item)
	var f := FileAccess.open(HERO_VAULT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(updated))
		f.close()
	return updated


func delete_hero_from_vault(idx: int) -> Array:
	var vault := load_hero_vault()
	if idx >= 0 and idx < vault.size():
		vault.remove_at(idx)
	var f := FileAccess.open(HERO_VAULT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(vault))
		f.close()
	return vault


func _apply_engine_response(data: Dictionary, speak_narration: bool) -> void:
	if data.has("state") and typeof(data["state"]) == TYPE_DICTIONARY:
		game_state = data["state"]
	_sync_active_entity(data)

	if data.has("levelUpReadyIds") and typeof(data["levelUpReadyIds"]) == TYPE_ARRAY:
		level_up_ready_ids = data["levelUpReadyIds"]
	if data.has("levelUpOptions") and typeof(data["levelUpOptions"]) == TYPE_DICTIONARY:
		last_level_up_options = data["levelUpOptions"]
		level_up_options_received.emit(last_level_up_options)
	if data.has("fleeAssessment") and typeof(data["fleeAssessment"]) == TYPE_DICTIONARY:
		flee_assessed.emit(data["fleeAssessment"])

	var walked_paths: Dictionary = {}
	if data.has("walkedPaths") and typeof(data["walkedPaths"]) == TYPE_ARRAY == false and typeof(data["walkedPaths"]) == TYPE_DICTIONARY:
		walked_paths = data["walkedPaths"]

	state_updated.emit(game_state, walked_paths)

	var ftexts: Array = data.get("floatingTexts", []) if typeof(data.get("floatingTexts")) == TYPE_ARRAY else []
	var aanims: Array = data.get("actionAnims", []) if typeof(data.get("actionAnims")) == TYPE_ARRAY else []
	if not ftexts.is_empty() or not aanims.is_empty():
		vfx_events_received.emit(ftexts, aanims)

	if data.has("sfxCues") and typeof(data["sfxCues"]) == TYPE_ARRAY:
		for cue in data["sfxCues"]:
			AudioManager.play_sfx(str(cue))

	var rolls: Variant = data.get("rolls", [])
	if typeof(rolls) == TYPE_ARRAY and not rolls.is_empty():
		last_roll = rolls[-1]
		dice_roll_received.emit(last_roll)

	if data.has("combatLines") and typeof(data["combatLines"]) == TYPE_ARRAY:
		for cline in data["combatLines"]:
			combat_line_received.emit(str(cline))

	if data.has("systemMessages") and typeof(data["systemMessages"]) == TYPE_ARRAY:
		for msg in data["systemMessages"]:
			system_message_received.emit(str(msg))

	var calert := str(data.get("combatAlert", "")).strip_edges()
	if not calert.is_empty():
		combat_alert_received.emit(calert)

	var nar := str(data.get("narration", "")).strip_edges()
	if not nar.is_empty():
		narration_received.emit(nar)
		if speak_narration:
			request_tts(nar)
	elif speak_narration:
		_speak_latest_dm_log(game_state)

	var follow_prompt := str(data.get("dmFollowUpPrompt", "")).strip_edges()
	if bool(data.get("needsDmFollowUp", false)) and not follow_prompt.is_empty() and not suppress_dm_followup:
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			if not is_busy:
				send_dm_chat(follow_prompt, "system")
		)

	var scene_dict: Dictionary = game_state.get("scene", {})
	if bool(scene_dict.get("isCamp", false)):
		AudioManager.play_music_for_context("camp")
	elif bool(game_state.get("combat", {}).get("active", false)):
		AudioManager.play_music_for_context("combat")
	else:
		AudioManager.play_music_for_context(str(scene_dict.get("theme", "crypt")))


func _sync_active_entity(data: Dictionary) -> void:
	var sel := str(data.get("selectedEntityId", ""))
	var entities: Dictionary = game_state.get("entities", {})
	if not sel.is_empty() and entities.has(sel):
		active_entity_id = sel
		return
	if not active_entity_id.is_empty() and entities.has(active_entity_id):
		return
	var leader := str(game_state.get("leaderId", ""))
	if not leader.is_empty() and entities.has(leader):
		active_entity_id = leader
		return
	var pids: Variant = game_state.get("partyIds", [])
	if typeof(pids) == TYPE_ARRAY and not pids.is_empty():
		active_entity_id = str(pids[0])


func _speak_latest_dm_log(state: Dictionary) -> void:
	var logs: Variant = state.get("logs", [])
	if typeof(logs) != TYPE_ARRAY or logs.is_empty():
		return
	for i in range(logs.size() - 1, -1, -1):
		var entry: Variant = logs[i]
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("kind", "")) == "dm":
			var txt := str(entry.get("text", "")).strip_edges()
			if not txt.is_empty() and txt != last_narration_spoken:
				last_narration_spoken = txt
				narration_received.emit(txt)
				request_tts(txt)
			return


func _build_headers() -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if not gemini_api_key.is_empty():
		h.append("x-gemini-api-key: " + gemini_api_key)
	return h


func _post_json(path: String, payload: Dictionary, callback: Callable) -> void:
	var req := HTTPRequest.new()
	req.timeout = 30.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		var ok := (result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300)
		var parsed_dict := {}
		var text := body.get_string_from_utf8()
		if not text.is_empty():
			var parsed: Variant = JSON.parse_string(text)
			if typeof(parsed) == TYPE_DICTIONARY:
				parsed_dict = parsed
		if callback.is_valid():
			callback.call(ok, code, parsed_dict)
	)
	var err := req.request(SERVER_URL + path, _build_headers(), HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		req.queue_free()
		if callback.is_valid():
			callback.call(false, 0, {"message": "Failed to launch HTTP request (err %d)" % err})


func _set_busy(val: bool) -> void:
	is_busy = val
	busy_changed.emit(val)

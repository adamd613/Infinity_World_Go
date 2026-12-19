extends Node

signal campaign_changed
signal accessibility_changed
## The DM could not answer (busy servers or a network failure); the action can be sent again.
signal dm_failed(text: String, message: String, kind: String)
## The player cancelled a DM reply that was still on its way.
signal dm_cancelled

## Bumped for each DM request and on cancel; a reply whose number is stale is dropped.
var dm_serial: int = 0
var dm_reply_pending: bool = false
signal health_checked(ok: bool, info: Dictionary)
signal state_updated(state: Dictionary, walked_paths: Dictionary)
## The routes walked in the last action, per entity id (for tests and previews).
var last_paths: Dictionary = {}
## True between a DM reply that will be read aloud and its subtitles starting.
var speech_coming := false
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

## How the last DM reply should be shown (mode, speakerId, speakerName); empty for engine replies.
var last_presentation: Dictionary = {}
## Stream DM replies word by word (server-sent events); off falls back to one request.
var stream_dm_replies := true
## Narration text so far while a DM reply streams in; "" means drop what was shown.
signal narration_stream(text: String, tag: Dictionary)
var SERVER_URL := "http://127.0.0.1:%d" % (int(OS.get_environment("IW_SERVER_PORT")) if OS.has_environment("IW_SERVER_PORT") else 8791)
var config_path := "user://iw_settings.cfg"
## A var so tests can point it at a throwaway folder.
var SAVES_DIR := "user://saves"
const HERO_VAULT_PATH := "user://hero_vault.json"

var game_state: Dictionary = {}
var active_entity_id: String = ""
var pending_action: String = "move"
var pending_ability_id: String = ""
const PROVIDERS := ["gemini", "openai", "claude"]
var remember_keys := false
var dm_provider := "gemini"
var claude_api_key := ""
var openai_api_key := ""
var gemini_api_key: String = ""
var selected_tts_voice: String = "onyx"
var graphics_bloom: bool = true
var graphics_fog: bool = true
var graphics_shadows: bool = true
## Accessibility: interface size, subtitle size, instant text, and less shake/slow motion.
var ui_scale: float = 1.0
var subtitle_scale: float = 1.0
var instant_text: bool = false
var text_speed := 70.0
var reduce_motion: bool = false
## Play enemy turns at double speed.
var fast_enemy_turns: bool = false
## Blue allies and orange enemies instead of green and red.
var colorblind_factions: bool = false
var sight_blockers: Array = []
var breakable_props: Array = []
var difficult_terrain: Array = []
var abilities: Dictionary = {}
## What each hero passive, feat or trait does (by name), for the character sheet.
var passive_notes: Dictionary = {}
## Hero traits a new character can pick (id, name, icon, category, allowedClasses, allowedRaces, effectSummary).
var trait_defs: Array = []
var server_online: bool = false
var is_busy: bool = false
var enemy_playback := false
var campaign_revision := 0
var narration := preload("res://scripts/Narration.gd").new()

var level_up_ready_ids: Array = []
var last_level_up_options: Dictionary = {}
## The merchant the party is trading with: stock with prices, and what the pack sells for.
var last_shop: Dictionary = {}
var last_roll: Dictionary = {}
var pending_check := ""
var tactical_query_seq: int = 0
var last_action_sig: String = ""
var last_action_msec: int = 0
var suppress_dm_followup: bool = false


## Rest button text and tooltip: short rests left, and Rations needed for a full night at camp.
func rest_label(state: Dictionary) -> Dictionary:
	var is_camp := bool(state.get("scene", {}).get("isCamp", false))
	var rations := 0
	for it in state.get("inventory", []):
		if typeof(it) == TYPE_DICTIONARY and str(it.get("name", "")).to_lower() in ["rations", "ration"]:
			rations += int(it.get("quantity", 1))
	var need := 0
	for pid in state.get("partyIds", []):
		if state.get("entities", {}).has(pid):
			need += 1
	if is_camp:
		if rations >= need:
			return {"text": "Long Rest", "tip": "Sleep the night: full HP and every ability back. Uses %d Rations (you have %d)." % [need, rations]}
		return {"text": "Partial Rest", "tip": "Not enough Rations (%d, need %d): half your lost HP and short-rest abilities only. Buy Rations from a provisioner." % [rations, need]}
	var left := int(state.get("shortRestsLeft", 2))
	return {"text": "Short Rest (%d)" % left, "tip": "Catch your breath: spend a Hit Die and recharge short-rest abilities. %d left before you need a Long Rest at camp." % left}


func _ready() -> void:
	add_child(narration)
	if "--iw-autotest" in OS.get_cmdline_user_args():
		SAVES_DIR = "user://autotest_slots_%d" % OS.get_process_id()
		config_path = "user://iw_settings.cfg.test-%d" % OS.get_process_id()
	else:
		_load_config()
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)
	check_health()


func _load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(config_path) == OK:
		claude_api_key = str(cfg.get_value("settings", "claude_api_key", ""))
		openai_api_key = str(cfg.get_value("settings", "openai_api_key", ""))
		gemini_api_key = str(cfg.get_value("settings", "gemini_api_key", ""))
		remember_keys = bool(cfg.get_value("settings", "remember_keys", not (gemini_api_key + openai_api_key + claude_api_key).is_empty()))
		dm_provider = str(cfg.get_value("settings", "dm_provider", "openai" if gemini_api_key.is_empty() and not openai_api_key.is_empty() else "gemini"))
		if not dm_provider in PROVIDERS:
			dm_provider = "gemini"
		selected_tts_voice = str(cfg.get_value("settings", "tts_voice", "onyx"))
		graphics_bloom = bool(cfg.get_value("settings", "graphics_bloom", true))
		graphics_fog = bool(cfg.get_value("settings", "graphics_fog", true))
		graphics_shadows = bool(cfg.get_value("settings", "graphics_shadows", true))
		ui_scale = clampf(float(cfg.get_value("settings", "ui_scale", 1.0)), 0.85, 1.5)
		subtitle_scale = clampf(float(cfg.get_value("settings", "subtitle_scale", 1.0)), 0.9, 1.6)
		text_speed = clampf(float(cfg.get_value("settings", "text_speed", 70.0)), 25, 180)
		instant_text = bool(cfg.get_value("settings", "instant_text", false))
		reduce_motion = bool(cfg.get_value("settings", "reduce_motion", false))
		fast_enemy_turns = bool(cfg.get_value("settings", "fast_enemy_turns", false))
		colorblind_factions = bool(cfg.get_value("settings", "colorblind_factions", false))
		AudioManager.set_voice_enabled(bool(cfg.get_value("settings", "voice_enabled", true)))
		AudioManager.music_enabled = bool(cfg.get_value("settings", "music_enabled", true))
		AudioManager.set_volumes(
			float(cfg.get_value("settings", "music_volume", 0.70)),
			float(cfg.get_value("settings", "sfx_volume", 0.85)),
			float(cfg.get_value("settings", "voice_volume", 1.0))
		)


func save_config() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "dm_provider", dm_provider)
	if remember_keys:
		cfg.set_value("settings", "claude_api_key", claude_api_key)
		cfg.set_value("settings", "openai_api_key", openai_api_key)
		cfg.set_value("settings", "gemini_api_key", gemini_api_key)
	cfg.set_value("settings", "tts_voice", selected_tts_voice)
	cfg.set_value("settings", "graphics_bloom", graphics_bloom)
	cfg.set_value("settings", "graphics_fog", graphics_fog)
	cfg.set_value("settings", "graphics_shadows", graphics_shadows)
	cfg.set_value("settings", "ui_scale", ui_scale)
	cfg.set_value("settings", "subtitle_scale", subtitle_scale)
	cfg.set_value("settings", "text_speed", text_speed)
	cfg.set_value("settings", "instant_text", instant_text)
	cfg.set_value("settings", "reduce_motion", reduce_motion)
	cfg.set_value("settings", "fast_enemy_turns", fast_enemy_turns)
	cfg.set_value("settings", "colorblind_factions", colorblind_factions)
	cfg.set_value("settings", "voice_enabled", AudioManager.voice_enabled)
	cfg.set_value("settings", "music_enabled", AudioManager.music_enabled)
	cfg.set_value("settings", "music_volume", AudioManager.music_volume)
	cfg.set_value("settings", "sfx_volume", AudioManager.sfx_volume)
	cfg.set_value("settings", "voice_volume", AudioManager.voice_volume)
	cfg.set_value("settings", "remember_keys", remember_keys)
	var tmp := config_path + ".tmp"
	if cfg.save(tmp) != OK:
		return false
	if OS.get_name() in ["macOS", "Linux"] and FileAccess.set_unix_permissions(tmp, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, config_path) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return true


func save_provider_keys(provider: String, gemini: String, openai: String, claude: String, remember: bool) -> bool:
	remember_keys = remember
	dm_provider = provider
	claude_api_key = claude.strip_edges()
	gemini_api_key = gemini.strip_edges()
	openai_api_key = openai.strip_edges()
	var wrote := save_config()
	check_health()
	return wrote


func check_health() -> void:
	var req := HTTPRequest.new()
	req.max_redirects = 0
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
		ok = ok and info.get("client") == "infinity-godot"
		difficult_terrain = info.get("difficultTerrain", [])
		sight_blockers = info.get("sightBlockers", ["wall", "pillar", "tree", "statue", "rock"])
		breakable_props = info.get("breakableProps", ["explosive_barrel", "oil_barrel", "water_barrel", "crate", "barrel"])
		abilities = info.get("abilities", {})
		passive_notes = info.get("passiveNotes", {})
		trait_defs = info.get("traits", []) if typeof(info.get("traits")) == TYPE_ARRAY else []
		server_online = ok
		if not ok and _start_bundled_server():
			# Give the bundled server a few seconds to come up, then look again.
			for i in 40:
				await get_tree().create_timer(0.5).timeout
				if await _ping_health():
					check_health()
					return
		health_checked.emit(ok, info)
	)
	req.request(SERVER_URL + "/api/health")


var bundled_server_pid: int = -1


## Release builds carry their own DM server (Node runtime + bundled server). When nothing answers
## on the port, start it, so double-clicking the app or exe is enough. Returns true if started.
func _start_bundled_server() -> bool:
	if bundled_server_pid > 0 or not OS.has_feature("template"):
		return false
	var exe_dir := OS.get_executable_path().get_base_dir()
	var node_name := "node.exe" if OS.get_name() == "Windows" else "node"
	var runtime := ""
	# macOS: inside the app bundle; Windows and folder builds: next to the executable.
	for candidate in [exe_dir.path_join("../Resources/runtime").simplify_path(), exe_dir, exe_dir.path_join("../../..").simplify_path()]:
		if FileAccess.file_exists(candidate.path_join(node_name)) and FileAccess.file_exists(candidate.path_join("server/index.mjs")):
			runtime = candidate
			break
	if runtime.is_empty():
		return false
	# The server writes its logs here instead of wherever the app was launched from.
	OS.set_environment("IW_LOG_DIR", ProjectSettings.globalize_path("user://logs"))
	OS.set_environment("IW_PARENT_PID", str(OS.get_process_id()))
	OS.set_environment("IW_CACHE_DIR", ProjectSettings.globalize_path("user://voice_models"))
	OS.set_environment("IW_SERVER_PORT", str(SERVER_URL.get_slice(":", 2)))
	bundled_server_pid = OS.create_process(runtime.path_join(node_name), [runtime.path_join("server/index.mjs")])
	print("[GameBridge] Started bundled DM server (pid %d) from %s" % [bundled_server_pid, runtime])
	return bundled_server_pid > 0


func _ping_health() -> bool:
	var req := HTTPRequest.new()
	req.timeout = 1.5
	add_child(req)
	if req.request(SERVER_URL + "/api/health") != OK:
		req.queue_free()
		return false
	var res: Array = await req.request_completed
	req.queue_free()
	return int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if bundled_server_pid > 0:
			OS.kill(bundled_server_pid)
			bundled_server_pid = -1


func _replace_campaign(state: Dictionary) -> void:
	enemy_playback = false
	campaign_revision += 1
	tactical_query_seq += 1
	narration.stop()
	speech_coming = false
	game_state = state
	active_entity_id = ""
	pending_action = "move"
	pending_ability_id = ""
	level_up_ready_ids = []
	last_level_up_options = {}
	last_roll = {}
	pending_check = ""
	last_action_sig = ""
	campaign_changed.emit()


func quick_start(test_fixture := false) -> void:
	if not is_busy:
		_replace_campaign({})
		send_action("starter" if test_fixture else "quick_start", {}, true)


func start_custom_campaign(spec: Dictionary) -> void:
	if is_busy:
		return
	narration.stop()
	var default_attrs := {
		"might": 14, "agility": 12, "resilience": 13,
		"intellect": 10, "awareness": 12, "presence": 12,
	}
	var raw_attrs: Variant = spec.get("attributes", default_attrs)
	var attrs: Dictionary = raw_attrs if typeof(raw_attrs) == TYPE_DICTIONARY else default_attrs
	var character := {
		"name": str(spec.get("name", "Brannoc Ironvow")),
		"pronouns": spec.get("pronouns", "they/them"),
		"archetype": str(spec.get("archetype", "vanguard")).to_lower(),
		"race": str(spec.get("race", "human")).to_lower(),
		"origin": str(spec.get("origin", "exiled_noble")).to_lower(),
		"bio": str(spec.get("bio", "")),
		"traits": spec.get("traits", []),
		"attributes": attrs,
		"appearance": {
			"bodyType": spec.get("bodyType", "average"),
			"cloth": spec.get("tint", "#ffffff"),
			"accent": "#d3ac62", "skin": "#cb956c", "hair": "#402d22",
			"weaponStyle": {"arcanist":"staff", "shadowblade":"dual_daggers", "ranger":"bow", "bard":"lute", "monk":"unarmed", "warlock":"grimoire_wand"}.get(spec.get("archetype"), "sword_shield"),
			"headgear": "none",
		},
	}
	# Hero Studio appearance: body, race look, colours and proportions (see CharacterLook).
	if typeof(spec.get("appearance")) == TYPE_DICTIONARY:
		for k: String in spec.appearance:
			character.appearance[k] = spec.appearance[k]
		if spec.appearance.has("skinTone"):
			character.appearance["skin"] = spec.appearance.skinTone
		if spec.appearance.has("hairColor"):
			character.appearance["hair"] = spec.appearance.hairColor
	var premise := {
		"id": "godot_custom",
		"title": spec.get("title", ""),
		"theme": "premise_driven",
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
			_replace_campaign(data)
		elif data.has("state"):
			_replace_campaign(data["state"])
		else:
			return
		_sync_active_entity(data)
		speech_coming = true
		state_updated.emit(game_state, {})
		AudioManager.play_sfx("SFX_UiClick")
		var scene_dict: Dictionary = game_state.get("scene", {})
		AudioManager.play_music_for_context(str(scene_dict.get("theme", "crypt")))
		speech_coming = false
		_autosave()
	)


func send_action(action_name: String, extra_params: Dictionary = {}, speak_narration: bool = true) -> void:
	if game_state.get("defeated", false):
		return
	if enemy_playback or is_busy or (not pending_check.is_empty() and action_name != "reroll_inspiration"):
		status_changed.emit("Finish the current action first.")
		return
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
	_post_json("/api/action", payload, func(ok: bool, code: int, data: Dictionary) -> void:
		_set_busy(false)
		if not ok or data.is_empty():
			status_changed.emit("Action '%s' failed (HTTP %d)." % [action_name, code])
			return
		if action_name in ["skill_check", "reroll_inspiration"] and data.get("needsDmFollowUp", false) and not suppress_dm_followup:
			pending_check = str(data.get("dmFollowUpPrompt", ""))
			data["needsDmFollowUp"] = false
		_apply_engine_response(data, speak_narration)
	)


func accept_check() -> void:
	if pending_check.is_empty():
		return
	var prompt := pending_check
	pending_check = ""
	send_dm_chat(prompt, "system")


func send_dm_chat(message: String, kind: String = "action") -> void:
	if game_state.get("defeated", false):
		return
	if enemy_playback or is_busy or not pending_check.is_empty():
		status_changed.emit("Finish the current action first.")
		return
	var clean_msg := message.strip_edges()
	if clean_msg.is_empty():
		return
	# Settings > AI: requests a minute, daily cap, and a short cooldown between requests.
	var blocked := Prefs.ai_block_reason()
	if not blocked.is_empty():
		dm_failed.emit(blocked, clean_msg, kind)
		return
	narration.stop()
	var wait := Prefs.ai_cooldown_left()
	if wait > 0.0:
		_set_busy(true)
		status_changed.emit("Pacing AI requests...")
		await get_tree().create_timer(wait).timeout
		_set_busy(false)
	Prefs.note_ai_request()
	var sent_at := Time.get_ticks_msec()
	var payload := {
		"state": game_state if not game_state.is_empty() else {},
		"message": clean_msg,
		"kind": kind,
		"actorId": active_entity_id,
	}
	dm_reply_pending = true
	_set_busy(true)
	dm_serial += 1
	var my_serial := dm_serial
	status_changed.emit("AI Dungeon Master is weaving your fate...")
	var on_done := func(ok: bool, code: int, data: Dictionary) -> void:
		if my_serial != dm_serial:
			return
		dm_reply_pending = false
		_set_busy(false)
		Prefs.note_ai_result(ok and not data.is_empty() and not data.get("error"), str(data.get("provider", dm_provider)),
			Time.get_ticks_msec() - sent_at, clean_msg.length() + 6000, str(data.get("narration", "")).length())
		if not ok or data.is_empty():
			dm_failed.emit("The Dungeon Master could not be reached (HTTP %d). Your action is safe." % code, clean_msg, kind)
			return
		if data.get("needsDmFollowUp", false) and not suppress_dm_followup:
			pending_check = str(data.get("dmFollowUpPrompt", ""))
			data["needsDmFollowUp"] = false
		if data.get("error"):
			var why := str(data.get("narration", "The DM could not respond. Check Settings and try again."))
			if str(data.get("error")) in ["DM_BUSY", "DM_UNAVAILABLE"]:
				dm_failed.emit(why, clean_msg, kind)
			else:
				system_message_received.emit(why)
			return
		_apply_engine_response(data, true)
	if stream_dm_replies:
		_post_stream("/api/dm-stream", payload, on_done)
	else:
		_post_json("/api/dm", payload, on_done)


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
	_post_json("/api/tactical-query", payload, func(ok: bool, _code: int, data: Dictionary) -> void:
		if ok and my_seq == tactical_query_seq and callback.is_valid():
			callback.call(data)
	)


## Who speaks the quoted lines of this reply, so each NPC keeps one voice ({} for none).
func tts_speaker_for(presentation: Dictionary) -> Dictionary:
	var sid := str(presentation.get("speakerId", ""))
	var ent: Dictionary = game_state.get("entities", {}).get(sid, {}) if not sid.is_empty() else {}
	var nm := str(ent.get("name", presentation.get("speakerName", ""))).strip_edges()
	if nm.is_empty() or str(ent.get("faction", "")) == "party" and sid == active_entity_id:
		return {}
	var g := str(ent.get("gender", ""))
	var gender := "f" if g == "female" else ("m" if g == "male" else "")
	if gender.is_empty() and not ent.is_empty():
		gender = CharacterCatalog._gender_of(CharacterCatalog._normalize(" %s %s %s " % [nm, str(ent.get("description", "")), str(ent.get("role", ""))]))
	return {"name": nm, "gender": gender, "role": str(ent.get("role", ""))}


## The bonus a hero adds to an ability check, as the server's rollCheck works it out:
## attribute, proficiency (doubled with Expertise), Blessed +2, Lucky +1. Guidance (+1d4) is separate.
func check_bonus(ent: Dictionary, attr: String) -> int:
	var amod := floori((int(ent.get("attributes", {}).get(attr, 10)) - 10) / 2.0)
	if str(ent.get("faction", "")) != "party":
		return amod
	var prof := 2 + floori((maxi(1, int(ent.get("level", 1))) - 1) / 4.0)
	var arch := str(ent.get("archetype", ""))
	if (arch == "shadowblade" and attr == "agility") or (arch == "bard" and attr == "presence"):
		prof *= 2
	var bonus := amod + prof
	if has_condition(ent, "blessed"):
		bonus += 2
	if "lucky" in (ent.get("feats", []) as Array):
		bonus += 1
	return bonus


## Mirrors shared/state.ts timeOfDay.
func time_of_day(hour: int) -> String:
	if hour >= 5 and hour < 7: return "dawn"
	if hour >= 7 and hour < 12: return "morning"
	if hour >= 12 and hour < 17: return "afternoon"
	if hour >= 17 and hour < 19: return "dusk"
	if hour >= 19 and hour < 22: return "evening"
	return "night"


const SKILL_ATTR := {
	"arcana": "intellect", "history": "intellect", "investigation": "intellect", "religion": "intellect",
	"nature": "awareness", "perception": "awareness", "insight": "awareness", "medicine": "awareness", "survival": "awareness",
	"athletics": "might", "acrobatics": "agility", "sleight of hand": "agility", "stealth": "agility",
	"persuasion": "presence", "deception": "presence", "intimidation": "presence", "performance": "presence",
}


## For a choice tag like "Insight • DC 12": who rolls it (the active hero), their bonus and the
## chance to succeed, as the server will resolve it. Empty when the tag is not a check it can read.
func check_preview(tag: String) -> Dictionary:
	var low := tag.to_lower()
	var m := RegEx.create_from_string("\\bdc\\s*(\\d{1,2})\\b").search(low)
	if m == null:
		return {}
	var attr := ""
	for sk: String in SKILL_ATTR:
		if sk in low:
			attr = SKILL_ATTR[sk]
			break
	if attr.is_empty():
		for a in ["might", "agility", "resilience", "intellect", "awareness", "presence"]:
			if a in low:
				attr = a
				break
	var ent: Dictionary = game_state.get("entities", {}).get(active_entity_id, {})
	if attr.is_empty() or ent.is_empty():
		return {}
	var dc := int(m.get_string(1))
	var bonus := check_bonus(ent, attr)
	var guided := has_condition(ent, "guided")
	# A natural 20 always passes, a natural 1 always fails; Guidance averages over its d4.
	var p := 0.0
	var extras: Array = [1, 2, 3, 4] if guided else [0]
	for g in extras:
		var need := dc - bonus - int(g)
		p += clampf((21.0 - float(clampi(need, 2, 20))) / 20.0, 0.05, 0.95)
	p /= float(extras.size())
	return {"name": str(ent.get("name", "")), "bonus": bonus, "guided": guided, "chance": p, "dc": dc}


func has_condition(ent: Dictionary, cid: String) -> bool:
	for c in ent.get("conditions", []):
		if (str(c.get("id", "")) if typeof(c) == TYPE_DICTIONARY else str(c)) == cid:
			return true
	return false


func request_tts(text: String, speaker: Dictionary = {}, progress: Callable = Callable()) -> void:
	narration.speak(text, speaker, progress)


## Older autosaves kept behind slot 0, newest first (slots 100, 101, 102).
const AUTOSAVE_HISTORY := [100, 101, 102]
## F5 saves here and F8 loads it back, as in BG3.
const QUICKSAVE_SLOT := 99
## The latest autosave of each other campaign, newest first, listed as slots 200, 201, ...
const OTHER_CAMPAIGN_BASE := 200
const OTHER_CAMPAIGNS_KEPT := 6
var CAMPAIGNS_DIR: String:
	get:
		return SAVES_DIR.path_join("campaigns")


func _campaign_key(state_or_save: Dictionary) -> String:
	var st: Dictionary = state_or_save.get("state", state_or_save)
	return str(st.get("campaignId", st.get("campaignTitle", "")))


func _campaign_file(key: String) -> String:
	return "%s/%s.json" % [CAMPAIGNS_DIR, key.md5_text()]


## Other campaigns' latest autosaves, newest first: [{path, unix}].
func _other_campaign_saves() -> Array:
	var out: Array = []
	var dir := DirAccess.open(CAMPAIGNS_DIR)
	if dir == null:
		return out
	for fname in dir.get_files():
		if fname.ends_with(".json"):
			var path := "%s/%s" % [CAMPAIGNS_DIR, fname]
			out.append({"path": path, "unix": FileAccess.get_modified_time(path)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.unix) > int(b.unix))
	return out


func _slot_path(slot_idx: int) -> String:
	if slot_idx >= OTHER_CAMPAIGN_BASE:
		var others := _other_campaign_saves()
		var i := slot_idx - OTHER_CAMPAIGN_BASE
		return str(others[i].path) if i < others.size() else ""
	return "%s/slot_%d.json" % [SAVES_DIR, slot_idx]


func _autosave() -> void:
	if game_state.get("defeated", false):
		return
	if suppress_dm_followup:
		return
	_rotate_autosaves()
	if not save_to_slot(0):
		system_message_received.emit("Autosave failed. Try a manual save before leaving.")


## Before the autosave is overwritten, keep a copy of it as the newest older autosave, when it is
## from another area or more than three minutes old. Autosaves happen after every action, so this
## keeps a few meaningful restore points instead of near-identical copies.
func _rotate_autosaves() -> void:
	var cur := "%s/slot_0.json" % SAVES_DIR
	if not FileAccess.file_exists(cur):
		return
	var f := FileAccess.open(cur, FileAccess.READ)
	if f == null:
		return
	var prev: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(prev) != TYPE_DICTIONARY or not _valid_save(prev):
		return
	var prev_key := str(prev.get("campaignId", ""))
	var now_key := _campaign_key(game_state)
	if prev_key != now_key:
		# A different campaign: keep the old one's latest autosave aside so it can still be
		# continued, and start this campaign's history fresh.
		DirAccess.make_dir_recursive_absolute(CAMPAIGNS_DIR)
		if not prev_key.is_empty():
			DirAccess.copy_absolute(cur, _campaign_file(prev_key))
		DirAccess.remove_absolute(_campaign_file(now_key))
		var others := _other_campaign_saves()
		for i in range(OTHER_CAMPAIGNS_KEPT, others.size()):
			DirAccess.remove_absolute(str(others[i].path))
		for idx: int in AUTOSAVE_HISTORY:
			DirAccess.remove_absolute("%s/slot_%d.json" % [SAVES_DIR, idx])
		return
	var zone_now := str(game_state.get("scene", {}).get("name", "Realm"))
	var age := Time.get_unix_time_from_system() - float(prev.get("savedUnix", 0.0))
	if str(prev.get("zone", "")) == zone_now and age < 180.0:
		return
	for i in range(AUTOSAVE_HISTORY.size() - 1, 0, -1):
		var src := "%s/slot_%d.json" % [SAVES_DIR, AUTOSAVE_HISTORY[i - 1]]
		if FileAccess.file_exists(src):
			DirAccess.rename_absolute(src, "%s/slot_%d.json" % [SAVES_DIR, AUTOSAVE_HISTORY[i]])
	DirAccess.copy_absolute(cur, "%s/slot_%d.json" % [SAVES_DIR, AUTOSAVE_HISTORY[0]])


func save_to_slot(slot_idx: int) -> bool:
	if game_state.get("defeated", false):
		return false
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
		"activeId": active_entity_id,
		"checkPrompt": pending_check,
		"checkRoll": last_roll if not pending_check.is_empty() else {},
		"levelUpReadyIds": level_up_ready_ids,
		"savedAt": Time.get_datetime_string_from_system(false, true),
		"savedUnix": Time.get_unix_time_from_system(),
		"campaignId": str(game_state.get("campaignId", game_state.get("campaignTitle", ""))),
		"zone": str(scene.get("name", "Realm")),
		"leader": leader_name,
		"state": game_state,
	}
	var path := "%s/slot_%d.json" % [SAVES_DIR, slot_idx]
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	var written := f.store_string(JSON.stringify(payload))
	f.flush()
	var complete := written and f.get_error() == OK
	f.close()
	if not complete or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		return false
	if slot_idx == 0:
		return true
	AudioManager.play_sfx("SFX_UiClick")
	system_message_received.emit("Saved adventure to Slot %d (%s)." % [slot_idx, str(scene.get("name", "Realm"))])
	return true


func load_from_slot(slot_idx: int) -> bool:
	var p := _slot_path(slot_idx)
	if p.is_empty() or not FileAccess.file_exists(p):
		return false
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if is_busy or typeof(parsed) != TYPE_DICTIONARY or not _valid_save(parsed):
		return false
	_replace_campaign(parsed["state"])
	level_up_ready_ids = parsed.get("levelUpReadyIds", [])
	_sync_active_entity({"selectedEntityId": parsed.get("activeId", "")})
	_sync_music()
	state_updated.emit(game_state, {})
	AudioManager.play_sfx("SFX_UiClick")
	if parsed.get("checkRoll") is Dictionary and not parsed["checkRoll"].is_empty():
		last_roll = parsed["checkRoll"]
		pending_check = str(parsed.get("checkPrompt", ""))
		dice_roll_received.emit(last_roll)
	var msg := "Loaded adventure from Slot %d." % slot_idx
	if slot_idx == 0:
		msg = "Resumed autosave."
	elif slot_idx in AUTOSAVE_HISTORY:
		msg = "Restored an earlier autosave."
	elif slot_idx >= OTHER_CAMPAIGN_BASE:
		msg = "Resumed %s." % str(parsed["state"].get("campaignTitle", "that campaign"))
	system_message_received.emit(msg)
	return true


## Moves a save to the system Trash (recoverable), as the original's delete did for a slot.
func delete_slot(slot_idx: int, to_trash := true) -> bool:
	var p := _slot_path(slot_idx)
	if p.is_empty() or not FileAccess.file_exists(p):
		return false
	if not to_trash:
		return DirAccess.remove_absolute(p) == OK
	return OS.move_to_trash(ProjectSettings.globalize_path(p)) == OK


## Writes a save as a standalone .json backup file the player can keep or move to another computer.
func export_slot(slot_idx: int, dest: String) -> bool:
	var p := _slot_path(slot_idx)
	if p.is_empty() or not FileAccess.file_exists(p) or dest.is_empty():
		return false
	if not dest.to_lower().ends_with(".json"):
		dest += ".json"
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(p), dest) == OK


## Reads an exported .json adventure into the first empty manual slot (1-5). Returns the slot, or -1.
func import_save(src: String) -> int:
	var f := FileAccess.open(src, FileAccess.READ)
	if f == null:
		return -1
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY or not _valid_save(parsed):
		return -1
	for i in [1, 2, 3, 4, 5]:
		var path := "%s/slot_%d.json" % [SAVES_DIR, i]
		if not FileAccess.file_exists(path):
			DirAccess.make_dir_recursive_absolute(SAVES_DIR)
			parsed["slot"] = i
			var w := FileAccess.open(path, FileAccess.WRITE)
			if w == null:
				return -1
			w.store_string(JSON.stringify(parsed))
			w.close()
			return i
	return 0


func _valid_save(payload: Dictionary) -> bool:
	var state: Variant = payload.get("state")
	return state is Dictionary and not state.get("defeated", false) and state.get("scene") is Dictionary and state.get("entities") is Dictionary and state.get("combat") is Dictionary and state.get("partyIds") is Array and payload.get("levelUpReadyIds", []) is Array


func list_save_slots() -> Array:
	var out: Array = []
	var other_slots: Array = []
	for i in _other_campaign_saves().size():
		other_slots.append(OTHER_CAMPAIGN_BASE + i)
	for i in [0, QUICKSAVE_SLOT] + AUTOSAVE_HISTORY + other_slots + [1, 2, 3, 4, 5]:
		var p := _slot_path(i)
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			var parsed: Variant = JSON.parse_string(f.get_as_text()) if f else null
			if f:
				f.close()
			if typeof(parsed) == TYPE_DICTIONARY and _valid_save(parsed):
				out.append({
					"slot": i,
					"empty": false,
					"zone": str(parsed.get("zone", "Saved Realm")),
					"leader": str(parsed.get("leader", "Hero")),
					"savedAt": str(parsed.get("savedAt", "")),
					"campaign": str(parsed["state"].get("campaignTitle", "")),
				})
				continue
		if not (i in AUTOSAVE_HISTORY) and i != QUICKSAVE_SLOT:
			out.append({"slot": i, "empty": true})
	return out


func request_campaign_hero(title: String, premise: String, callback: Callable) -> void:
	if is_busy:
		return
	_set_busy(true)
	_post_json("/api/campaign-hero", {"title": title, "premise": premise}, func(ok: bool, _code: int, data: Dictionary) -> void:
		_set_busy(false)
		if callback.is_valid():
			callback.call(ok, data)
	)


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
	var opening := game_state.is_empty()
	if data.has("state") and typeof(data["state"]) == TYPE_DICTIONARY:
		game_state = data["state"]
	_sync_active_entity(data)
	if game_state.get("defeated", false):
		narration.stop()
		speech_coming = false
		pending_check = ""
		state_updated.emit(game_state, {})
		return

	if data.has("levelUpReadyIds") and typeof(data["levelUpReadyIds"]) == TYPE_ARRAY:
		level_up_ready_ids = data["levelUpReadyIds"]
	if data.has("levelUpOptions") and typeof(data["levelUpOptions"]) == TYPE_DICTIONARY:
		last_level_up_options = data["levelUpOptions"]
		level_up_options_received.emit(last_level_up_options)
	if data.has("shop") and typeof(data["shop"]) == TYPE_DICTIONARY:
		last_shop = data["shop"]
	if data.has("fleeAssessment") and typeof(data["fleeAssessment"]) == TYPE_DICTIONARY:
		flee_assessed.emit(data["fleeAssessment"])

	var walked_paths: Dictionary = {}
	if data.has("walkedPaths") and typeof(data["walkedPaths"]) == TYPE_ARRAY == false and typeof(data["walkedPaths"]) == TYPE_DICTIONARY:
		walked_paths = data["walkedPaths"]

	if opening:
		speech_coming = speak_narration
	last_paths = walked_paths
	state_updated.emit(game_state, walked_paths)

	var ftexts: Array = data.get("floatingTexts", []) if typeof(data.get("floatingTexts")) == TYPE_ARRAY else []
	var aanims: Array = data.get("actionAnims", []) if typeof(data.get("actionAnims")) == TYPE_ARRAY else []
	if not ftexts.is_empty() or not aanims.is_empty():
		vfx_events_received.emit(ftexts, aanims)

	if data.has("sfxCues") and typeof(data["sfxCues"]) == TYPE_ARRAY:
		for cue in data["sfxCues"]:
			if enemy_playback and cue in ["SFX_SwordSwing", "SFX_SpellCast", "SFX_HitImpact"]:
				continue
			AudioManager.play_sfx(str(cue))

	var rolls: Variant = data.get("rolls", [])
	if typeof(rolls) == TYPE_ARRAY and not rolls.is_empty():
		for i in range(rolls.size() - 1, -1, -1):
			var roll: Dictionary = rolls[i]
			if int(roll.get("sides", 0)) == 20 and roll.has("dc"):
				last_roll = roll
				dice_roll_received.emit(roll)
				break

	if data.has("state") and not data.has("levelUpOptions") and not data.has("fleeAssessment"):
		_autosave()

	if data.has("combatLines") and typeof(data["combatLines"]) == TYPE_ARRAY:
		for cline in data["combatLines"]:
			combat_line_received.emit(str(cline))

	if data.has("systemMessages") and typeof(data["systemMessages"]) == TYPE_ARRAY:
		for msg in data["systemMessages"]:
			system_message_received.emit(str(msg))

	var calert := str(data.get("combatAlert", "")).strip_edges()
	if not calert.is_empty():
		combat_alert_received.emit(calert)

	last_presentation = data.get("presentation", {}) if typeof(data.get("presentation")) == TYPE_DICTIONARY else {}
	var nar := str(data.get("narration", "")).strip_edges()
	if not nar.is_empty() and not opening:
		speech_coming = speak_narration
		narration_received.emit(nar)
	speech_coming = false

	var follow_prompt := str(data.get("dmFollowUpPrompt", "")).strip_edges()
	if bool(data.get("needsDmFollowUp", false)) and not follow_prompt.is_empty() and not suppress_dm_followup:
		_follow_after_playback(follow_prompt, campaign_revision, dm_serial)

	_sync_music()


func _follow_after_playback(prompt: String, revision: int, serial: int) -> void:
	await get_tree().create_timer(0.35).timeout
	while enemy_playback and revision == campaign_revision:
		await get_tree().process_frame
	if not is_busy and revision == campaign_revision and serial == dm_serial:
		send_dm_chat(prompt, "system")


func _sync_music() -> void:
	AudioManager.play_music_for_context(current_music_context())


## Which music the game state calls for: camp, a fight (boss or not), or the scene's theme.
func current_music_context() -> String:
	if game_state.is_empty():
		return "main"
	var scene_dict: Dictionary = game_state.get("scene", {})
	if bool(scene_dict.get("isCamp", false)):
		return "camp"
	if bool(game_state.get("combat", {}).get("active", false)):
		for entity in game_state.get("entities", {}).values():
			if entity.get("isBoss", false) and int(entity.get("hp", 0)) > 0:
				return "boss"
		return "combat"
	return str(scene_dict.get("theme", "crypt"))


## The operating system's own text-to-speech (Settings > Voice > Engine: System).
func _speak_system(text: String, ticket: int) -> bool:
	var voice := str(Prefs.get_v("system_voice"))
	var voices := DisplayServer.tts_get_voices_for_language(str(Prefs.get_v("voice_language")))
	if voice.is_empty() or not voice in voices:
		voice = _persona_system_voice(voices)
	if voice.is_empty():
		return false
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text.replace("*", ""), voice, int(AudioManager.voice_volume * 100.0),
		clampf(float(Prefs.get_v("voice_pitch")), 0.5, 1.5) * 1.0, clampf(float(Prefs.get_v("voice_rate")), 0.6, 1.6), ticket, true)
	return true


## A system voice whose name matches the persona (the original's keyword match), else the first.
func _persona_system_voice(ids: PackedStringArray) -> String:
	if ids.is_empty():
		return ""
	var words: Array = Prefs.PERSONAS.get(str(Prefs.get_v("voice_persona")), {}).get("words", [])
	for info: Dictionary in DisplayServer.tts_get_voices():
		var nm := str(info.get("name", "")).to_lower()
		for w: String in words:
			if w in nm and str(info.get("id", "")) in ids:
				return str(info.get("id", ""))
	return ids[0]


func _sync_active_entity(data: Dictionary) -> void:
	var sel := str(data.get("selectedEntityId", ""))
	var entities: Dictionary = game_state.get("entities", {})
	if sel in game_state.get("partyIds", []) and entities.has(sel):
		active_entity_id = sel
		return
	if active_entity_id in game_state.get("partyIds", []) and entities.has(active_entity_id):
		return
	var leader := str(game_state.get("leaderId", ""))
	if not leader.is_empty() and entities.has(leader):
		active_entity_id = leader
		return
	var pids: Variant = game_state.get("partyIds", [])
	if typeof(pids) == TYPE_ARRAY and not pids.is_empty():
		active_entity_id = str(pids[0])


func selected_key() -> String:
	match dm_provider:
		"openai":
			return openai_api_key
		"claude":
			return claude_api_key
	return gemini_api_key


func _build_headers(path: String) -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if path == "/api/gemini-models" and not gemini_api_key.is_empty():
		h.append("x-gemini-api-key: " + gemini_api_key)
	if path in ["/api/dm", "/api/dm-stream", "/api/new-game", "/api/campaign-hero", "/api/generate-premise", "/api/tts"]:
		h.append("x-ai-provider: " + dm_provider)
		if not selected_key().is_empty() and (path != "/api/tts" or dm_provider == "gemini"):
			h.append("x-" + dm_provider + "-api-key: " + selected_key())
	if path in ["/api/dm", "/api/dm-stream"]:
		# Settings > AI: model choices, reply length, creativity, and failover to other providers.
		for prov: String in PROVIDERS:
			var m := str(Prefs.get_v(prov + "_model")).strip_edges()
			if not m.is_empty() and RegEx.create_from_string("^[A-Za-z0-9._:-]{1,80}$").search(m):
				h.append("x-%s-model: %s" % [prov, m])
		if int(Prefs.get_v("ai_max_tokens")) > 0:
			h.append("x-max-tokens: %d" % int(Prefs.get_v("ai_max_tokens")))
		if not is_equal_approx(float(Prefs.get_v("ai_temperature")), float(Prefs.DEFAULTS.ai_temperature)):
			h.append("x-temperature: %.2f" % float(Prefs.get_v("ai_temperature")))
		if bool(Prefs.get_v("ai_failover")):
			h.append("x-ai-failover: 1")
			for prov: String in PROVIDERS:
				var k := str({"gemini": gemini_api_key, "openai": openai_api_key, "claude": claude_api_key}[prov])
				if prov != dm_provider and not k.is_empty():
					h.append("x-%s-api-key: %s" % [prov, k])
	return h


## Streams a DM reply over server-sent events. Emits narration_stream as text arrives, then calls
## `callback` with the final JSON, like _post_json. Falls back to a plain request if the stream
## can't be opened or closes before anything arrived.
func _post_stream(path: String, payload: Dictionary, callback: Callable) -> void:
	var my_serial := dm_serial
	var fallback_path := path.replace("-stream", "")
	var m := RegEx.create_from_string("^https?://([^:/]+)(?::(\\d+))?").search(SERVER_URL)
	if m == null:
		_post_json(fallback_path, payload, callback)
		return
	var http := HTTPClient.new()
	if http.connect_to_host(m.get_string(1), int(m.get_string(2)) if not m.get_string(2).is_empty() else 80) != OK:
		_post_json(fallback_path, payload, callback)
		return
	var t0 := Time.get_ticks_msec()
	while http.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		http.poll()
		if Time.get_ticks_msec() - t0 > 4000:
			break
		await get_tree().process_frame
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		_post_json(fallback_path, payload, callback)
		return
	var headers := _build_headers(path)
	headers.append("Accept: text/event-stream")
	if http.request(HTTPClient.METHOD_POST, path, headers, JSON.stringify(payload)) != OK:
		_post_json(fallback_path, payload, callback)
		return
	var buf := PackedByteArray()
	var text := ""
	var tag := {}
	var got_any := false
	var final := {}
	var code := 0
	while Time.get_ticks_msec() - t0 < 95000:
		if my_serial != dm_serial:
			http.close()
			return
		http.poll()
		var st := http.get_status()
		if st == HTTPClient.STATUS_BODY:
			code = http.get_response_code()
			var chunk := http.read_response_body_chunk()
			if chunk.is_empty():
				await get_tree().process_frame
				continue
			got_any = true
			buf.append_array(chunk)
			# Split complete events at blank lines (byte scan, so multi-byte text never splits).
			var start := 0
			var i := 0
			while i < buf.size() - 1:
				if buf[i] == 10 and buf[i + 1] == 10:
					var block := buf.slice(start, i).get_string_from_utf8()
					start = i + 2
					i += 2
					var ev := ""
					var data_txt := ""
					for line in block.split("\n"):
						if line.begins_with("event: "):
							ev = line.substr(7)
						elif line.begins_with("data: "):
							data_txt = line.substr(6)
					var data: Variant = JSON.parse_string(data_txt) if not data_txt.is_empty() else {}
					if typeof(data) != TYPE_DICTIONARY:
						continue
					match ev:
						"tag":
							tag = data
						"delta":
							text += str(data.get("t", ""))
							narration_stream.emit(text, tag)
						"reset":
							text = ""
							narration_stream.emit("", tag)
						"done":
							final = data
					continue
				i += 1
			buf = buf.slice(start)
		elif st == HTTPClient.STATUS_REQUESTING:
			await get_tree().process_frame
		else:
			break
		if not final.is_empty():
			break
	http.close()
	if final.is_empty():
		if not got_any:
			_post_json(fallback_path, payload, callback)
			return
		callback.call(false, code, {})
		return
	callback.call(true, code, final)


func request_gemini_models(callback: Callable) -> void:
	_request_json("/api/gemini-models", HTTPClient.METHOD_GET, "", callback)


func _post_json(path: String, payload: Dictionary, callback: Callable) -> void:
	_request_json(path, HTTPClient.METHOD_POST, JSON.stringify(payload), callback)


func _request_json(path: String, method: HTTPClient.Method, payload: String, callback: Callable) -> void:
	var req := HTTPRequest.new()
	req.max_redirects = 0
	req.timeout = 95.0 if path in ["/api/new-game", "/api/dm", "/api/campaign-hero", "/api/generate-premise"] else 30.0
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
	var err := req.request(SERVER_URL + path, _build_headers(path), method, payload)
	if err != OK:
		req.queue_free()
		if callback.is_valid():
			callback.call(false, 0, {"message": "Failed to launch HTTP request (err %d)" % err})


## Drops the DM reply on its way: nothing it would have changed is applied.
func cancel_dm_reply() -> void:
	if not dm_reply_pending:
		return
	narration.stop()
	dm_serial += 1
	dm_reply_pending = false
	_set_busy(false)
	dm_cancelled.emit()
	status_changed.emit("Cancelled. Nothing changed.")


func _set_busy(val: bool) -> void:
	is_busy = val
	busy_changed.emit(val)

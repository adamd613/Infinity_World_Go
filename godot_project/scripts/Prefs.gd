extends Node
## Player preferences beyond the original few (audio mix, ambience, voice, AI limits, graphics
## quality, interface). Saved in user://iw_prefs.cfg, apart from the key file, and applied live.
## GameBridge keeps its own older settings (keys, bloom, fog, shadows, accessibility).

signal changed(key: String)

const PATH := "user://iw_prefs.cfg"

const DEFAULTS := {
	# Audio
	"master_enabled": true,
	"master_volume": 0.9,
	"sfx_enabled": true,
	"ambience_enabled": true,
	"ambience_volume": 0.55,
	"ambience_intensity": "balanced",
	"ambience_details": true,
	"music_preset": "auto",
	"music_dynamic_combat": true,
	"narrator_ducking": true,
	# Voice
	"auto_read_dm": true,
	"tts_engine": "neural",
	"voice_persona": "ancient_scholar",
	"system_voice": "",
	"voice_pitch": 0.85,
	"voice_rate": 0.92,
	"voice_language": "en",
	# AI
	"ai_max_rpm": 10,
	"ai_cooldown_sec": 2.0,
	"ai_daily_cap": 0,
	"gemini_model": "",
	"openai_model": "",
	"claude_model": "",
	"ai_max_tokens": 0,
	"ai_temperature": 0.9,
	"ai_failover": false,
	"show_ai_stats": false,
	# Graphics
	"gfx_tier": "high",
	"gfx_auto_detect": true,
	"gfx_auto_adapt": true,
	"render_scale": 1.0,
	"shadow_quality": "high",
	"shadow_lights": 2,
	"post_processing": true,
	"ssao": "half",
	"dof": false,
	"antialias": "msaa",
	"color_grading": true,
	"texture_detail": "high",
	"anisotropy": 4,
	"particle_density": 1.0,
	# Interface
	"show_grid": false,
	"show_combat_log": true,
}

## The original's narrator personas: each tunes pitch and rate (and picks a matching system voice).
const PERSONAS := {
	"ancient_scholar": {"name": "The Ancient Chronicler", "pitch": 0.85, "rate": 0.92, "neural": "onyx", "words": ["daniel", "george", "male", "uk"]},
	"grim_storyteller": {"name": "The Grim Storyteller", "pitch": 0.72, "rate": 0.94, "neural": "echo", "words": ["fred", "alex", "oliver", "male"]},
	"arcane_oracle": {"name": "The Arcane Oracle", "pitch": 1.15, "rate": 0.9, "neural": "shimmer", "words": ["samantha", "serena", "victoria", "karen", "female"]},
	"royal_herald": {"name": "The Royal Herald", "pitch": 1.05, "rate": 1.05, "neural": "fable", "words": ["arthur", "stephanie", "uk", "british"]},
	"dwarf_veteran": {"name": "The Dwarven Veteran", "pitch": 0.75, "rate": 0.98, "neural": "onyx", "words": ["richard", "scottish", "male"]},
	"custom": {"name": "Custom Tuned Voice", "pitch": 1.0, "rate": 1.0, "neural": "", "words": []},
}

## Graphics presets, the original's four tiers. Each sets the quality options below it.
const TIERS := {
	"ultra": {"render_scale": 1.0, "shadow_quality": "ultra", "shadow_lights": 4, "post_processing": true, "ssao": "full", "dof": true, "antialias": "taa", "color_grading": true, "texture_detail": "ultra", "anisotropy": 16, "particle_density": 1.0},
	"high": {"render_scale": 1.0, "shadow_quality": "high", "shadow_lights": 2, "post_processing": true, "ssao": "half", "dof": false, "antialias": "msaa", "color_grading": true, "texture_detail": "high", "anisotropy": 4, "particle_density": 1.0},
	"balanced": {"render_scale": 0.85, "shadow_quality": "medium", "shadow_lights": 1, "post_processing": true, "ssao": "off", "dof": false, "antialias": "fxaa", "color_grading": true, "texture_detail": "medium", "anisotropy": 2, "particle_density": 0.7},
	"performance": {"render_scale": 0.7, "shadow_quality": "low", "shadow_lights": 0, "post_processing": false, "ssao": "off", "dof": false, "antialias": "none", "color_grading": false, "texture_detail": "low", "anisotropy": 0, "particle_density": 0.4},
}
const TIER_ORDER := ["ultra", "high", "balanced", "performance"]
const TIER_KEYS := ["render_scale", "shadow_quality", "shadow_lights", "post_processing", "ssao", "dof", "antialias", "color_grading", "texture_detail", "anisotropy", "particle_density"]

var values: Dictionary = {}
## AI usage: today's count, all time, estimated tokens, and the last few requests.
var usage := {"day": "", "today": 0, "total": 0, "tokens": 0, "log": []}
var _recent: Array[float] = []
var _last_request_at := -1000.0
var _first_run := false
var _save_pending := false

var graphics: Node
var ambience: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	ambience = preload("res://scripts/Ambience.gd").new()
	ambience.name = "Ambience"
	add_child(ambience)
	graphics = preload("res://scripts/GraphicsTuner.gd").new()
	graphics.name = "GraphicsTuner"
	add_child(graphics)
	if _first_run and bool(values.gfx_auto_detect):
		apply_tier(detect_tier(), false)
	apply_audio.call_deferred()
	_build_stats_overlay()
	changed.connect(func(_k: String) -> void: _refresh_stats())


## Settings > AI > "Show AI usage in game": a small readout under the top bar.
var _stats_layer: CanvasLayer
var _stats_lbl: Label


func _build_stats_overlay() -> void:
	_stats_layer = CanvasLayer.new()
	_stats_layer.layer = 6
	add_child(_stats_layer)
	_stats_lbl = Label.new()
	_stats_lbl.anchor_left = 1.0
	_stats_lbl.anchor_right = 1.0
	_stats_lbl.offset_left = -360
	_stats_lbl.offset_right = -18
	_stats_lbl.offset_top = 112
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_lbl.add_theme_font_size_override("font_size", 11)
	_stats_lbl.add_theme_color_override("font_color", Color(0.85, 0.86, 0.9, 0.8))
	_stats_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_stats_lbl.add_theme_constant_override("outline_size", 4)
	_stats_layer.add_child(_stats_lbl)
	_refresh_stats()


func _refresh_stats() -> void:
	if _stats_lbl == null:
		return
	_roll_day()
	_stats_lbl.visible = bool(get_v("show_ai_stats")) and not GameBridge.game_state.is_empty()
	var cap := int(get_v("ai_daily_cap"))
	_stats_lbl.text = "AI · %s · %d/min · %d today%s · ~%s tokens" % [GameBridge.dm_provider.capitalize(), requests_last_minute(),
		int(usage.today), (" of %d" % cap) if cap > 0 else "", _short(int(usage.tokens))]


func _process(_delta: float) -> void:
	if _stats_lbl and bool(get_v("show_ai_stats")) and Engine.get_process_frames() % 30 == 0:
		_refresh_stats()


static func _short(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 1000:
		return "%.1fk" % (n / 1000.0)
	return str(n)


func get_v(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_v(key: String, v: Variant) -> void:
	if values.get(key) == v:
		return
	values[key] = v
	if key in TIER_KEYS:
		values["gfx_tier"] = _matching_tier()
	if key == "voice_persona" and PERSONAS.has(v) and v != "custom":
		values["voice_pitch"] = PERSONAS[v].pitch
		values["voice_rate"] = PERSONAS[v].rate
		if not str(PERSONAS[v].neural).is_empty():
			GameBridge.selected_tts_voice = PERSONAS[v].neural
			GameBridge.save_config()
	elif key in ["voice_pitch", "voice_rate"]:
		values["voice_persona"] = "custom"
	_queue_save()
	apply_audio()
	changed.emit(key)


func apply_tier(tier: String, save := true) -> void:
	if not TIERS.has(tier):
		return
	for k: String in TIERS[tier]:
		values[k] = TIERS[tier][k]
	values["gfx_tier"] = tier
	if save:
		_queue_save()
	changed.emit("gfx_tier")


func _matching_tier() -> String:
	for t: String in TIER_ORDER:
		var same := true
		for k: String in TIERS[t]:
			if values.get(k) != TIERS[t][k]:
				same = false
				break
		if same:
			return t
	return "custom"


## A first guess from the graphics adapter: integrated and mobile parts start on Balanced.
func detect_tier() -> String:
	var name := RenderingServer.get_video_adapter_name().to_lower()
	var kind := RenderingServer.get_video_adapter_type()
	if kind == RenderingDevice.DEVICE_TYPE_CPU:
		return "performance"
	if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or "intel" in name:
		return "balanced"
	if "apple" in name and not ("max" in name or "ultra" in name or "pro" in name):
		return "balanced"
	return "high"


func reset_section(keys: Array) -> void:
	for k: String in keys:
		values[k] = DEFAULTS[k]
	values["gfx_tier"] = _matching_tier()
	_queue_save()
	apply_audio()
	changed.emit("reset")


# --- Audio -------------------------------------------------------------------------------

func apply_audio() -> void:
	if AudioManager.has_method("apply_prefs"):
		AudioManager.apply_prefs(self)
	if ambience:
		ambience.apply(self)


# --- AI limits and usage -----------------------------------------------------------------

## Empty when a DM request may go out now; otherwise why not.
func ai_block_reason() -> String:
	_roll_day()
	var cap := int(get_v("ai_daily_cap"))
	if cap > 0 and int(usage.today) >= cap:
		return "Daily AI request cap reached (%d). Raise it in Settings > AI to keep playing today." % cap
	var now := Time.get_ticks_msec() / 1000.0
	while not _recent.is_empty() and now - _recent[0] > 60.0:
		_recent.remove_at(0)
	var rpm := int(get_v("ai_max_rpm"))
	if rpm > 0 and _recent.size() >= rpm:
		return "AI rate limit (%d a minute). Try again in %d s." % [rpm, ceili(60.0 - (now - _recent[0]))]
	return ""


## Seconds to wait before the next request, for the cooldown between requests.
func ai_cooldown_left() -> float:
	var now := Time.get_ticks_msec() / 1000.0
	return maxf(0.0, float(get_v("ai_cooldown_sec")) - (now - _last_request_at))


func note_ai_request() -> void:
	_roll_day()
	var now := Time.get_ticks_msec() / 1000.0
	_recent.append(now)
	_last_request_at = now
	usage.today = int(usage.today) + 1
	usage.total = int(usage.total) + 1
	_queue_save()
	changed.emit("usage")


## Logs a finished request; tokens are estimated at four characters each.
func note_ai_result(ok: bool, provider: String, ms: int, chars_in: int, chars_out: int) -> void:
	usage.tokens = int(usage.tokens) + (chars_in + chars_out) / 4
	var log: Array = usage.log
	log.append({"t": Time.get_datetime_string_from_system(false, true), "p": provider, "ok": ok, "ms": ms, "tok": (chars_in + chars_out) / 4})
	while log.size() > 8:
		log.remove_at(0)
	_queue_save()
	changed.emit("usage")


func requests_last_minute() -> int:
	var now := Time.get_ticks_msec() / 1000.0
	var n := 0
	for t in _recent:
		if now - t <= 60.0:
			n += 1
	return n


func reset_usage() -> void:
	usage = {"day": Time.get_date_string_from_system(), "today": 0, "total": 0, "tokens": 0, "log": []}
	_queue_save()
	changed.emit("usage")


func _roll_day() -> void:
	var today := Time.get_date_string_from_system()
	if str(usage.day) != today:
		usage.day = today
		usage.today = 0


# --- Persistence -------------------------------------------------------------------------

func _load() -> void:
	values = DEFAULTS.duplicate(true)
	if "--iw-autotest" in OS.get_cmdline_user_args():
		return
	var cfg := ConfigFile.new()
	var path := _path()
	if cfg.load(path) != OK:
		_first_run = true
		return
	for k: String in DEFAULTS:
		var v: Variant = cfg.get_value("prefs", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]) or (typeof(DEFAULTS[k]) == TYPE_FLOAT and typeof(v) == TYPE_INT):
			values[k] = v
	var u: Variant = cfg.get_value("usage", "data", {})
	if typeof(u) == TYPE_DICTIONARY:
		for k: String in usage:
			if u.has(k):
				usage[k] = u[k]
	values["gfx_tier"] = _matching_tier()


func _path() -> String:
	# Test runs keep their own file, like GameBridge's settings.
	return PATH + (".test-%d" % OS.get_process_id() if "--iw-autotest" in OS.get_cmdline_user_args() else "")


func _queue_save() -> void:
	if _save_pending:
		return
	_save_pending = true
	(func() -> void:
		_save_pending = false
		save_now()
	).call_deferred()


func save_now() -> void:
	var cfg := ConfigFile.new()
	for k: String in values:
		cfg.set_value("prefs", k, values[k])
	cfg.set_value("usage", "data", usage)
	cfg.save(_path())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and "--iw-autotest" in OS.get_cmdline_user_args():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path()))

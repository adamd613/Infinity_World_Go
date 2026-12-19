extends Node

var music_player: AudioStreamPlayer
var music_player_b: AudioStreamPlayer
var active_music_slot: int = 0
var music_tween: Tween = null
var narrator_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_cursor: int = 0

var sfx_streams: Dictionary = {}
var music_tracks: Dictionary = {}
var current_track_key: String = ""

var music_enabled: bool = true
var voice_enabled: bool = true
var music_volume: float = 0.70
var sfx_volume: float = 0.85
var voice_volume: float = 1.0

## From Prefs: a fixed track instead of following the scene, whether fights switch the music,
## and whether music and ambience dip while the narrator speaks.
var music_preset: String = "auto"
var dynamic_combat: bool = true
var narrator_ducking: bool = true
var _duck_db: float = 0.0
var _pitch_fx: AudioEffectPitchShift
const BUSES := ["Music", "SFX", "Voice", "Ambience"]
## Fixed tracks the player can pick in Settings > Audio.
const MUSIC_PRESETS := [["auto", "Follow the scene"], ["main", "Main theme"], ["crypt", "Sunken crypt"], ["camp", "Tavern and camp"], ["forest", "Whispering woods"], ["castle", "Abyssal court"], ["combat", "Tactical combat"], ["boss", "Boss battle"]]

const REALM_TRACKS := preload("res://scripts/RealmMusic.gd").TRACKS
var theme_scores := {}

const TRACK_PATHS := {
	"main": "res://assets/audio/soundtrack/01_main_theme.mp3",
	"crypt": "res://assets/audio/soundtrack/02_sunken_crypt.mp3",
	"ruins": "res://assets/audio/soundtrack/02_sunken_crypt.mp3",
	"camp": "res://assets/audio/soundtrack/03_tavern_camp.mp3",
	"tavern": "res://assets/audio/soundtrack/03_tavern_camp.mp3",
	"forest": "res://assets/audio/soundtrack/04_whispering_woods.mp3",
	"plains": "res://assets/audio/soundtrack/04_whispering_woods.mp3",
	"swamp": "res://assets/audio/soundtrack/04_whispering_woods.mp3",
	"castle": "res://assets/audio/soundtrack/05_abyssal_court.mp3",
	"volcano": "res://assets/audio/soundtrack/05_abyssal_court.mp3",
	"combat": "res://assets/audio/soundtrack/06_tactical_combat.mp3",
	"boss": "res://assets/audio/soundtrack/07_boss_battle.mp3",
}

const SFX_NAMES := [
	"SFX_UiClick",
	"SFX_Footstep",
	"SFX_SwordSwing",
	"SFX_HitImpact",
	"SFX_SpellCast",
	"SFX_SpellImpact",
	"SFX_HealChime",
	"SFX_DiceRoll",
	"SFX_DiceSuccess",
	"SFX_DiceFail",
	"SFX_RestCampfire",
]


func _ready() -> void:
	if _silent_test():
		AudioServer.set_bus_volume_db(0, -80.0)
	for bus_name: String in BUSES:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	_pitch_fx = AudioEffectPitchShift.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Voice"), _pitch_fx)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Voice"), 0, false)

	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -10.0
	music_player.bus = "Music"
	add_child(music_player)

	music_player_b = AudioStreamPlayer.new()
	music_player_b.volume_db = -60.0
	music_player_b.bus = "Music"
	add_child(music_player_b)

	narrator_player = AudioStreamPlayer.new()
	narrator_player.volume_db = 0.0
	narrator_player.bus = "Voice"
	add_child(narrator_player)

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		p.bus = "SFX"
		add_child(p)
		sfx_players.append(p)

	for sfx_name in SFX_NAMES:
		var path := "res://assets/audio/sfx/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			sfx_streams[sfx_name] = load(path)

	for key in TRACK_PATHS.keys():
		var path: String = TRACK_PATHS[key]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamMP3:
				stream.loop = true
			music_tracks[key] = stream
	for id: String in REALM_TRACKS:
		var score := load("res://assets/audio/realms/%s.ogg" % id) as AudioStreamOggVorbis
		if score:
			score.loop = true
			music_tracks[id] = score
			for theme: String in REALM_TRACKS[id].themes:
				theme_scores[theme] = id


func score_choices() -> Array:
	var choices := MUSIC_PRESETS.duplicate(true)
	for id: String in REALM_TRACKS:
		if music_tracks.has(id):
			choices.append([id, REALM_TRACKS[id].name])
	return choices


func track_label() -> String:
	if not music_enabled:
		return "Music off"
	if current_track_key in REALM_TRACKS:
		var track: Dictionary = REALM_TRACKS[current_track_key]
		return "%s · %d BPM" % [track.name, track.bpm]
	for preset in MUSIC_PRESETS:
		if preset[0] == current_track_key:
			return preset[1]
	return ""


func play_sfx(cue_name: String) -> void:
	if cue_name.is_empty():
		return
	var stream: AudioStream = sfx_streams.get(cue_name, null)
	if stream == null:
		return
	var player := sfx_players[sfx_cursor % sfx_players.size()]
	sfx_cursor += 1
	player.stream = stream
	player.pitch_scale = randf_range(0.96, 1.04) if cue_name == "SFX_Footstep" else 1.0
	player.play()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if not music_enabled:
		if music_tween and music_tween.is_valid():
			music_tween.kill()
		music_player.stop()
		music_player_b.stop()
		current_track_key = ""
	else:
		play_music_for_context("main")


func set_voice_enabled(enabled: bool) -> void:
	voice_enabled = enabled
	if not voice_enabled:
		GameBridge.narration.stop()


func _target_music_db() -> float:
	return -60.0 if music_volume <= 0.01 else linear_to_db(music_volume * 0.45)


func set_volumes(m_vol: float, s_vol: float, v_vol: float) -> void:
	music_volume = clampf(m_vol, 0.0, 1.0)
	sfx_volume = clampf(s_vol, 0.0, 1.0)
	voice_volume = clampf(v_vol, 0.0, 1.0)
	var cur_mp := music_player if active_music_slot == 0 else music_player_b
	if cur_mp and cur_mp.playing:
		cur_mp.volume_db = _target_music_db()
	if narrator_player:
		narrator_player.volume_db = -60.0 if voice_volume <= 0.01 else linear_to_db(voice_volume)
	for p in sfx_players:
		if is_instance_valid(p):
			p.volume_db = -60.0 if sfx_volume <= 0.01 else linear_to_db(sfx_volume * 0.65)


## Automated test runs are inaudible: they play in the background while people work (IW_AUTOTEST_SOUND=1 to hear
## them). The volume goes to -80 dB rather than muting, so audio keeps flowing and macOS doesn't nap the window.
func _silent_test() -> bool:
	return "--iw-autotest" in OS.get_cmdline_user_args() and OS.get_environment("IW_AUTOTEST_SOUND") != "1"


## Settings > Audio and Voice: master, effects, music choice, ducking, narrator pitch and rate.
func apply_prefs(p: Node) -> void:
	AudioServer.set_bus_mute(0, not bool(p.get_v("master_enabled")))
	AudioServer.set_bus_volume_db(0, -80.0 if _silent_test() else linear_to_db(maxf(0.001, float(p.get_v("master_volume")))))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), not bool(p.get_v("sfx_enabled")))
	narrator_ducking = bool(p.get_v("narrator_ducking"))
	var was_dynamic := dynamic_combat
	dynamic_combat = bool(p.get_v("music_dynamic_combat"))
	# Rate speeds the neural voice up or down; the pitch shift keeps its pitch where the slider says.
	var rate := clampf(float(p.get_v("voice_rate")), 0.6, 1.6)
	var pitch := clampf(float(p.get_v("voice_pitch")), 0.5, 1.5)
	narrator_player.pitch_scale = rate
	_pitch_fx.pitch_scale = clampf(pitch / rate, 0.5, 2.0)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Voice"), 0, absf(_pitch_fx.pitch_scale - 1.0) > 0.02)
	var preset := str(p.get_v("music_preset"))
	if preset != music_preset or was_dynamic != dynamic_combat:
		music_preset = preset
		if music_enabled and not current_track_key.is_empty():
			play_music_for_context(GameBridge.current_music_context() if GameBridge.has_method("current_music_context") else "main")


func _process(delta: float) -> void:
	var target := -9.0 if narrator_ducking and narrator_player and narrator_player.playing else 0.0
	if absf(_duck_db - target) < 0.05:
		return
	_duck_db = move_toward(_duck_db, target, delta * (30.0 if target < _duck_db else 8.0))
	for bus_name: String in ["Music", "Ambience"]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus_name), _duck_db)


func score_for(context_key: String) -> String:
	if music_preset != "auto" and music_tracks.has(music_preset):
		return music_preset
	var key := context_key.to_lower()
	if key in ["combat","boss"] and not dynamic_combat:
		key = str(GameBridge.game_state.get("scene", {}).get("theme", "crypt"))
	if theme_scores.has(key):
		return theme_scores[key]
	return key if music_tracks.has(key) else "crypt"


func play_music_for_context(context_key: String) -> void:
	if not music_enabled:
		return
	var resolved := score_for(context_key)
	var cur_mp := music_player if active_music_slot == 0 else music_player_b
	var next_slot := 1 - active_music_slot
	var next_mp := music_player if next_slot == 0 else music_player_b
	if cur_mp.playing and cur_mp.stream == music_tracks.get(resolved):
		current_track_key = resolved
		return
	var stream: AudioStream = music_tracks.get(resolved, null)
	if stream == null:
		return
	current_track_key = resolved
	var target_db := _target_music_db()

	if not cur_mp.playing:
		cur_mp.stream = stream
		cur_mp.volume_db = target_db
		cur_mp.play()
		return

	if music_tween and music_tween.is_valid():
		music_tween.kill()
	active_music_slot = next_slot
	next_mp.stream = stream
	next_mp.volume_db = -42.0
	next_mp.play()

	music_tween = create_tween()
	music_tween.set_parallel(true)
	music_tween.tween_property(cur_mp, "volume_db", -54.0, 0.85)
	music_tween.tween_property(next_mp, "volume_db", target_db, 0.85)
	music_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(cur_mp):
			cur_mp.stop()
	)


func play_narrator_wav(wav_bytes: PackedByteArray) -> bool:
	if not voice_enabled or wav_bytes.size() < 44:
		return false
	if wav_bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return false

	var offset: int = 12
	var sample_rate: int = 24000
	var channels: int = 1
	var bits_per_sample: int = 16
	var pcm_data := PackedByteArray()

	while offset + 8 <= wav_bytes.size():
		var chunk_id := wav_bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size: int = wav_bytes.decode_u32(offset + 4)
		var payload_start: int = offset + 8
		var payload_end: int = mini(wav_bytes.size(), payload_start + chunk_size)
		if chunk_id == "fmt " and chunk_size >= 16:
			channels = wav_bytes.decode_u16(payload_start + 2)
			sample_rate = wav_bytes.decode_u32(payload_start + 4)
			bits_per_sample = wav_bytes.decode_u16(payload_start + 14)
		elif chunk_id == "data":
			pcm_data = wav_bytes.slice(payload_start, payload_end)
			break
		offset = payload_start + chunk_size + (chunk_size & 1)

	if pcm_data.is_empty():
		return false

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample >= 16 else AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = (channels >= 2)
	stream.data = pcm_data

	narrator_player.stream = stream
	narrator_player.play()
	return true

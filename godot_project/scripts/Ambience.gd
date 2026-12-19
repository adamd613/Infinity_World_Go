extends Node
## Procedural ambience under the music: a looping bed per kind of place (dungeon draft, wind,
## forest air, surf, campfire, the void's shimmer, a town's murmur) and small detail sounds on top
## (drips, creaks, birdsong, crickets, crackles, gusts, bells). Everything is synthesized here,
## so there are no audio files to ship. Plays on the Ambience bus.

const RATE := 22050
const LOOP_SECS := 8.0
const FADE_SECS := 1.0

## Scene theme -> bed. Unlisted themes use the dungeon bed.
const BED_OF := {
	"crypt": "dungeon", "ruins": "dungeon", "sanguine": "dungeon", "cave": "dungeon",
	"plains": "wind", "mountain": "wind", "glacier": "wind", "desert": "wind", "dessert": "wind", "sky": "wind",
	"forest": "forest", "swamp": "forest", "island": "forest",
	"ocean": "water",
	"camp": "fire", "tavern": "fire", "volcano": "fire",
	"castle": "void", "abyssal": "void", "astral": "void", "space": "ship", "celestial": "void", "cyberpunk": "void",
	"city": "town", "village": "town", "steampunk": "town",
}
const DETAILS_OF := {
	"dungeon": ["drip", "drip", "creak", "rumble"],
	"wind": ["gust", "gust", "bird"],
	"forest": ["bird", "bird", "cricket", "rustle"],
	"ship": ["clink", "creak"],
	"water": ["gull", "wash"],
	"fire": ["crackle", "crackle", "crackle", "creak"],
	"void": ["shimmer", "rumble"],
	"town": ["bell", "clink", "bird"],
}
## Seconds between detail sounds, and bed gain, for each intensity.
const INTENSITY := {
	"subtle": {"gap": Vector2(7.0, 14.0), "gain": 0.6},
	"balanced": {"gap": Vector2(3.5, 8.0), "gain": 0.85},
	"immersive": {"gap": Vector2(1.5, 4.0), "gain": 1.0},
}

var bed_a: AudioStreamPlayer
var bed_b: AudioStreamPlayer
var _active := 0
var detail_players: Array[AudioStreamPlayer] = []
var _beds: Dictionary = {}
var _details: Dictionary = {}
var _building: Dictionary = {}
var _bed := ""
var _wanted := ""
var _enabled := true
var _details_on := true
var _volume := 0.55
var _intensity := "balanced"
var _next_detail := 3.0
var _poll := 0.0
var _tw: Tween


func _ready() -> void:
	bed_a = _player()
	bed_b = _player()
	for i in 3:
		detail_players.append(_player())


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ambience"
	p.volume_db = -80.0
	add_child(p)
	return p


func apply(prefs: Node) -> void:
	_enabled = bool(prefs.get_v("ambience_enabled"))
	_details_on = bool(prefs.get_v("ambience_details"))
	_volume = float(prefs.get_v("ambience_volume"))
	_intensity = str(prefs.get_v("ambience_intensity"))
	if not INTENSITY.has(_intensity):
		_intensity = "balanced"
	var cur := bed_a if _active == 0 else bed_b
	if not _enabled:
		bed_a.stop()
		bed_b.stop()
		_bed = ""
	elif cur.playing:
		cur.volume_db = _bed_db()


func _bed_db() -> float:
	var g := _volume * float(INTENSITY[_intensity].gain)
	return -80.0 if g <= 0.01 else linear_to_db(g * 0.5)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 1.0
		_wanted = _bed_for_state() if _enabled else ""
	if _wanted != _bed:
		_switch_to(_wanted)
	for key: String in _building.keys():
		if WorkerThreadPool.is_task_completed(_building[key]):
			WorkerThreadPool.wait_for_task_completion(_building[key])
			_building.erase(key)
	if _bed.is_empty() or not _details_on:
		return
	_next_detail -= delta
	if _next_detail <= 0.0:
		var gap: Vector2 = INTENSITY[_intensity].gap
		_next_detail = randf_range(gap.x, gap.y)
		_play_detail(DETAILS_OF[_bed][randi() % DETAILS_OF[_bed].size()])


func _bed_for_state() -> String:
	var gs: Dictionary = GameBridge.game_state
	if gs.is_empty() or not gs.has("scene"):
		return ""
	var scene: Dictionary = gs.get("scene", {})
	if bool(scene.get("isCamp", false)):
		return "fire"
	return BED_OF.get(str(scene.get("theme", "crypt")).to_lower(), "dungeon")


func _switch_to(bed: String) -> void:
	if bed.is_empty():
		_bed = ""
		_fade(null)
		return
	if not _beds.has(bed):
		if not _building.has(bed):
			_building[bed] = WorkerThreadPool.add_task(_build_bed.bind(bed))
		return
	_bed = bed
	_fade(_beds[bed])


func _fade(stream: AudioStream) -> void:
	var old := bed_a if _active == 0 else bed_b
	var nxt := bed_b if _active == 0 else bed_a
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(old, "volume_db", -80.0, 2.0)
	if stream:
		_active = 1 - _active
		nxt.stream = stream
		nxt.volume_db = -60.0
		nxt.play()
		_tw.tween_property(nxt, "volume_db", _bed_db(), 2.5)
	_tw.chain().tween_callback(old.stop)


func _play_detail(kind: String) -> void:
	if not _details.has(kind):
		_details[kind] = _make_detail(kind)
	for p in detail_players:
		if not p.playing:
			p.stream = _details[kind]
			p.pitch_scale = randf_range(0.9, 1.12)
			var g := _volume * float(INTENSITY[_intensity].gain) * randf_range(0.35, 0.8)
			p.volume_db = -80.0 if g <= 0.01 else linear_to_db(g)
			p.play()
			return


# --- Synthesis ---------------------------------------------------------------------------

## Builds one looping bed off the main thread; the stream is stored when done.
func _build_bed(bed: String) -> void:
	var n := int(LOOP_SECS * RATE)
	var f := int(FADE_SECS * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + f)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(bed)
	var brown := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	var a_low := _alpha(180.0)
	var a_mid := _alpha(900.0)
	var a_hi := _alpha(3200.0)
	for i in n + f:
		var t := float(i) / RATE
		var w := rng.randf() * 2.0 - 1.0
		brown = (brown + 0.02 * w) / 1.02
		lp1 += a_low * (w - lp1)
		lp2 += a_mid * (w - lp2)
		lp3 += a_hi * (w - lp3)
		var v := 0.0
		match bed:
			"dungeon":
				# A cold draft through stone. No pitched tone: a steady 55 Hz sine read as an electrical hum.
				v = (lp2 - lp1) * 0.45 * (0.75 + 0.25 * sin(TAU * 0.125 * t)) + brown * 1.3
			"wind":
				var swell := 0.55 + 0.45 * sin(TAU * 0.125 * t + sin(TAU * 0.25 * t))
				v = (lp2 - lp1) * 1.6 * swell + brown * 1.2
			"forest":
				v = (lp3 - lp2) * 0.5 * (0.7 + 0.3 * sin(TAU * 0.25 * t)) + brown * 1.4
			"ship":
				# Steady ventilation and a short pneumatic relay, without rhythmic surf.
				v = (lp2 - lp1) * 0.22 + lp1 * 0.38
				if t > 3.0 and t < 3.19:
					v += (lp3 - lp2) * 0.32 * exp(-22.0 * (t - 3.0))
			"water":
				var wave := pow(0.5 + 0.5 * sin(TAU * 0.125 * t), 3.0)
				v = (lp3 - lp1) * (0.25 + 1.1 * wave) + brown * 1.5
			"fire":
				v = brown * 2.6 + (lp2 - lp1) * 0.35 * (0.8 + 0.2 * sin(TAU * 0.5 * t))
			"void":
				v = (lp3 - lp2) * 0.35 * (0.5 + 0.5 * sin(TAU * 0.125 * t + sin(TAU * 0.25 * t))) + brown * 1.2
			"town":
				v = (lp2 - lp1) * 0.7 * (0.6 + 0.4 * sin(TAU * 0.375 * t) * sin(TAU * 0.25 * t)) + brown * 1.6
		raw[i] = v
	# Crossfade the tail into the head so the loop has no seam.
	for i in f:
		var k := float(i) / f
		raw[i] = raw[i] * k + raw[n + i] * (1.0 - k)
	raw.resize(n)
	var stream := _to_wav(raw, true)
	(func() -> void:
		_beds[bed] = stream
	).call_deferred()


func _make_detail(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	var dur := {"drip": 0.25, "creak": 0.7, "rumble": 2.2, "gust": 2.6, "bird": 0.6, "cricket": 0.5,
		"rustle": 0.8, "gull": 0.7, "wash": 2.4, "crackle": 0.12, "shimmer": 1.8, "bell": 2.0, "clink": 0.3}.get(kind, 0.5) as float
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var w := rng.randf() * 2.0 - 1.0
		var v := 0.0
		match kind:
			"drip":
				phase += TAU * lerpf(1900.0, 850.0, minf(1.0, u * 3.0)) / RATE
				v = sin(phase) * exp(-t * 28.0) * 0.6
			"creak":
				phase += TAU * (95.0 + 30.0 * sin(TAU * 3.0 * t)) / RATE
				v = (fmod(phase / TAU, 1.0) * 2.0 - 1.0) * sin(PI * u) * 0.22
				lp += _alpha(700.0) * (v - lp)
				v = lp
			"rumble":
				lp += _alpha(90.0) * (w - lp)
				v = lp * 2.5 * sin(PI * u)
			"gust":
				lp += _alpha(1400.0) * (w - lp)
				lp2 += _alpha(350.0) * (w - lp2)
				v = (lp - lp2) * 1.4 * pow(sin(PI * u), 2.0)
			"bird":
				var note := int(u * 4.0)
				var nu := fmod(u * 4.0, 1.0)
				phase += TAU * (2600.0 + 900.0 * nu + 250.0 * note) / RATE
				v = sin(phase) * sin(PI * nu) * (0.0 if note == 2 else 0.25)
			"cricket":
				phase += TAU * 4400.0 / RATE
				v = sin(phase) * (1.0 if fmod(t, 0.06) < 0.03 else 0.0) * sin(PI * u) * 0.18
			"rustle":
				lp += _alpha(4200.0) * (w - lp)
				lp2 += _alpha(1200.0) * (w - lp2)
				v = (lp - lp2) * (0.5 + 0.5 * sin(TAU * 11.0 * t)) * sin(PI * u) * 0.8
			"gull":
				phase += TAU * lerpf(1500.0, 1100.0, u) / RATE
				v = (sin(phase) + 0.4 * sin(phase * 2.0)) * sin(PI * minf(1.0, u * 1.4)) * 0.16
			"wash":
				lp += _alpha(2600.0) * (w - lp)
				lp2 += _alpha(300.0) * (w - lp2)
				v = (lp - lp2) * pow(sin(PI * u), 1.5) * 1.1
			"crackle":
				v = w * exp(-t * 60.0) * 0.8
			"shimmer":
				v = (sin(TAU * 880.0 * t) + 0.5 * sin(TAU * 1320.0 * t + sin(TAU * 5.0 * t))) * sin(PI * u) * 0.06
			"bell":
				v = (sin(TAU * 523.0 * t) + 0.5 * sin(TAU * 1307.0 * t) + 0.25 * sin(TAU * 1962.0 * t)) * exp(-t * 2.2) * 0.14
			"clink":
				v = (sin(TAU * 2350.0 * t) + 0.6 * sin(TAU * 3720.0 * t)) * exp(-t * 22.0) * 0.18
		out[i] = v
	return _to_wav(out, false)


func _alpha(fc: float) -> float:
	return 1.0 - exp(-TAU * fc / RATE)


func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var k := minf(1.0, 0.8 / peak) if loop else minf(1.0, 0.9 / peak)
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, int(clampf(samples[i] * k, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav

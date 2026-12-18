extends Node
## One owner for all speech, including previews and manual replays. A later request
## invalidates the network callback, the audio buffer and the subtitle callback together.
var serial := 0
var request: HTTPRequest
var progress := Callable()
var text := ""
var speaker := {}
var fetched := 0
var played := 0
var current_end := 0
var ready_audio := PackedByteArray()
var system := false
var deadline := 0
## The opening sentence, synthesized while the reply is still streaming in, so the voice is ready
## the moment the words go up (the voice service takes a few seconds per clip).
var pre_key := ""
var pre_audio := PackedByteArray()
var pre_request: HTTPRequest
var pre_waiting := false
## This reply's first clip is the prefetched one, still on its way.
var awaiting_pre := false

func _ready() -> void:
	set_process(false)
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_BOUNDARY, _boundary)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _ended)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _ended)

func stop() -> void:
	serial += 1
	awaiting_pre = false
	set_process(false)
	if is_instance_valid(request):
		request.cancel_request()
		request.queue_free()
	request = null
	if system:
		DisplayServer.tts_stop()
	system = false
	AudioManager.narrator_player.stop()
	ready_audio = PackedByteArray()
	text = ""
	var old := progress
	progress = Callable()
	if old.is_valid():
		old.call(-1)

func speak(body: String, who: Dictionary, update: Callable) -> void:
	stop()
	text = body.strip_edges()
	progress = update
	if text.is_empty() or not AudioManager.voice_enabled:
		stop()
		return
	speaker = who
	fetched = 0
	played = 0
	current_end = 0
	system = str(Prefs.get_v("tts_engine")) == "system"
	if system:
		if not GameBridge._speak_system(text, serial):
			stop()
		return
	set_process(true)
	_fetch()

func _boundary(pos: int, id: int) -> void:
	if system and serial == id and progress.is_valid():
		var end := text.find(" ", pos)
		progress.call(text.length() if end < 0 else end)

func _ended(id: int) -> void:
	if system and serial == id:
		system = false
		stop()

## Start with a short sentence and prepare one clip ahead. Only finalized subtitle
## text goes to the voice service, never provisional stream tokens or choice labels.
static func next_end(body: String, start: int) -> int:
	if start == 0:
		var first := first_sentence_end(body)
		if first > 0:
			return first
	var limit := 260 if start == 0 else 700
	if body.length() - start <= limit:
		return body.length()
	var cut := start + limit
	for i in range(cut, start + 45, -1):
		if body[i] in [" ", "\n"] and body[i-1] in [".", "!", "?", "”", '"']:
			return i + 1
	var space := body.rfind(" ", cut)
	return space + 1 if space > start else cut

## End of the opening sentence (a short first clip starts speaking sooner), or 0 if there is none yet.
static func first_sentence_end(body: String) -> int:
	var n := mini(body.length(), 170)
	for i in range(24, n):
		if body[i - 1] in [".", "!", "?", "”", '"'] and (i == body.length() or body[i] in [" ", "\n"]):
			if body[i - 1] in ["”", '"'] and i >= 2 and not body[i - 2] in [".", "!", "?", ","]:
				continue
			return i
	return 0


static func speech_key(t: String) -> String:
	var out := ""
	for ch in t.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


## Starts synthesizing a reply's first sentence before the reply has finished arriving.
func prefetch(opening: String) -> void:
	var key := speech_key(opening)
	if key.length() < 12 or key == pre_key or not AudioManager.voice_enabled or system:
		return
	if str(Prefs.get_v("tts_engine")) == "system":
		return
	if is_instance_valid(pre_request):
		pre_request.cancel_request()
		pre_request.queue_free()
	pre_key = key
	pre_audio = PackedByteArray()
	pre_waiting = true
	var req := HTTPRequest.new()
	req.timeout = 45.0
	add_child(req)
	pre_request = req
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, bytes: PackedByteArray) -> void:
		req.queue_free()
		if pre_request != req:
			return
		pre_request = null
		pre_waiting = false
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			pre_audio = bytes
		else:
			pre_key = ""
	)
	var payload := {"text":opening.strip_edges(), "voice":GameBridge.selected_tts_voice, "speaker":GameBridge.tts_speaker_for(GameBridge.last_presentation)}
	if req.request(GameBridge.SERVER_URL + "/api/tts", GameBridge._build_headers("/api/tts"), HTTPClient.METHOD_POST, JSON.stringify(payload)) != OK:
		req.queue_free()
		pre_request = null
		pre_waiting = false
		pre_key = ""


func _fetch() -> void:
	if fetched >= text.length():
		return
	var end := next_end(text, fetched)
	# The opening clip may already be on its way from the stream.
	if fetched == 0 and not pre_key.is_empty() and speech_key(text.substr(0, end)) == pre_key:
		var ticket0 := serial
		deadline = Time.get_ticks_msec() + 45000
		if not pre_audio.is_empty():
			ready_audio = pre_audio
			fetched = end
			pre_audio = PackedByteArray()
			pre_key = ""
			return
		if pre_waiting and is_instance_valid(pre_request):
			awaiting_pre = true
			pre_request.request_completed.connect(func(_r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
				# Runs after the prefetch handler above (connected first), which stored the audio.
				if ticket0 != serial:
					return
				awaiting_pre = false
				if not pre_audio.is_empty():
					ready_audio = pre_audio
					fetched = end
					pre_audio = PackedByteArray()
					pre_key = ""
				else:
					_fetch()
			)
			return
	var payload := {"text":text.substr(fetched, end - fetched), "voice":GameBridge.selected_tts_voice, "speaker":speaker}
	var ticket := serial
	request = HTTPRequest.new()
	request.max_redirects = 0
	request.timeout = 45.0
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
		if ticket != serial:
			return
		request.queue_free()
		request = null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			ready_audio = bytes
			fetched = end
	)
	if request.request(GameBridge.SERVER_URL + "/api/tts", GameBridge._build_headers("/api/tts"), HTTPClient.METHOD_POST, JSON.stringify(payload)) != OK:
		request.queue_free()
		request = null
	deadline = Time.get_ticks_msec() + 12000

func _process(_delta: float) -> void:
	var player := AudioManager.narrator_player
	if player.playing:
		var ratio := clampf(player.get_playback_position() / maxf(0.01, player.stream.get_length()), 0, 1)
		if progress.is_valid():
			progress.call(played + int((current_end - played) * ratio))
		return
	if played < current_end:
		played = current_end
		deadline = Time.get_ticks_msec() + 12000
		if progress.is_valid():
			progress.call(played)
	if not ready_audio.is_empty():
		current_end = fetched
		var audio := ready_audio
		ready_audio = PackedByteArray()
		if AudioManager.play_narrator_wav(audio):
			_fetch()
			return
	if (request == null and not awaiting_pre) or Time.get_ticks_msec() >= deadline:
		stop()

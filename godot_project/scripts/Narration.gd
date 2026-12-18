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

func _ready() -> void:
	set_process(false)
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_BOUNDARY, _boundary)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _ended)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _ended)

func stop() -> void:
	serial += 1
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
	var limit := 260 if start == 0 else 700
	if body.length() - start <= limit:
		return body.length()
	var cut := start + limit
	for i in range(cut, start + 45, -1):
		if body[i] in [" ", "\n"] and body[i-1] in [".", "!", "?", "”", '"']:
			return i + 1
	var space := body.rfind(" ", cut)
	return space + 1 if space > start else cut

func _fetch() -> void:
	if fetched >= text.length():
		return
	var end := next_end(text, fetched)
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
	if request == null or Time.get_ticks_msec() >= deadline:
		stop()

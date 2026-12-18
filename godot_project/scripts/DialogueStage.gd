class_name DialogueStage
extends Control
## BG3-style presentation of DM text.
##  ambient   - subtitle above the action bar that fades on its own; play never stops
##  narration - subtitle that lingers; after a reading pause the choices slide up with a reply box
##  dialogue / event - letterboxed conversation: speaker name, numbered choices, Leave always available

signal choice_made(message: String)
signal leave_requested
## The ✕ in a conversation: the HUD asks whether to walk away.
signal close_requested
signal dismissed

const READ_CHARS_PER_SEC := 70.0
const BODY_PX := 19
## Soft parchment yellow: easier on the eyes than pure white, still readable over any scene.
const SUBTITLE_TEXT := Color(0.95, 0.89, 0.70, 1.0)
## Extra space between the subtitles and the bottom bar, so they clear the hints and dock above it.
const LIFT := 72.0
## Short lines (combat beats, system notes) stack this deep before the oldest drops off.
const FEED_LINES := 3

var mode: String = ""
var bottom_margin: float = 150.0

var bar_top: ColorRect
var bar_bottom: ColorRect
var panel: PanelContainer
var speaker_lbl: Label
var body_lbl: RichTextLabel
var choices_box: VBoxContainer
var input_row: HBoxContainer
var input_edit: LineEdit
var hint_lbl: Label
var close_btn: Button
var head: HBoxContainer

var _reveal_tw: Tween
var _fade_tw: Tween
var _bars_tw: Tween
var _pending_options: Array = []
var _serial: int = 0
var _waiting: bool = false
## True while a DM reply streams in; _stream_shown is how many characters are revealed so far.
var _streaming: bool = false
var _stream_shown: float = 0.0
var _feed: Array[String] = []
var _text_scale: float = 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	bar_top = _make_bar(0.0)
	bar_bottom = _make_bar(1.0)

	# BG3-style subtitles: no box, white text with a dark outline so it reads over any scene.
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.visible = false
	add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	head = HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(head)
	speaker_lbl = Label.new()
	speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speaker_lbl.add_theme_font_override("font", UIStyle.font_cinzel_bold())
	speaker_lbl.add_theme_font_size_override("font_size", 15)
	speaker_lbl.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	_outline(speaker_lbl, 5)
	head.add_child(speaker_lbl)
	# A small ✕ to walk away from a conversation (it asks first); shown only in conversations.
	close_btn = Button.new()
	close_btn.text = "✕"
	close_btn.flat = true
	close_btn.visible = false
	close_btn.tooltip_text = "Leave the conversation (Esc)"
	close_btn.add_theme_font_size_override("font_size", 18)
	close_btn.add_theme_color_override("font_color", UIStyle.GOLD_PRIMARY)
	close_btn.add_theme_color_override("font_hover_color", UIStyle.GOLD_LIGHT)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(_on_close_pressed)
	head.add_child(close_btn)

	body_lbl = RichTextLabel.new()
	body_lbl.bbcode_enabled = true
	body_lbl.fit_content = true
	body_lbl.scroll_active = false
	body_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	body_lbl.add_theme_font_override("normal_font", UIStyle.font_body())
	body_lbl.add_theme_font_size_override("normal_font_size", BODY_PX)
	body_lbl.add_theme_font_size_override("bold_font_size", BODY_PX)
	body_lbl.add_theme_font_size_override("italics_font_size", BODY_PX)
	body_lbl.add_theme_color_override("default_color", SUBTITLE_TEXT)
	body_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	body_lbl.add_theme_constant_override("outline_size", 6)
	body_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	body_lbl.add_theme_constant_override("shadow_offset_x", 0)
	body_lbl.add_theme_constant_override("shadow_offset_y", 2)
	body_lbl.add_theme_constant_override("shadow_outline_size", 8)
	body_lbl.add_theme_constant_override("line_separation", 3)
	body_lbl.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			skip_reveal()
	)
	vb.add_child(body_lbl)

	# Choices sit in a narrower column under the line, like BG3's reply list.
	var choices_wrap := CenterContainer.new()
	vb.add_child(choices_wrap)
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 2)
	choices_wrap.add_child(choices_box)

	input_row = HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 6)
	input_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(input_row)
	input_edit = LineEdit.new()
	input_edit.custom_minimum_size.x = 420
	input_edit.placeholder_text = "Say or do something else..."
	input_edit.add_theme_font_override("font", UIStyle.font_body())
	input_edit.add_theme_color_override("font_color", SUBTITLE_TEXT)
	input_edit.add_theme_color_override("font_placeholder_color", Color(0.85, 0.86, 0.9, 0.55))
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0, 0, 0, 0.38)
	field.border_width_bottom = 1
	field.border_color = Color(UIStyle.GOLD_PRIMARY, 0.45)
	field.content_margin_left = 10
	field.content_margin_right = 10
	field.content_margin_top = 5
	field.content_margin_bottom = 5
	field.corner_radius_top_left = 4
	field.corner_radius_top_right = 4
	input_edit.add_theme_stylebox_override("normal", field)
	var field_focus := field.duplicate() as StyleBoxFlat
	field_focus.border_color = UIStyle.GOLD_LIGHT
	field_focus.bg_color = Color(0, 0, 0, 0.5)
	input_edit.add_theme_stylebox_override("focus", field_focus)
	input_edit.text_submitted.connect(func(_t: String) -> void: _submit_input())
	input_row.add_child(input_edit)
	var send := Button.new()
	send.text = "Send"
	UIStyle.style_button_gold(send)
	send.pressed.connect(_submit_input)
	input_row.add_child(send)

	hint_lbl = Label.new()
	hint_lbl.add_theme_font_override("font", UIStyle.font_body())
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.85, 0.86, 0.9, 0.7))
	_outline(hint_lbl, 4)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint_lbl)

	get_viewport().size_changed.connect(_layout)
	_layout()


func _make_bar(edge: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0.92)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_right = 1.0
	r.anchor_top = edge
	r.anchor_bottom = edge
	r.offset_left = 0.0
	r.offset_right = 0.0
	r.offset_top = 0.0
	r.offset_bottom = 0.0
	add_child(r)
	return r


func is_conversation() -> bool:
	return mode == "dialogue" or mode == "event"


func is_showing() -> bool:
	return panel.visible


func is_streaming() -> bool:
	return _streaming


## Shows the DM's reply as it streams in, before the final text and choices arrive.
## `tag` is the reply's presentation tag ({mode, speaker}) once the server has seen it.
func stream_text(text: String, tag: Dictionary, in_combat: bool) -> void:
	if text.is_empty():
		if _streaming:
			body_lbl.text = ""
			_stream_shown = 0.0
		return
	if not _streaming:
		_streaming = true
		_serial += 1
		_waiting = false
		_stream_shown = 0.0
		if _fade_tw:
			_fade_tw.kill()
		if _reveal_tw:
			_reveal_tw.kill()
		if not is_conversation():
			mode = "ambient" if in_combat else "narration"
		var speaker := str(tag.get("speaker", ""))
		panel.modulate.a = 1.0
		panel.visible = true
		if not is_conversation() or not speaker.is_empty():
			speaker_lbl.text = speaker.to_upper()
		head.visible = not speaker.is_empty()
		_clear_choices()
		input_row.visible = false
		hint_lbl.text = ""
	# Hold the words until the whole reply is in: then they are laid out once, in their final
	# place, and fill in word by word. Streaming them in made rows appear and push the text up.
	body_lbl.text = ""
	hint_lbl.text = "…"
	_layout.call_deferred()


## Whether the DM's words will be read aloud: then subtitles wait for the voice and keep pace with it.
func _voice_sync() -> bool:
	return AudioManager.voice_enabled and bool(Prefs.get_v("auto_read_dm")) and not GameBridge.instant_text


var _voice_wait_serial: int = -1
var _voice_len: float = 0.0
var _voice_chars: int = 0


func _ready_voice_hook() -> void:
	if not AudioManager.narrator_started.is_connected(_on_narrator_started):
		AudioManager.narrator_started.connect(_on_narrator_started)


func _on_narrator_started(seconds: float, spoken_chars: int) -> void:
	_voice_len = seconds
	_voice_chars = spoken_chars
	if _voice_wait_serial == _serial:
		_voice_wait_serial = -1
		_start_reveal(_serial, seconds, spoken_chars)


## Long narration stays a subtitle: at most this many lines show, scrolling on as the words come.
const MAX_BODY_LINES := 4
var _body_clamped := false
var _page_top := -1


func _clamp_body() -> void:
	if not panel.visible:
		return
	var lines := body_lbl.get_line_count()
	if lines <= MAX_BODY_LINES:
		if _body_clamped:
			_body_clamped = false
			body_lbl.fit_content = true
			body_lbl.scroll_active = false
			body_lbl.custom_minimum_size.y = 0
		return
	var line_h := float(body_lbl.get_content_height()) / maxf(1.0, float(lines))
	if not _body_clamped:
		_body_clamped = true
		body_lbl.fit_content = false
		body_lbl.scroll_active = true
		body_lbl.custom_minimum_size.y = ceilf(line_h * MAX_BODY_LINES) + 4.0
		body_lbl.get_v_scroll_bar().modulate.a = 0.0  # wheel-scrollable, no bar
		_layout.call_deferred()
	# Turn the page when the words reach the end of it: whole pages, never a creeping scroll.
	if body_lbl.visible_ratio < 1.0:
		var shown := body_lbl.visible_characters
		if shown < 0:
			shown = body_lbl.get_total_character_count()
		var cur := body_lbl.get_character_line(maxi(0, shown - 1))
		var page_top := (cur / MAX_BODY_LINES) * MAX_BODY_LINES
		if page_top != _page_top:
			_page_top = page_top
			body_lbl.scroll_to_line(page_top)


func _process(_delta: float) -> void:
	_clamp_body()


## Shows one DM reply. `options` come from Main._split_choices (tag, desc).
func present(body: String, options: Array, pres_mode: String, speaker: String) -> void:
	var streamed_chars := _stream_shown if _streaming else 0.0
	_streaming = false
	_stream_shown = 0.0
	_serial += 1
	_waiting = false
	var was_conv := is_conversation()
	mode = pres_mode
	if _fade_tw:
		_fade_tw.kill()
	panel.modulate.a = 1.0
	panel.visible = true
	speaker_lbl.text = speaker.to_upper()
	close_btn.visible = is_conversation()
	head.visible = not speaker.is_empty() or is_conversation()
	var bb := _md_to_bbcode(body)
	body_lbl.text = "[center]%s[/center]" % bb
	_page_top = -1
	body_lbl.scroll_to_line(0)
	_feed.clear()
	_pending_options = options.duplicate()
	if is_conversation() and not _has_leave(_pending_options):
		_pending_options.append({"tag": "Leave", "desc": "End the conversation.", "local": true})
	_clear_choices()
	input_row.visible = false
	hint_lbl.text = ""
	if is_conversation() != was_conv:
		_set_bars(is_conversation())
	_layout()

	# Typewriter reveal, then a short reading pause before the choices.
	body_lbl.visible_characters = -1
	if _reveal_tw:
		_reveal_tw.kill()
	_ready_voice_hook()
	var serial := _serial
	var voiced := _voice_sync() and (mode != "ambient" or GameBridge.speech_coming)
	GameBridge.speech_coming = false
	if voiced:
		# Wait for the narrator's voice, then reveal the words at its pace. If no voice comes
		# (an error, or speech switched off), show the text after a short wait anyway.
		body_lbl.visible_ratio = 0.0
		hint_lbl.text = "…"
		_voice_wait_serial = serial
		get_tree().create_timer(8.0).timeout.connect(func() -> void:
			if _voice_wait_serial == serial and serial == _serial:
				_voice_wait_serial = -1
				_start_reveal(serial, 0.0, 0)
		)
		_layout.call_deferred()
		return
	var chars := body_lbl.get_total_character_count()
	# Carry on from where the streamed preview had got to, instead of retyping it.
	var start_ratio := clampf(streamed_chars / maxf(1.0, float(chars)), 0.0, 1.0)
	body_lbl.visible_ratio = start_ratio
	var dur := clampf((chars - streamed_chars) / READ_CHARS_PER_SEC, 0.2 if start_ratio > 0.0 else 0.4, 5.0)
	if GameBridge.instant_text:
		dur = 0.05
	_reveal_tw = create_tween()
	_reveal_tw.tween_property(body_lbl, "visible_ratio", 1.0, dur)
	_reveal_tw.tween_callback(func() -> void: _after_reveal(serial))
	_layout.call_deferred()


## Reveals the words in step with the voice: the part it reads over the clip's length, any
## unread remainder (long replies are cut for speech) at reading speed after it.
func _start_reveal(serial: int, voice_secs: float, spoken_chars: int) -> void:
	if serial != _serial:
		return
	hint_lbl.text = ""
	if _reveal_tw:
		_reveal_tw.kill()
	var chars := body_lbl.get_total_character_count()
	var dur := clampf(chars / READ_CHARS_PER_SEC, 0.4, 5.0)
	if voice_secs > 0.0:
		var rate := maxf(4.0, float(maxi(1, mini(spoken_chars if spoken_chars > 0 else chars, chars))) / maxf(0.5, voice_secs * 0.95))
		dur = clampf(float(chars) / rate, 0.4, 60.0)
	body_lbl.visible_ratio = 0.0
	_reveal_tw = create_tween()
	_reveal_tw.tween_property(body_lbl, "visible_ratio", 1.0, dur)
	_reveal_tw.tween_callback(func() -> void: _after_reveal(serial))


func skip_reveal() -> void:
	if _voice_wait_serial == _serial:
		# Clicked through before the voice began: show the words now.
		_voice_wait_serial = -1
		hint_lbl.text = ""
		body_lbl.visible_ratio = 1.0
		_after_reveal(_serial, true)
		return
	if _reveal_tw and _reveal_tw.is_running():
		_reveal_tw.kill()
		body_lbl.visible_ratio = 1.0
		_after_reveal(_serial, true)


func _after_reveal(serial: int, skipped: bool = false) -> void:
	if serial != _serial:
		return
	body_lbl.visible_ratio = 1.0
	if mode == "ambient":
		var words := body_lbl.get_parsed_text().split(" ", false).size()
		_fade_out_after(clampf(words * 0.3, 3.5, 10.0))
		return
	var pause := 0.0 if skipped else (0.9 if is_conversation() else 1.4)
	get_tree().create_timer(pause).timeout.connect(func() -> void:
		if serial == _serial:
			_show_choices()
	)


func _show_choices() -> void:
	_clear_choices()
	var n := 0
	for opt: Dictionary in _pending_options:
		n += 1
		var tag := str(opt.get("tag", ""))
		var desc := str(opt.get("desc", ""))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", UIStyle.font_body())
		btn.add_theme_font_size_override("font_size", roundi(16.0 * _text_scale))
		btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		btn.add_theme_constant_override("outline_size", 5)
		btn.custom_minimum_size.x = _choice_width()
		var is_check := "DC" in tag
		var tag_txt := "" if tag in ["Dialogue", "Choice", "Action", "Freeform Action"] else "[%s] " % tag
		btn.text = "%d.  %s%s" % [n, tag_txt, desc]
		if is_check:
			# BG3-style: who rolls, with what bonus, and the odds, before committing.
			var pv := GameBridge.check_preview(tag)
			if not pv.is_empty():
				btn.text += "   (%+d%s · %d%%)" % [int(pv.bonus), "+d4" if pv.guided else "", roundi(float(pv.chance) * 100.0)]
				btn.tooltip_text = "%s rolls d20 %+d%s against DC %d: about %d%% to succeed." % [pv.name, int(pv.bonus), " + Guidance d4" if pv.guided else "", int(pv.dc), roundi(float(pv.chance) * 100.0)]
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0, 0, 0, 0)
		normal.content_margin_left = 6
		normal.content_margin_top = 3
		normal.content_margin_bottom = 3
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0, 0, 0, 0.42)
		hover.border_width_left = 2
		hover.border_color = UIStyle.GOLD_LIGHT
		hover.corner_radius_top_left = 4
		hover.corner_radius_bottom_left = 4
		hover.corner_radius_top_right = 4
		hover.corner_radius_bottom_right = 4
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover)
		btn.add_theme_color_override("font_color", Color("f0bc66") if is_check else (Color(0.8, 0.82, 0.88) if opt.get("local", false) else SUBTITLE_TEXT))
		btn.add_theme_color_override("font_hover_color", UIStyle.GOLD_LIGHT)
		var o := opt
		btn.pressed.connect(func() -> void: _pick(o))
		btn.modulate.a = 0.0
		choices_box.add_child(btn)
		var tw := create_tween()
		tw.tween_interval(0.05 * n)
		tw.tween_property(btn, "modulate:a", 1.0, 0.22)
	input_row.visible = true
	hint_lbl.text = "1-%d choose  ·  Enter to type  ·  Esc to %s" % [n, "leave" if is_conversation() else "dismiss"] if n > 0 else "Enter to type  ·  Esc to dismiss"
	_layout()


func _pick(opt: Dictionary) -> void:
	if _waiting:
		return
	if opt.get("local", false):
		leave_requested.emit()
		return
	AudioManager.play_sfx("SFX_UiClick")
	choice_made.emit("[%s] %s" % [str(opt.get("tag", "")), str(opt.get("desc", ""))])


func _submit_input() -> void:
	var t := input_edit.text.strip_edges()
	if t.is_empty() or _waiting:
		return
	input_edit.text = ""
	input_edit.release_focus()
	choice_made.emit(t)


## Shown while the DM answers a choice made in this panel.
func show_waiting(player_line: String) -> void:
	_serial += 1
	_waiting = true
	_clear_choices()
	input_row.visible = false
	if is_conversation():
		body_lbl.text = "[i][color=#9aa3b5]%s[/color][/i]\n\n[color=#9aa3b5]…[/color]" % _md_to_bbcode(player_line)
		body_lbl.visible_ratio = 1.0
		hint_lbl.text = ""
	else:
		hide_now()


func open_input() -> void:
	if panel.visible and input_row.visible:
		input_edit.grab_focus()
		return
	_serial += 1
	mode = "input"
	if _fade_tw:
		_fade_tw.kill()
	panel.modulate.a = 1.0
	panel.visible = true
	speaker_lbl.text = "WHAT DO YOU DO?"
	head.visible = true
	body_lbl.text = ""
	_clear_choices()
	input_row.visible = true
	hint_lbl.text = "Enter to send  ·  Esc to cancel"
	_layout()
	input_edit.grab_focus()


func choose_index(i: int) -> bool:
	if i < 0 or i >= choices_box.get_child_count():
		return false
	(choices_box.get_child(i) as Button).pressed.emit()
	return true


## Ends any presentation. Conversation exit is Main's job (camera, HUD), via leave_requested.
func hide_now() -> void:
	_streaming = false
	_serial += 1
	_waiting = false
	if is_conversation():
		_set_bars(false)
	mode = ""
	if _reveal_tw:
		_reveal_tw.kill()
	if _fade_tw:
		_fade_tw.kill()
	if panel.visible:
		_fade_tw = create_tween()
		_fade_tw.tween_property(panel, "modulate:a", 0.0, 0.2)
		_fade_tw.tween_callback(func() -> void: panel.visible = false)
	input_edit.release_focus()


func _on_close_pressed() -> void:
	if is_conversation():
		close_requested.emit()
	else:
		hide_now()
		dismissed.emit()


func _fade_out_after(secs: float) -> void:
	if _fade_tw:
		_fade_tw.kill()
	var serial := _serial
	_fade_tw = create_tween()
	_fade_tw.tween_interval(secs)
	_fade_tw.tween_property(panel, "modulate:a", 0.0, 0.8)
	_fade_tw.tween_callback(func() -> void:
		if serial == _serial:
			panel.visible = false
			mode = ""
	)


func _set_bars(on: bool) -> void:
	if _bars_tw:
		_bars_tw.kill()
	var h := get_viewport_rect().size.y * 0.085 if on else 0.0
	_bars_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	_bars_tw.tween_property(bar_top, "offset_bottom", h, 0.45)
	_bars_tw.tween_property(bar_bottom, "offset_top", -h, 0.45)
	_bars_tw.chain().tween_callback(_layout)


func _layout() -> void:
	hint_lbl.visible = not hint_lbl.text.is_empty()
	var vp := get_viewport_rect().size
	var w := clampf(vp.x * 0.56, 560.0, 980.0)
	panel.custom_minimum_size.x = w
	panel.offset_left = -w * 0.5
	panel.offset_right = w * 0.5
	var bottom := bottom_margin + LIFT
	if is_conversation():
		bottom = vp.y * 0.085 + 18.0
	# Bottom-anchored and growing upward, so the panel always fits its content.
	panel.offset_bottom = -bottom
	panel.offset_top = -bottom


func _choice_width() -> float:
	return clampf(get_viewport_rect().size.x * 0.4, 460.0, 700.0)


static func _outline(l: Label, px: int) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", px)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 2)


## A short line from outside the DM's reply (a combat beat, a system note): shown as a fading
## subtitle that stacks with the last few, and never over narration that is waiting for a choice.
func show_line(text: String, color: Color = Color(0, 0, 0, 0)) -> void:
	var t := text.strip_edges()
	if t.is_empty() or _streaming or _waiting or (_reveal_tw and _reveal_tw.is_running()):
		return
	if panel.visible and mode != "ambient" and mode != "":
		return
	var bb := _md_to_bbcode(t.replace("\n", " "))
	if color.a > 0.0:
		bb = "[color=#%s]%s[/color]" % [color.to_html(false), bb]
	if not (panel.visible and mode == "ambient" and not head.visible):
		_feed.clear()
	_feed.append(bb)
	while _feed.size() > FEED_LINES:
		_feed.remove_at(0)
	_serial += 1
	mode = "ambient"
	if _reveal_tw:
		_reveal_tw.kill()
	if _fade_tw:
		_fade_tw.kill()
	panel.modulate.a = 1.0
	panel.visible = true
	head.visible = false
	_clear_choices()
	input_row.visible = false
	hint_lbl.text = ""
	body_lbl.text = "[center]%s[/center]" % "\n".join(_feed)
	body_lbl.visible_ratio = 1.0
	_layout()
	_fade_out_after(clampf(t.split(" ", false).size() * 0.3, 3.0, 7.0))


func _clear_choices() -> void:
	for c in choices_box.get_children():
		choices_box.remove_child(c)
		c.queue_free()


func _has_leave(options: Array) -> bool:
	for o: Dictionary in options:
		var t := (str(o.get("tag", "")) + " " + str(o.get("desc", ""))).to_lower()
		if t.begins_with("leave") or "[leave" in t or "end the conversation" in t or t.begins_with("goodbye"):
			return true
	return false


static func _md_to_bbcode(t: String) -> String:
	var s := t.replace("[", "[lb]")
	var bold := RegEx.new()
	bold.compile(r"\*\*(.+?)\*\*")
	s = bold.sub(s, "[b]$1[/b]", true)
	var ital := RegEx.new()
	ital.compile(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])")
	s = ital.sub(s, "[i]$1[/i]", true)
	return s.replace("\n\n\n", "\n\n").strip_edges()


## Subtitle size from Settings > Accessibility (1.0 is the normal 16 px body).
func apply_text_scale(k: float) -> void:
	_text_scale = k
	var body_px := roundi(float(BODY_PX) * k)
	for key: String in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		body_lbl.add_theme_font_size_override(key, body_px)
	speaker_lbl.add_theme_font_size_override("font_size", roundi(15.0 * k))
	_layout.call_deferred()


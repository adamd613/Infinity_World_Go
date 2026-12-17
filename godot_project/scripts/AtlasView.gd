class_name AtlasView
extends Control
## A hand-drawn style atlas: the places you've been, joined in the order you travelled, plus the
## places the World Bible speaks of that you haven't found yet. Pins are buttons; the caller decides
## what pressing one does.

signal place_pressed(place: Dictionary)

## Each place: {name, kind ("here" | "visited" | "rumored"), detail, id (scene id for visited)}.
var places: Array = []
var _pins: Array[Button] = []
var _pos: Array[Vector2] = []


func _init() -> void:
	custom_minimum_size = Vector2(0, 330)
	clip_contents = true
	resized.connect(_layout)


func set_places(list: Array) -> void:
	places = list
	for p in _pins:
		p.queue_free()
	_pins.clear()
	for i in range(places.size()):
		var pl: Dictionary = places[i]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = str(pl.get("name", "?"))
		b.tooltip_text = str(pl.get("detail", ""))
		b.add_theme_font_size_override("font_size", 13 if pl.get("kind") != "rumored" else 12)
		var col := Color(1.0, 0.88, 0.5) if pl.get("kind") == "here" else (Color(0.93, 0.86, 0.72) if pl.get("kind") == "visited" else Color(0.72, 0.66, 0.56))
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.75))
		b.pressed.connect(func() -> void: place_pressed.emit(pl))
		add_child(b)
		_pins.append(b)
	_layout()


static func _hash01(s: String, salt: int) -> float:
	return float(absi(hash(s + str(salt))) % 10007) / 10007.0


func _layout() -> void:
	_pos.clear()
	var w := maxf(size.x, 200.0)
	var h := maxf(size.y, 200.0)
	var travelled: Array[int] = []
	for i in range(places.size()):
		if places[i].get("kind") != "rumored":
			travelled.append(i)
	_pos.resize(places.size())
	# The road you travelled winds from left to right through the middle band.
	for j in range(travelled.size()):
		var t := (float(j) + 0.5) / float(maxi(1, travelled.size()))
		var nm := str(places[travelled[j]].get("name", ""))
		_pos[travelled[j]] = Vector2(lerpf(0.12, 0.88, t) * w, (0.42 + (_hash01(nm, 1) - 0.5) * 0.34) * h)
	# Rumored places sit off the road, scattered by name so they stay put between visits.
	for i in range(places.size()):
		if places[i].get("kind") != "rumored":
			continue
		var nm := str(places[i].get("name", ""))
		var top := _hash01(nm, 2) < 0.5
		_pos[i] = Vector2((0.1 + _hash01(nm, 3) * 0.8) * w, (0.16 if top else 0.8) * h + (_hash01(nm, 4) - 0.5) * 0.12 * h)
	# Push overlapping pins apart.
	for _iter in range(30):
		for a in range(_pos.size()):
			for b in range(a + 1, _pos.size()):
				var d := _pos[b] - _pos[a]
				if absf(d.x) < 120.0 and absf(d.y) < 38.0:
					var push := Vector2(signf(d.x) if absf(d.x) > 0.01 else 1.0, signf(d.y) if absf(d.y) > 0.01 else 1.0) * 3.0
					_pos[a] -= push
					_pos[b] += push
		for k in range(_pos.size()):
			_pos[k] = _pos[k].clamp(Vector2(60, 26), Vector2(w - 60, h - 26))
	for i in range(_pins.size()):
		var b := _pins[i]
		b.reset_size()
		b.position = _pos[i] + Vector2(-b.size.x * 0.5, 9)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.16, 0.13, 0.10, 0.96))
	draw_rect(r.grow(-6), Color(0.55, 0.44, 0.28, 0.5), false, 1.5)
	# Faint contour lines for a cartographer's feel.
	for i in range(7):
		var y := size.y * (0.1 + 0.13 * i)
		var pts := PackedVector2Array()
		for sx in range(0, int(size.x) + 24, 24):
			pts.append(Vector2(sx, y + sin(float(sx) * 0.013 + i * 1.7) * 9.0))
		if pts.size() >= 2:  # a collapsed panel has no width to draw across
			draw_polyline(pts, Color(0.45, 0.36, 0.24, 0.16), 1.0)
	if _pos.size() != places.size():
		return
	# The road, in the order you travelled.
	var prev := Vector2.INF
	for i in range(places.size()):
		if places[i].get("kind") == "rumored":
			continue
		if prev != Vector2.INF:
			draw_dashed_line(prev, _pos[i], Color(0.86, 0.68, 0.36, 0.75), 2.0, 7.0)
		prev = _pos[i]
	for i in range(places.size()):
		var kind := str(places[i].get("kind", ""))
		var p := _pos[i]
		match kind:
			"here":
				draw_circle(p, 10.0, Color(1.0, 0.82, 0.35, 0.25))
				draw_circle(p, 6.5, Color(1.0, 0.84, 0.4))
				draw_arc(p, 9.5, 0, TAU, 24, Color(1.0, 0.92, 0.6), 1.5)
			"visited":
				draw_circle(p, 5.5, Color(0.86, 0.72, 0.46))
				draw_arc(p, 5.5, 0, TAU, 20, Color(0.3, 0.22, 0.12), 1.2)
			_:
				draw_arc(p, 5.0, 0, TAU, 20, Color(0.72, 0.62, 0.48, 0.8), 1.4)
				draw_string(get_theme_default_font(), p + Vector2(-3.5, 4.5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.72, 0.62, 0.48, 0.9))
	var legend := "●  Visited     ○  Spoken of in rumor     Click a place to travel"
	draw_string(get_theme_default_font(), Vector2(14, size.y - 10), legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.75, 0.66, 0.5, 0.8))

extends Control
class_name EmberBackdrop

var embers: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i in range(42):
		embers.append({
			"x": randf(),
			"y": randf(),
			"r": randf_range(1.4, 3.6),
			"vy": randf_range(0.025, 0.068),
			"vx": randf_range(-0.010, 0.014),
			"phase": randf() * TAU,
			"warm": randf() < 0.72,
		})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var t := Time.get_ticks_msec() * 0.001
	for e: Dictionary in embers:
		e["y"] = float(e["y"]) - float(e["vy"]) * delta
		e["x"] = float(e["x"]) + (float(e["vx"]) + sin(t * 1.4 + float(e["phase"])) * 0.008) * delta
		if float(e["y"]) < -0.05:
			e["y"] = 1.05
			e["x"] = randf()
	queue_redraw()


func _draw() -> void:
	var sz := size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var t := Time.get_ticks_msec() * 0.001
	for e: Dictionary in embers:
		var px := float(e["x"]) * sz.x
		var py := float(e["y"]) * sz.y
		var rad := float(e["r"])
		var pulse := 0.55 + 0.45 * sin(t * 3.1 + float(e["phase"]))
		var edge_fade := clampf(minf(float(e["y"]) * 4.5, (1.0 - float(e["y"])) * 4.0), 0.0, 1.0)
		var alpha := pulse * edge_fade * 0.72
		var col := Color(0.98, 0.76, 0.28, alpha) if bool(e["warm"]) else Color(0.92, 0.34, 0.20, alpha * 0.85)
		draw_circle(Vector2(px, py), rad * 2.1, Color(col.r, col.g, col.b, alpha * 0.18))
		draw_circle(Vector2(px, py), rad, col)

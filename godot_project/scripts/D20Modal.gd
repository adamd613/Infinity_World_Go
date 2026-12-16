extends Control
class_name D20Modal

var panel: PanelContainer
var title_lbl: Label
var breakdown_lbl: Label
var outcome_lbl: Label
var reroll_btn: Button
var continue_btn: Button

var vp: SubViewport
var die_pivot: Node3D
var die_mesh_inst: MeshInstance3D
var die_mat: StandardMaterial3D
var face_num_lbl: Label

var is_animating: bool = false
var anim_elapsed: float = 0.0
var anim_duration: float = 1.15
var next_face_flip: float = 0.0
var final_die: int = 17
var final_total: int = 20
var final_dc: int = 14
var final_success: bool = true
var breakdown_final: String = ""
var reroll_allowed: bool = false
var start_rot: Vector3 = Vector3.ZERO
var target_rot: Vector3 = Vector3.ZERO


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.035, 0.72)
	add_child(dim)

	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(420, 440)
	panel.offset_left = -210
	panel.offset_top = -220
	panel.offset_right = 210
	panel.offset_bottom = 220
	UIStyle.style_ornate_panel(panel, true, 10)
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.apply_cinzel_heading(title_lbl, 17, UIStyle.GOLD_LIGHT)
	vbox.add_child(title_lbl)

	# 3D Icosahedron SubViewport Container + Overlaid Crisp Rolled Face Number
	var stage_holder := Control.new()
	stage_holder.custom_minimum_size = Vector2(215, 215)
	stage_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(stage_holder)

	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	stage_holder.add_child(svc)

	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(215, 215)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)
	_build_3d_icosahedron_scene()

	face_num_lbl = Label.new()
	face_num_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	face_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face_num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIStyle.apply_cinzel_heading(face_num_lbl, 46, Color(0.99, 0.97, 0.90))
	face_num_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05))
	face_num_lbl.add_theme_constant_override("outline_size", 8)
	stage_holder.add_child(face_num_lbl)

	var break_card := PanelContainer.new()
	break_card.add_theme_stylebox_override("panel", UIStyle.make_panel_box(UIStyle.OBSIDIAN_DEEP, UIStyle.GOLD_DIM, 6, 1, 0))
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 10)
	bm.add_theme_constant_override("margin_right", 10)
	bm.add_theme_constant_override("margin_top", 6)
	bm.add_theme_constant_override("margin_bottom", 6)
	break_card.add_child(bm)
	breakdown_lbl = Label.new()
	breakdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	breakdown_lbl.add_theme_color_override("font_color", UIStyle.TEXT_PARCHMENT)
	breakdown_lbl.add_theme_font_size_override("font_size", 14)
	bm.add_child(breakdown_lbl)
	vbox.add_child(break_card)

	outcome_lbl = Label.new()
	outcome_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.apply_cinzel_heading(outcome_lbl, 18, UIStyle.GOLD_LIGHT)
	vbox.add_child(outcome_lbl)

	reroll_btn = Button.new()
	reroll_btn.text = "★ Spend Inspiration to Reroll"
	UIStyle.style_button_gold(reroll_btn)
	reroll_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		var prior := GameBridge.last_roll
		GameBridge.send_action("reroll_inspiration", {
			"rollLabel": prior.get("label", "Check"),
			"rollModifier": prior.get("modifier", 0),
			"rollDc": prior.get("dc", 12),
			"rollKind": prior.get("kind", "check"),
		})
	)
	vbox.add_child(reroll_btn)

	continue_btn = Button.new()
	continue_btn.text = "Continue →"
	continue_btn.custom_minimum_size = Vector2(0, 38)
	UIStyle.style_button_primary_crimson(continue_btn)
	continue_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		accept_result()
	)
	vbox.add_child(continue_btn)


func accept_result() -> void:
	if GameBridge.is_busy:
		return
	UIStyle.fade_out(self)
	GameBridge.accept_check()


func _build_3d_icosahedron_scene() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.0, 3.15)
	cam.fov = 38.0
	vp.add_child(cam)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.48, 0.58)
	e.ambient_light_energy = 1.15
	env.environment = e
	vp.add_child(env)

	var key := DirectionalLight3D.new()
	key.position = Vector3(2.2, 2.8, 3.2)
	key.light_energy = 2.4
	key.look_at_from_position(Vector3(2.2, 2.8, 3.2), Vector3.ZERO, Vector3.UP)
	vp.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.8, -1.5, 2.2)
	rim.light_color = Color(0.95, 0.78, 0.35)
	rim.light_energy = 3.2
	vp.add_child(rim)

	die_pivot = Node3D.new()
	vp.add_child(die_pivot)

	var phi := (1.0 + sqrt(5.0)) * 0.5
	var raw_v := [
		Vector3(-1,  phi, 0), Vector3( 1,  phi, 0), Vector3(-1, -phi, 0), Vector3( 1, -phi, 0),
		Vector3( 0, -1,  phi), Vector3( 0,  1,  phi), Vector3( 0, -1, -phi), Vector3( 0,  1, -phi),
		Vector3( phi, 0, -1), Vector3( phi, 0,  1), Vector3(-phi, 0, -1), Vector3(-phi, 0,  1),
	]
	var verts: Array[Vector3] = []
	for v in raw_v:
		verts.append(v.normalized())

	var faces := [
		[0,11,5], [0,5,1], [0,1,7], [0,7,10], [0,10,11],
		[1,5,9], [5,11,4], [11,10,2], [10,7,6], [7,1,8],
		[3,9,4], [3,4,2], [3,2,6], [3,6,8], [3,8,9],
		[4,9,5], [2,4,11], [6,2,10], [8,6,7], [9,8,1],
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var a := verts[f[0]]
		var b := verts[f[1]]
		var c := verts[f[2]]
		var n := (c - a).cross(b - a).normalized()
		if n.dot((a + b + c) / 3.0) < 0.0:
			n = -n
			var tmp := b; b = c; c = tmp
		st.set_normal(n); st.add_vertex(a)
		st.set_normal(n); st.add_vertex(b)
		st.set_normal(n); st.add_vertex(c)
	var ico_mesh := st.commit()

	die_mat = StandardMaterial3D.new()
	die_mat.albedo_color = Color(0.14, 0.24, 0.36)
	die_mat.metallic = 0.38
	die_mat.roughness = 0.26
	die_mat.emission_enabled = true
	die_mat.emission = Color(0.10, 0.26, 0.42)
	die_mat.emission_energy_multiplier = 0.55

	die_mesh_inst = MeshInstance3D.new()
	die_mesh_inst.mesh = ico_mesh
	die_mesh_inst.material_override = die_mat
	die_pivot.add_child(die_mesh_inst)

	var st_edges := SurfaceTool.new()
	st_edges.begin(Mesh.PRIMITIVE_LINES)
	var seen_edges := {}
	for f in faces:
		for k in range(3):
			var i0: int = f[k]
			var i1: int = f[(k + 1) % 3]
			var edge_key := "%d_%d" % [mini(i0, i1), maxi(i0, i1)]
			if not seen_edges.has(edge_key):
				seen_edges[edge_key] = true
				st_edges.add_vertex(verts[i0] * 1.006)
				st_edges.add_vertex(verts[i1] * 1.006)
	var edge_inst := MeshInstance3D.new()
	edge_inst.mesh = st_edges.commit()
	var edge_mat := StandardMaterial3D.new()
	edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_mat.albedo_color = Color(0.98, 0.85, 0.48)
	edge_inst.material_override = edge_mat
	die_pivot.add_child(edge_inst)


func show_roll(roll: Dictionary, instant: bool = false) -> void:
	var who := str(roll.get("actorName", "Hero")).to_upper()
	var skill := str(roll.get("label", roll.get("kind", "Check"))).to_upper()
	var modifier := int(roll.get("modifier", 0))
	final_total = int(roll.get("total", 0))
	final_die = final_total - modifier
	final_dc = int(roll.get("dc", 12))
	final_success = bool(roll.get("success", final_total >= final_dc))

	title_lbl.text = "%s · %s" % [who, skill]
	var mod_sign := "+" if modifier >= 0 else ""
	var dice: Array = roll.get("dice", []) if typeof(roll.get("dice")) == TYPE_ARRAY else []
	var nat_txt := str(final_die)
	if dice.size() > 1:
		nat_txt = "%d (%s)" % [final_die, ", ".join(dice.map(func(d: Variant) -> String: return str(int(d))))]
	breakdown_final = "Natural %s  %s%d Mod  =  Total %d   |   Target DC %d" % [nat_txt, mod_sign, modifier, final_total, final_dc]
	# Keep the result hidden until the die lands.
	breakdown_lbl.text = "%s%d Mod   |   Target DC %d" % [mod_sign, modifier, final_dc] if not instant else breakdown_final
	outcome_lbl.text = "FATE CASTING..."
	outcome_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)

	var insp := int(GameBridge.game_state.get("inspiration", 0))
	reroll_allowed = not GameBridge.pending_check.is_empty() and insp > 0 and not final_success and roll.get("kind") == "check"
	reroll_btn.visible = false
	reroll_btn.text = "★ Spend Inspiration to Reroll (%d Left)" % insp

	start_rot = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	target_rot = Vector3(TAU * 2.0 + 0.18, TAU * 2.5 + 0.25, TAU * 1.0)
	anim_elapsed = anim_duration if instant else 0.0
	next_face_flip = 0.0
	is_animating = not instant
	UIStyle.fade_in(self)

	if instant:
		_finish_landing()
	else:
		AudioManager.play_sfx("SFX_DiceRoll")


func _process(delta: float) -> void:
	if not visible:
		return
	if not is_animating:
		die_pivot.rotation.y += delta * 0.45
		return

	anim_elapsed += delta
	var t := clampf(anim_elapsed / anim_duration, 0.0, 1.0)
	var ease_t := 1.0 - pow(1.0 - t, 3.0)

	die_pivot.rotation = start_rot.lerp(target_rot, ease_t)
	var bounce_y := absf(sin(t * PI * 3.0)) * (1.0 - t) * 0.35
	die_pivot.position.y = bounce_y
	die_pivot.scale = Vector3.ONE * (0.85 + 0.15 * ease_t)

	if anim_elapsed >= next_face_flip:
		next_face_flip = anim_elapsed + lerpf(0.045, 0.14, t)
		face_num_lbl.text = str(randi_range(1, 20))

	if t >= 1.0:
		is_animating = false
		_finish_landing()
		AudioManager.play_sfx("SFX_DiceSuccess" if final_success else "SFX_DiceFail")


func _finish_landing() -> void:
	face_num_lbl.text = str(final_die)
	breakdown_lbl.text = breakdown_final
	reroll_btn.visible = reroll_allowed
	die_pivot.position.y = 0.0
	die_pivot.rotation = Vector3(0.18, 0.25, 0.0)
	die_pivot.scale = Vector3.ONE * 1.18
	var tw := create_tween()
	tw.tween_property(die_pivot, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if final_die == 20:
		die_mat.albedo_color = Color(0.82, 0.62, 0.14)
		die_mat.emission = Color(0.95, 0.75, 0.20)
		outcome_lbl.text = "✦ CRITICAL SUCCESS!"
		outcome_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.34))
	elif final_die == 1 or not final_success:
		die_mat.albedo_color = Color(0.55, 0.12, 0.14)
		die_mat.emission = Color(0.75, 0.16, 0.18)
		outcome_lbl.text = "✖ CRITICAL FAILURE" if final_die == 1 else "✖ CHECK FAILED"
		outcome_lbl.add_theme_color_override("font_color", Color(0.96, 0.42, 0.42))
	else:
		die_mat.albedo_color = Color(0.10, 0.45, 0.32)
		die_mat.emission = Color(0.18, 0.72, 0.48)
		outcome_lbl.text = "✔ CHECK SUCCEEDED"
		outcome_lbl.add_theme_color_override("font_color", Color(0.42, 0.95, 0.65))

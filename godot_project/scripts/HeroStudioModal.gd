extends Control
class_name HeroStudioModal

signal studio_closed

const CLASS_MODELS := {
	"vanguard": "brannoc_ironvow",
	"shadowblade": "sable_wren",
	"arcanist": "ilyra_vey",
	"warden": "oswin_thale",
	"ranger": "kaelan_bramblethorne",
	"bard": "lyra_featherquill",
	"warlock": "malakor_the_bound",
	"monk": "master_jian",
}

const ORIGIN_KEYS := [
	"exiled_noble",
	"ashwaste_survivor",
	"wandering_scholar",
	"street_shadow",
	"temple_foundling",
	"pit_fighter",
]

const PRESETS := [
	{"title": "Sunken Crypt", "theme": "crypt", "text": "You descend into the Sunken Crypt of Ash where ancient bone guardians stir beneath cold stone sarcophagi."},
	{"title": "Whispering Woods", "theme": "forest", "text": "Mist curls between ancient blackwood oaks while corrupt fey totems hum softly in the gloom."},
	{"title": "Cinder Tavern", "theme": "tavern", "text": "Sparks drift from the hearth of the Weary Ember Inn as hushed mercenaries eye a sealed relic chest."},
	{"title": "Sanguine Court", "theme": "castle", "text": "Crimson banners hang above wet marble flagstones inside the high inquisitor's dusk citadel."},
	{"title": "Abyssal Rift", "theme": "volcano", "text": "Basalt spires crackle over lakes of molten obsidian where fiendish scouts muster before a fractured gate."},
]

var vp: SubViewport
var preview_pivot: Node3D
var drag_preview: bool = false
var summary_lbl: Label
var vault_opt: OptionButton

var bio_edit := LineEdit.new()
var pronouns := LineEdit.new()
var livery := ColorPickerButton.new()
var frame := OptionButton.new()
const FRAMES := ["average", "slender", "muscular", "bulky"]
var name_edit: LineEdit
var class_opt: OptionButton
var race_opt: OptionButton
var origin_opt: OptionButton
var level_spin: SpinBox
var points_lbl: Label
var attr_labels: Dictionary = {}
var attrs: Dictionary = {"might": 14, "agility": 12, "resilience": 13, "intellect": 10, "awareness": 12, "presence": 12}

var title_edit: LineEdit
var theme_label: Label
var selected_theme: String = "crypt"
var premise_edit: TextEdit
var status_lbl: Label


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.035, 0.76)
	add_child(dim)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -480
	card.offset_top = -315
	card.offset_right = 480
	card.offset_bottom = 315
	UIStyle.style_ornate_panel(card, true, 10)
	add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 10)
	margin.add_child(outer_v)

	# Header
	var hdr := HBoxContainer.new()
	outer_v.add_child(hdr)
	var title := Label.new()
	title.text = "FORGE HERO & ARCHITECT REALM"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.apply_cinzel_heading(title, 22, UIStyle.GOLD_LIGHT)
	hdr.add_child(title)
	var xbtn := Button.new()
	xbtn.text = "✕"
	xbtn.pressed.connect(func() -> void: close_studio())
	hdr.add_child(xbtn)

	# 2-Column Body
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	outer_v.add_child(cols)

	# Left Column: Live 3D Studio
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(320, 0)
	left_v.add_theme_constant_override("separation", 8)
	cols.add_child(left_v)

	var stage_panel := PanelContainer.new()
	stage_panel.custom_minimum_size = Vector2(325, 370)
	UIStyle.style_ornate_panel(stage_panel, true, 8)
	stage_panel.gui_input.connect(_on_stage_input)
	left_v.add_child(stage_panel)

	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_panel.add_child(svc)

	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(320, 365)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)
	_build_3d_studio_stage()

	summary_lbl = Label.new()
	summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.94))
	summary_lbl.add_theme_font_size_override("font_size", 13)
	left_v.add_child(summary_lbl)

	var vault_row := HBoxContainer.new()
	vault_row.add_theme_constant_override("separation", 6)
	left_v.add_child(vault_row)
	vault_opt = OptionButton.new()
	vault_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vault_row.add_child(vault_opt)
	var load_v_btn := Button.new()
	load_v_btn.text = "Load"
	load_v_btn.pressed.connect(_on_load_vault_hero)
	vault_row.add_child(load_v_btn)
	var save_v_btn := Button.new()
	save_v_btn.text = "Save Hero"
	save_v_btn.pressed.connect(_on_save_vault_hero)
	vault_row.add_child(save_v_btn)

	# Right Column: Builder & AI Premise
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	cols.add_child(right_v)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 8)
	right_v.add_child(id_row)
	name_edit = LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text = "Brannoc Ironvow"
	name_edit.placeholder_text = "Hero Name"
	name_edit.text_changed.connect(func(_t: String) -> void: _update_summary())
	id_row.add_child(name_edit)

	var lv_lbl := Label.new()
	lv_lbl.text = "Lv:"
	id_row.add_child(lv_lbl)
	level_spin = SpinBox.new()
	level_spin.min_value = 1
	level_spin.max_value = 8
	level_spin.value = 1
	id_row.add_child(level_spin)

	var cr_row := HBoxContainer.new()
	cr_row.add_theme_constant_override("separation", 8)
	right_v.add_child(cr_row)
	class_opt = OptionButton.new()
	class_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for cls: String in ["Vanguard", "Shadowblade", "Arcanist", "Warden", "Ranger", "Bard", "Warlock", "Monk"]:
		class_opt.add_item(cls)
	class_opt.item_selected.connect(func(_idx: int) -> void: _reload_preview_model())
	cr_row.add_child(class_opt)

	race_opt = OptionButton.new()
	race_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for rc: String in ["Human", "Elf", "Dwarf", "Halfling", "Tiefling", "Dragonborn", "Orc", "Gnome"]:
		race_opt.add_item(rc)
	race_opt.item_selected.connect(func(_idx: int) -> void: _reload_preview_model())
	cr_row.add_child(race_opt)

	origin_opt = OptionButton.new()
	origin_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for orig: String in ORIGIN_KEYS:
		origin_opt.add_item(orig.replace("_", " ").capitalize())
	origin_opt.item_selected.connect(func(_idx: int) -> void: _update_summary())
	cr_row.add_child(origin_opt)

	var story := HBoxContainer.new()
	right_v.add_child(story)
	pronouns.text = "they/them"
	pronouns.custom_minimum_size.x = 104
	pronouns.placeholder_text = "Pronouns"
	story.add_child(pronouns)
	bio_edit.placeholder_text = "Backstory, ideals or a secret for the DM"
	bio_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_child(bio_edit)
	for shape in FRAMES:
		frame.add_item(str(shape).capitalize())
	frame.item_selected.connect(func(_i: int) -> void: _reload_preview_model())
	story.add_child(frame)
	livery.color = Color.WHITE
	livery.edit_alpha = false
	livery.custom_minimum_size.x = 46
	livery.tooltip_text = "Choose a character tint"
	livery.popup_closed.connect(_reload_preview_model)
	story.add_child(livery)

	# 27-Point-Buy Attributes
	var attr_hdr := HBoxContainer.new()
	right_v.add_child(attr_hdr)
	var a_title := Label.new()
	a_title.text = "ATTRIBUTES (27 POINT BUY)"
	a_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.apply_cinzel_heading(a_title, 13, UIStyle.GOLD_PRIMARY)
	attr_hdr.add_child(a_title)
	points_lbl = Label.new()
	attr_hdr.add_child(points_lbl)

	var attr_grid := GridContainer.new()
	attr_grid.columns = 3
	attr_grid.add_theme_constant_override("h_separation", 10)
	attr_grid.add_theme_constant_override("v_separation", 6)
	right_v.add_child(attr_grid)
	for ak: String in ["might", "agility", "resilience", "intellect", "awareness", "presence"]:
		var box := HBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kl := Label.new()
		kl.text = ak.to_upper().substr(0, 3)
		kl.custom_minimum_size = Vector2(36, 0)
		box.add_child(kl)
		var mbtn := Button.new()
		mbtn.text = "-"
		mbtn.pressed.connect(func() -> void: _adjust_attr(ak, -1))
		box.add_child(mbtn)
		var vl := Label.new()
		vl.custom_minimum_size = Vector2(62, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(vl)
		attr_labels[ak] = vl
		var pbtn := Button.new()
		pbtn.text = "+"
		pbtn.pressed.connect(func() -> void: _adjust_attr(ak, 1))
		box.add_child(pbtn)
		attr_grid.add_child(box)

	# Realm Presets + Spark Buttons
	var preset_row := HFlowContainer.new()
	preset_row.add_theme_constant_override("h_separation", 6)
	preset_row.add_theme_constant_override("v_separation", 4)
	right_v.add_child(preset_row)
	for p: Dictionary in PRESETS:
		var pb := Button.new()
		pb.text = str(p["title"])
		var p_title: String = str(p["title"])
		var p_theme: String = str(p["theme"])
		var p_text: String = str(p["text"])
		pb.pressed.connect(func() -> void:
			title_edit.text = p_title
			selected_theme = p_theme
			theme_label.text = "Biome: %s" % p_theme.to_upper()
			premise_edit.text = p_text
		)
		preset_row.add_child(pb)

	var spark_row := HBoxContainer.new()
	spark_row.add_theme_constant_override("separation", 8)
	right_v.add_child(spark_row)
	title_edit = LineEdit.new()
	title_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_edit.text = "The Sunken Crypt"
	title_edit.placeholder_text = "Realm Title"
	spark_row.add_child(title_edit)
	theme_label = Label.new()
	theme_label.text = "Biome: CRYPT"
	spark_row.add_child(theme_label)
	var spark_btn := Button.new()
	spark_btn.text = "✦ Spark Idea"
	UIStyle.style_button_gold(spark_btn)
	spark_btn.pressed.connect(func() -> void:
		status_lbl.text = "Summoning premise spark from AI DM..."
		GameBridge.request_generate_premise(premise_edit.text, "standard")
	)
	spark_row.add_child(spark_btn)
	var silly_btn := Button.new()
	silly_btn.text = "✦ Silly"
	silly_btn.pressed.connect(func() -> void:
		status_lbl.text = "Summoning chaotic comedy spark..."
		GameBridge.request_generate_premise(premise_edit.text, "silly")
	)
	spark_row.add_child(silly_btn)

	premise_edit = TextEdit.new()
	premise_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	premise_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	premise_edit.text = PRESETS[0]["text"]
	right_v.add_child(premise_edit)
	premise_edit.text_changed.connect(func() -> void:
		selected_theme = "premise_driven"
		theme_label.text = "DM chooses biome"
	)

	status_lbl = Label.new()
	status_lbl.add_theme_color_override("font_color", Color(0.65, 0.85, 0.95))
	status_lbl.add_theme_font_size_override("font_size", 12)
	right_v.add_child(status_lbl)

	# Bottom Row
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	outer_v.add_child(foot)
	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(func() -> void: close_studio())
	foot.add_child(cancel_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var begin_btn := Button.new()
	begin_btn.text = "✦ BEGIN ADVENTURE"
	begin_btn.custom_minimum_size = Vector2(220, 40)
	UIStyle.style_button_primary_crimson(begin_btn)
	begin_btn.pressed.connect(_on_begin_pressed)
	foot.add_child(begin_btn)

	GameBridge.busy_changed.connect(func(busy: bool) -> void:
		begin_btn.disabled = busy
		spark_btn.disabled = busy
		silly_btn.disabled = busy
	)
	GameBridge.status_changed.connect(func(message: String) -> void:
		if visible:
			status_lbl.text = message
	)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameBridge.premise_generated.connect(func(d: Dictionary) -> void:
		if d.has("protagonistName"):
			name_edit.text = str(d.protagonistName)
			_update_summary()
		if d.has("title"):
			title_edit.text = str(d.get("title", ""))
		if d.has("theme"):
			selected_theme = str(d.get("theme", "crypt")).to_lower()
			theme_label.text = "Biome: %s" % selected_theme.to_upper()
		if d.has("text"):
			premise_edit.text = str(d.get("text", ""))
		status_lbl.text = "AI Dungeon Master generated '%s'." % title_edit.text
	)

	_refresh_attr_ui()
	_refresh_vault_dropdown()
	_reload_preview_model()


func open_studio() -> void:
	UIStyle.fade_in(self)
	_refresh_vault_dropdown()
	_reload_preview_model()


func close_studio() -> void:
	UIStyle.fade_out(self)
	studio_closed.emit()


func select_class_by_name(cls_name: String) -> void:
	for i in range(class_opt.item_count):
		if class_opt.get_item_text(i).to_lower() == cls_name.to_lower():
			class_opt.select(i)
			_reload_preview_model()
			return


func _build_3d_studio_stage() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.25, 3.15)
	cam.look_at_from_position(Vector3(0.0, 1.25, 3.15), Vector3(0.0, 0.87, 0.0), Vector3.UP)
	cam.fov = 41.0
	vp.add_child(cam)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.15, 0.18, 0.235)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.32, 0.35, 0.45)
	e.ambient_light_energy = 1.05
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	vp.add_child(env)

	var key := DirectionalLight3D.new()
	key.light_energy = 2.0
	key.look_at_from_position(Vector3(2.0, 3.2, 3.0), Vector3(0.0, 0.9, 0.0), Vector3.UP)
	vp.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.8, 2.0, -1.6)
	rim.light_color = Color(1.0, 0.68, 0.30)
	rim.light_energy = 3.8
	vp.add_child(rim)

	# Circular Stone Pedestal
	var ped := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.78
	cm.bottom_radius = 0.88
	cm.height = 0.14
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.18, 0.19, 0.24)
	pmat.roughness = 0.82
	cm.material = pmat
	ped.mesh = cm
	ped.position.y = -0.07
	vp.add_child(ped)

	preview_pivot = Node3D.new()
	vp.add_child(preview_pivot)


func _reload_preview_model() -> void:
	if preview_pivot == null:
		return
	for c in preview_pivot.get_children():
		c.queue_free()

	var cls := class_opt.get_item_text(class_opt.selected).to_lower()
	var model_id: String = CLASS_MODELS.get(cls, "brannoc_ironvow")
	var path := "res://assets/overrides/%s.glb" % model_id
	if ResourceLoader.exists(path):
		var packed: Variant = load(path)
		if packed is PackedScene:
			var inst := (packed as PackedScene).instantiate()
			preview_pivot.rotation.y = 0.0
			preview_pivot.add_child(inst)
			# Normalize model cleanly to 1.75m centered on pedestal
			var min_y := 99999.0
			var max_y := -99999.0
			var meshes := inst.find_children("*", "MeshInstance3D", true, false)
			for m in meshes:
				if m is MeshInstance3D and (m as MeshInstance3D).mesh != null:
					var aabb := (m as MeshInstance3D).get_aabb()
					var xf: Transform3D = inst.global_transform.affine_inverse() * (m as Node3D).global_transform
					for i in range(8):
						var pt := xf * aabb.get_endpoint(i)
						min_y = minf(min_y, pt.y)
						max_y = maxf(max_y, pt.y)
			var raw_h := max_y - min_y
			if raw_h > 0.1 and raw_h < 50.0:
				var sf := 1.78 / raw_h
				inst.scale = UnitController.body_scale(FRAMES[frame.selected]) * sf
				UnitController.apply_tint(inst, livery.color)
				inst.position.y = -min_y * sf

			var players := inst.find_children("*", "AnimationPlayer", true, false)
			if not players.is_empty():
				var ap := players[0] as AnimationPlayer
				var standing := model_id + "_idle"
				if ap.has_animation(standing):
					ap.get_animation(standing).loop_mode = Animation.LOOP_LINEAR
					ap.play(standing)
					ap.advance(0.0)
	_update_summary()


func _process(delta: float) -> void:
	if visible and preview_pivot != null and not drag_preview:
		preview_pivot.rotation.y += delta * 0.45


func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			drag_preview = mb.pressed
	elif event is InputEventMouseMotion and drag_preview and preview_pivot != null:
		preview_pivot.rotation.y += (event as InputEventMouseMotion).relative.x * 0.015


func _point_cost(score: int) -> int:
	if score <= 13:
		return score - 8
	if score == 14:
		return 7
	return 9


func _points_remaining() -> int:
	var spent := 0
	for ak: String in attrs.keys():
		spent += _point_cost(int(attrs[ak]))
	return 27 - spent


func _adjust_attr(key_name: String, delta_val: int) -> void:
	var cur := int(attrs.get(key_name, 10))
	var next_val := clampi(cur + delta_val, 8, 15)
	if next_val == cur:
		return
	var cost_diff := _point_cost(next_val) - _point_cost(cur)
	if cost_diff > _points_remaining():
		return
	attrs[key_name] = next_val
	_refresh_attr_ui()


func _refresh_attr_ui() -> void:
	var rem := _points_remaining()
	points_lbl.text = "Remaining: %d / 27" % rem
	points_lbl.modulate = Color(0.45, 0.92, 0.62) if rem == 0 else Color(0.95, 0.85, 0.52)
	for ak: String in attr_labels.keys():
		var val := int(attrs.get(ak, 10))
		var mod := floori((val - 10) / 2.0)
		var lbl := attr_labels[ak] as Label
		lbl.text = "%d (%s%d)" % [val, "+" if mod >= 0 else "", mod]


func _update_summary() -> void:
	var cls := class_opt.get_item_text(class_opt.selected) if class_opt.item_count > 0 else "Vanguard"
	var rc := race_opt.get_item_text(race_opt.selected) if race_opt.item_count > 0 else "Human"
	var orig := origin_opt.get_item_text(origin_opt.selected) if origin_opt.item_count > 0 else "Exiled Noble"
	summary_lbl.text = "%s\n%s %s · %s" % [name_edit.text, rc, cls, orig]


func _build_current_spec() -> Dictionary:
	return {
		"name": name_edit.text.strip_edges() if not name_edit.text.strip_edges().is_empty() else "Brannoc Ironvow",
		"archetype": class_opt.get_item_text(class_opt.selected).to_lower(),
		"race": race_opt.get_item_text(race_opt.selected).to_lower(),
		"origin": ORIGIN_KEYS[origin_opt.selected],
		"level": int(level_spin.value),
		"attributes": attrs.duplicate(true),
		"bio": bio_edit.text.strip_edges(),
		"pronouns": pronouns.text.strip_edges(),
		"bodyType": FRAMES[frame.selected],
		"tint": "#" + livery.color.to_html(false),
		"title": title_edit.text.strip_edges(),
		"theme": selected_theme,
		"premise": premise_edit.text.strip_edges(),
	}


func _on_begin_pressed() -> void:
	AudioManager.play_sfx("SFX_UiClick")
	if premise_edit.text.strip_edges().is_empty():
		status_lbl.text = "Describe your adventure or choose a starting realm."
		return
	GameBridge.start_custom_campaign(_build_current_spec())


func _refresh_vault_dropdown() -> void:
	vault_opt.clear()
	var vault := GameBridge.load_hero_vault()
	if vault.is_empty():
		vault_opt.add_item("— Hero Vault Empty —")
		return
	for item in vault:
		if typeof(item) == TYPE_DICTIONARY:
			vault_opt.add_item("%s (%s)" % [str(item.get("name", "Hero")), str(item.get("archetype", "vanguard")).capitalize()])


func _on_save_vault_hero() -> void:
	AudioManager.play_sfx("SFX_UiClick")
	GameBridge.save_hero_to_vault(_build_current_spec())
	_refresh_vault_dropdown()
	status_lbl.text = "Saved '%s' to Hero Vault." % name_edit.text


func _on_load_vault_hero() -> void:
	var vault := GameBridge.load_hero_vault()
	var idx := vault_opt.selected
	if idx < 0 or idx >= vault.size():
		return
	var h: Dictionary = vault[idx]
	name_edit.text = str(h.get("name", "Hero"))
	bio_edit.text = str(h.get("bio", ""))
	pronouns.text = str(h.get("pronouns", "they/them"))
	level_spin.value = int(h.get("level", 1))
	frame.select(maxi(0, FRAMES.find(h.get("bodyType", "average"))))
	livery.color = Color.from_string(str(h.get("tint", "#ffffff")), Color.WHITE)
	origin_opt.select(maxi(0, ORIGIN_KEYS.find(h.get("origin", ""))))
	for i in range(race_opt.item_count):
		if race_opt.get_item_text(i).to_lower() == h.get("race", "human"):
			race_opt.select(i)
	select_class_by_name(str(h.get("archetype", "vanguard")))
	var loaded_attrs: Variant = h.get("attributes", {})
	if typeof(loaded_attrs) == TYPE_DICTIONARY:
		for ak: String in attrs.keys():
			attrs[ak] = int(loaded_attrs.get(ak, attrs[ak]))
	_refresh_attr_ui()
	_update_summary()
	status_lbl.text = "Loaded '%s' from Hero Vault." % name_edit.text

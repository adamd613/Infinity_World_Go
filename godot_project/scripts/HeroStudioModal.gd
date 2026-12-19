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


var vp: SubViewport
var preview_pivot: Node3D
var drag_preview: bool = false
var summary_lbl: Label
var vault_opt: OptionButton

var bio_edit := TextEdit.new()
var vault_pronouns := "they/them"
var name_edit: LineEdit
var class_opt: OptionButton
var race_opt: OptionButton
var origin_opt: OptionButton
## Two trait picks (BG3-style feats at creation), filtered to the chosen race and class.
var trait_opts: Array[OptionButton] = []
var trait_note: Label
var level_warning: Label
var level_spin: SpinBox
var points_lbl: Label
var attr_labels: Dictionary = {}
var attrs: Dictionary = {"might": 14, "agility": 12, "resilience": 13, "intellect": 10, "awareness": 12, "presence": 12}

## Appearance chosen in the studio (see CharacterLook): body, colours, facial hair, proportions.
var look := {"hairStyle": "", "frame": "neutral", "skinTone": "", "hairColor": "", "cloth": "", "facialHair": "none", "height": 1.0, "build": 0.0, "headSize": 1.0}
var frame_opt: OptionButton
const HAIR_STYLES := ["", "swept", "topknot", "mohawk", "bob", "ponytail", "twin_braids", "long"]
var hair_opt: OptionButton
var facial_opt: OptionButton
var skin_row: HFlowContainer
var hair_row: HFlowContainer
var cloth_row: HFlowContainer
var height_slider: HSlider
var build_slider: HSlider
var head_slider: HSlider
var height_lbl: Label
var preview_unit: UnitController

var title_edit: LineEdit
var draft_generation := 0
var auto_hero := CheckButton.new()
var manual_sections: Array[Control] = []
var hero_hint := Label.new()
var premise_edit: TextEdit
var status_lbl: Label
var premise_path := "user://premises.json"
var premises: Array = []
var saved_premises: OptionButton
var delete_premise: Button
var save_premise: Button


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
	card.offset_left = -625
	card.offset_top = -345
	card.offset_right = 625
	card.offset_bottom = 345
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
	title.text = "NEW ADVENTURE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.apply_cinzel_heading(title, 22, UIStyle.GOLD_LIGHT)
	hdr.add_child(title)
	hero_hint.text = "The DM will create your hero from the campaign when you begin."
	hero_hint.add_theme_font_size_override("font_size", 13)
	hero_hint.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	hero_hint.visible = false
	hdr.add_child(hero_hint)
	auto_hero.text = "Create Hero for Me"
	auto_hero.accessibility_name = auto_hero.text
	auto_hero.toggled.connect(_set_auto_hero)
	hdr.add_child(auto_hero)
	var xbtn := Button.new()
	xbtn.text = "✕"
	xbtn.tooltip_text = "Close"
	xbtn.accessibility_name = "Close"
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
	manual_sections.append(left_v)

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
	vp.msaa_3d = Viewport.MSAA_4X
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
	var del_v_btn := Button.new()
	del_v_btn.text = "✕"
	del_v_btn.tooltip_text = "Delete the selected hero from the vault (click twice)"
	del_v_btn.pressed.connect(func() -> void:
		var vault := GameBridge.load_hero_vault()
		var idx := vault_opt.selected
		if idx < 0 or idx >= vault.size():
			return
		if del_v_btn.text == "✕":
			del_v_btn.text = "Delete?"
			return
		del_v_btn.text = "✕"
		GameBridge.delete_hero_from_vault(idx)
		_refresh_vault_dropdown()
		status_lbl.text = "Removed '%s' from the Hero Vault." % str(vault[idx].get("name", "Hero"))
	)
	vault_row.add_child(del_v_btn)

	_build_appearance_column(cols)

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
	level_warning = Label.new()
	level_warning.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	level_warning.visible = false
	id_row.add_child(level_warning)

	var lv_lbl := Label.new()
	lv_lbl.text = "Lv:"
	id_row.add_child(lv_lbl)
	level_spin = SpinBox.new()
	level_spin.min_value = 1
	level_spin.max_value = 8
	level_spin.value = 1
	id_row.add_child(level_spin)
	level_spin.value_changed.connect(func(value: float) -> void:
		level_warning.visible = value > 1
		level_warning.text = "Also raises campaign to level %d" % int(value)
	)

	var cr_row := HBoxContainer.new()
	cr_row.add_theme_constant_override("separation", 8)
	right_v.add_child(cr_row)
	class_opt = OptionButton.new()
	class_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for cls: String in ["Vanguard", "Shadowblade", "Arcanist", "Warden", "Ranger", "Bard", "Warlock", "Monk"]:
		class_opt.add_item(cls)
	class_opt.item_selected.connect(func(_idx: int) -> void:
		_refresh_traits()
		_reload_preview_model()
	)
	cr_row.add_child(class_opt)

	race_opt = OptionButton.new()
	race_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for rc: String in ["Human", "Elf", "Dwarf", "Halfling", "Tiefling", "Dragonborn", "Orc", "Gnome"]:
		race_opt.add_item(rc)
	race_opt.item_selected.connect(func(_idx: int) -> void:
		# A new race brings its own palette: keep the choices only if they are in it.
		var prof := CharacterLook.race_profile(_race())
		if not (prof.skin as Array).has(look.skinTone):
			look.skinTone = ""
		if not (prof.hair as Array).has(look.hairColor):
			look.hairColor = ""
		_refresh_swatches()
		_refresh_traits()
		_reload_preview_model()
	)
	cr_row.add_child(race_opt)

	origin_opt = OptionButton.new()
	origin_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for orig: String in ORIGIN_KEYS:
		origin_opt.add_item(orig.replace("_", " ").capitalize())
	origin_opt.item_selected.connect(func(_idx: int) -> void: _update_summary())
	cr_row.add_child(origin_opt)

	var tr_row := HBoxContainer.new()
	tr_row.add_theme_constant_override("separation", 8)
	right_v.add_child(tr_row)
	for i in range(2):
		var ob := OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.clip_text = true
		ob.item_selected.connect(func(_idx: int) -> void: _on_trait_picked())
		tr_row.add_child(ob)
		trait_opts.append(ob)
	trait_note = Label.new()
	trait_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trait_note.add_theme_font_size_override("font_size", 12)
	trait_note.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	right_v.add_child(trait_note)
	_refresh_traits()

	var story := HBoxContainer.new()
	right_v.add_child(story)
	bio_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	bio_edit.custom_minimum_size.y = 62
	bio_edit.placeholder_text = "Backstory, ideals or a secret for the DM"
	bio_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_child(bio_edit)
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

	for section in right_v.get_children():
		manual_sections.append(name_edit if section == id_row else section)
	right_v.add_child(_section_label("Campaign  ·  The DM chooses the setting"))
	var spark_row := HBoxContainer.new()
	spark_row.add_theme_constant_override("separation", 8)
	right_v.add_child(spark_row)
	title_edit = LineEdit.new()
	title_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_edit.placeholder_text = "Campaign title (optional)"
	spark_row.add_child(title_edit)
	var spark_btn := MenuButton.new()
	spark_btn.text = "✦ Spark Idea ▾"
	UIStyle.style_button_gold(spark_btn)
	var tones := spark_btn.get_popup()
	tones.add_item("Adventure", 0)
	tones.add_item("Comedy", 1)
	tones.id_pressed.connect(func(id: int) -> void:
		status_lbl.text = "Drafting a premise…"
		GameBridge.request_generate_premise(premise_edit.text, "silly" if id == 1 else "standard")
	)
	spark_row.add_child(spark_btn)

	premise_edit = TextEdit.new()
	premise_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	premise_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	premise_edit.placeholder_text = "What happened, and what’s at stake? Write a premise or use Spark Idea. Include any hero details you want the DM to keep."
	premise_edit.custom_minimum_size.y = 88
	right_v.add_child(premise_edit)
	status_lbl = Label.new()
	status_lbl.add_theme_color_override("font_color", Color(0.65, 0.85, 0.95))
	status_lbl.add_theme_font_size_override("font_size", 12)
	right_v.add_child(status_lbl)

	# Bottom Row
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	outer_v.add_child(foot)
	saved_premises = OptionButton.new()
	saved_premises.fit_to_longest_item = false
	saved_premises.custom_minimum_size.x = 225
	saved_premises.clip_text = true
	saved_premises.item_selected.connect(_load_premise)
	foot.add_child(saved_premises)
	save_premise = Button.new()
	save_premise.text = "Save Premise"
	save_premise.tooltip_text = "Keep the title and adventure text on this device, separate from your hero."
	save_premise.pressed.connect(_save_premise)
	foot.add_child(save_premise)
	delete_premise = Button.new()
	delete_premise.text = "Delete Premise"
	delete_premise.pressed.connect(func() -> void:
		var index := saved_premises.selected - 1
		if index >= 0:
			_confirm_premise("Delete “%s” from saved premises?" % premises[index].title, _remove_premise.bind(index))
	)
	foot.add_child(delete_premise)
	_read_premises()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var begin_btn := Button.new()
	begin_btn.text = "✦ BEGIN ADVENTURE"
	begin_btn.custom_minimum_size = Vector2(220, 40)
	UIStyle.style_button_primary_crimson(begin_btn)
	begin_btn.pressed.connect(_on_begin_pressed)
	foot.add_child(begin_btn)

	GameBridge.health_checked.connect(func(ok: bool, _info: Dictionary) -> void:
		if ok and visible:
			_refresh_traits()
	)
	GameBridge.busy_changed.connect(func(busy: bool) -> void:
		auto_hero.disabled = busy
		begin_btn.disabled = busy
		spark_btn.disabled = busy
	)
	GameBridge.status_changed.connect(func(message: String) -> void:
		if visible:
			status_lbl.text = message
	)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameBridge.premise_generated.connect(func(d: Dictionary) -> void:
		if d.has("title"):
			title_edit.text = str(d.get("title", ""))
		if d.has("text"):
			premise_edit.text = str(d.get("text", ""))
		status_lbl.text = "AI Dungeon Master generated '%s'." % title_edit.text
	)

	_refresh_attr_ui()
	_refresh_vault_dropdown()
	_reload_preview_model()


func open_studio() -> void:
	_refresh_traits()
	UIStyle.fade_in(self)
	_refresh_vault_dropdown()
	_reload_preview_model()


func close_studio() -> void:
	draft_generation += 1
	UIStyle.fade_out(self)
	studio_closed.emit()


func select_class_by_name(cls_name: String) -> void:
	for i in range(class_opt.item_count):
		if class_opt.get_item_text(i).to_lower() == cls_name.to_lower():
			class_opt.select(i)
			_refresh_traits()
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
	key.light_energy = 1.45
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

	preview_unit = null
	# The same unit the game uses, so the preview is exactly what you will play.
	var u := UnitController.new()
	preview_pivot.rotation.y = 0.0
	preview_pivot.add_child(u)
	u.setup(_preview_entity(), 2.0)
	u.position = Vector3.ZERO
	u.rotation.y = PI
	u.set_overhead_enabled(false)
	u.set_selected(false)
	if u.selection_ring:
		u.selection_ring.visible = false
	preview_unit = u
	if height_lbl:
		var m := float(u.look.get("height", 1.78))
		var inches := roundi(m / 0.0254)
		height_lbl.text = "Height  %.2f m  (%d′%d″)" % [m, inches / 12, inches % 12]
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
	points_lbl.modulate = UIStyle.SUCCESS if rem == 0 else UIStyle.GOLD_LIGHT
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
		"traits": picked_traits(),
		"pronouns": vault_pronouns,
		"bodyType": appearance_spec().get("bodyType", "average"),
		"tint": str(look.cloth) if not str(look.cloth).is_empty() else "#ffffff",
		"appearance": appearance_spec(),
		"look": look.duplicate(),
		"title": title_edit.text.strip_edges(),
		"premise": premise_edit.text.strip_edges(),
	}


func _story_key() -> String:
	return title_edit.text.strip_edges() + "\n" + premise_edit.text.strip_edges()


func _set_auto_hero(enabled: bool) -> void:
	draft_generation += 1
	hero_hint.visible = enabled
	status_lbl.text = ""
	for section in manual_sections:
		section.modulate = Color(0.72, 0.72, 0.72, 0.45) if enabled else Color.WHITE
		section.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if enabled else Control.MOUSE_BEHAVIOR_INHERITED
		section.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if enabled else Control.FOCUS_BEHAVIOR_INHERITED


func _generated_spec(data: Dictionary) -> Dictionary:
	var spec := data.duplicate(true)
	spec.title = title_edit.text.strip_edges()
	spec.premise = premise_edit.text.strip_edges()
	spec.level = int(level_spin.value)
	spec.tint = data.cloth
	spec.appearance = _hero_appearance(data.race, data.archetype, {
		"hairStyle": HAIR_STYLES.slice(1).pick_random(),
		"frame": data.get("frame", "neutral"), "skinTone": "", "hairColor": "", "cloth": data.cloth,
		"facialHair": "none", "height": 1.0, "build": 0.0, "headSize": 1.0
	})
	return spec


func _on_begin_pressed() -> void:
	if GameBridge.is_busy:
		return
	AudioManager.play_sfx("SFX_UiClick")
	if premise_edit.text.strip_edges().is_empty():
		status_lbl.text = "Describe your adventure or ask the DM for a story idea."
		return
	if not auto_hero.button_pressed:
		GameBridge.start_custom_campaign(_build_current_spec())
		return
	draft_generation += 1
	var generation := draft_generation
	var story := _story_key()
	status_lbl.text = "The DM is creating your hero…"
	GameBridge.request_campaign_hero(title_edit.text, premise_edit.text, func(ok: bool, data: Dictionary) -> void:
		if not visible or generation != draft_generation or not auto_hero.button_pressed:
			return
		if story != _story_key():
			status_lbl.text = "Your campaign changed. Begin again to use the new premise."
		elif not ok or not data.has("attributes"):
			status_lbl.text = str(data.get("message", "Hero creation failed. Please retry."))
		else:
			GameBridge.start_custom_campaign(_generated_spec(data))
			if data.get("localFallback", false):
				status_lbl.text = "Using a suggested hero for this setting. The DM is preparing your adventure…"
	)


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
	vault_pronouns = str(h.get("pronouns", "they/them"))
	level_spin.value = int(h.get("level", 1))
	look.frame = "neutral"
	look.hairStyle = ""
	if typeof(h.get("look")) == TYPE_DICTIONARY:
		for k: String in look:
			if (h.look as Dictionary).has(k):
				look[k] = h.look[k]
	_sync_appearance_controls()
	origin_opt.select(maxi(0, ORIGIN_KEYS.find(h.get("origin", ""))))
	for i in range(race_opt.item_count):
		if race_opt.get_item_text(i).to_lower() == h.get("race", "human"):
			race_opt.select(i)
	select_class_by_name(str(h.get("archetype", "vanguard")))
	_restore_traits(h.get("traits", []))
	var loaded_attrs: Variant = h.get("attributes", {})
	if typeof(loaded_attrs) == TYPE_DICTIONARY:
		for ak: String in attrs.keys():
			attrs[ak] = int(loaded_attrs.get(ak, attrs[ak]))
	_refresh_attr_ui()
	_update_summary()
	status_lbl.text = "Loaded '%s' from Hero Vault." % name_edit.text


# ─────────────────────────────────────────────── appearance

## Traits this race and class may take, from the server's list.
func _allowed_traits() -> Array:
	var cls := class_opt.get_item_text(class_opt.selected).to_lower() if class_opt and class_opt.item_count > 0 else "vanguard"
	var out: Array = []
	for t: Dictionary in GameBridge.trait_defs:
		var cat := str(t.get("category", "universal"))
		if cat == "class" and not cls in (t.get("allowedClasses", []) as Array):
			continue
		if cat == "race" and not _race() in (t.get("allowedRaces", []) as Array):
			continue
		out.append(t)
	return out


func _refresh_traits() -> void:
	if trait_opts.is_empty():
		return
	var allowed := _allowed_traits()
	for i in range(trait_opts.size()):
		var ob := trait_opts[i]
		var keep := _picked_trait(i)
		ob.clear()
		ob.add_item("Trait %s: Suggested" % ["I", "II"][i])
		ob.set_item_metadata(0, "")
		for t: Dictionary in allowed:
			ob.add_item("%s %s" % [str(t.get("icon", "")), str(t.get("name", ""))])
			var idx := ob.item_count - 1
			ob.set_item_metadata(idx, str(t.get("id", "")))
			ob.set_item_tooltip(idx, str(t.get("effectSummary", "")))
			if str(t.get("id", "")) == keep:
				ob.select(idx)
		ob.disabled = allowed.is_empty()
	_on_trait_picked()


func _picked_trait(i: int) -> String:
	var ob := trait_opts[i]
	if ob.item_count == 0 or ob.selected < 0:
		return ""
	return str(ob.get_item_metadata(ob.selected))


func picked_traits() -> Array:
	var out: Array = []
	for i in range(trait_opts.size()):
		var id := _picked_trait(i)
		if not id.is_empty() and not id in out:
			out.append(id)
	return out


func _on_trait_picked() -> void:
	if trait_note == null:
		return
	var lines: PackedStringArray = []
	for id: String in picked_traits():
		for t: Dictionary in GameBridge.trait_defs:
			if str(t.get("id", "")) == id:
				lines.append("%s %s: %s" % [str(t.get("icon", "")), str(t.get("name", "")), str(t.get("effectSummary", ""))])
	if GameBridge.trait_defs.is_empty():
		trait_note.text = "Traits load once the game server is running."
	elif lines.is_empty():
		trait_note.text = "Open trait slots and unspent points are filled when you begin."
	else:
		trait_note.text = "\n".join(lines)


func _race() -> String:
	return race_opt.get_item_text(race_opt.selected).to_lower() if race_opt and race_opt.item_count > 0 else "human"


func _class_key() -> String:
	return class_opt.get_item_text(class_opt.selected).to_lower() if class_opt and class_opt.item_count > 0 else "vanguard"


func _hero_appearance(race: String, archetype: String, style: Dictionary) -> Dictionary:
	var prof := CharacterLook.race_profile(race)
	var app := {
		"frame": style.frame,
		"body": CharacterLook.hero_rig(CLASS_MODELS.get(archetype, "brannoc_ironvow"), style.frame),
		"race": race,
		"height": float(prof.height) * float(style.height),
		"build": float(style.build),
		"headSize": float(style.headSize),
		"facialHair": style.facialHair,
		"hairStyle": style.hairStyle,
	}
	for k: String in ["skinTone", "hairColor", "cloth"]:
		if not str(style[k]).is_empty():
			app[k] = style[k]
	if str(style.skinTone).is_empty():
		app["skinTone"] = (prof.skin as Array)[0] if race != "human" else (prof.skin as Array)[2]
	if str(style.hairColor).is_empty():
		app["hairColor"] = (prof.hair as Array)[1]
	return app


func _preview_entity() -> Dictionary:
	var app := _hero_appearance(_race(), _class_key(), look)
	return {"id": "studio_preview", "name": name_edit.text if name_edit else "Hero", "isPlayer": true,
		"archetype": _class_key(), "race": _race(), "faction": "party", "x": 0, "z": 0, "hp": 10, "maxHp": 10, "appearance": app}


## What the studio sends to the server as the hero's appearance.
func appearance_spec() -> Dictionary:
	var e := _preview_entity()
	var app: Dictionary = e.appearance
	app["bodyType"] = "slender" if float(look.build) < -0.3 else ("bulky" if float(look.build) > 0.5 else ("muscular" if float(look.build) > 0.2 else "average"))
	return app


func _section_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	UIStyle.apply_cinzel_heading(l, 12, UIStyle.GOLD_PRIMARY)
	return l


func _build_appearance_column(cols: HBoxContainer) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(268, 0)
	col.add_theme_constant_override("separation", 6)
	cols.add_child(col)
	manual_sections.append(col)

	var hdr := HBoxContainer.new()
	col.add_child(hdr)
	var t := _section_label("APPEARANCE")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	var dice := Button.new()
	dice.text = "Randomize"
	dice.tooltip_text = "Roll a new look for this race"
	dice.pressed.connect(_randomize_look)
	hdr.add_child(dice)

	col.add_child(_section_label("Frame"))
	frame_opt = OptionButton.new()
	for frame: String in CharacterLook.FRAMES:
		frame_opt.add_item(frame.capitalize())
	frame_opt.item_selected.connect(func(i: int) -> void:
		look.frame = CharacterLook.FRAMES[i]
		_reload_preview_model()
	)
	col.add_child(frame_opt)

	col.add_child(_section_label("Skin"))
	skin_row = HFlowContainer.new()
	skin_row.add_theme_constant_override("h_separation", 4)
	skin_row.add_theme_constant_override("v_separation", 4)
	col.add_child(skin_row)
	col.add_child(_section_label("Hair & beard"))
	hair_row = HFlowContainer.new()
	hair_row.add_theme_constant_override("h_separation", 4)
	hair_row.add_theme_constant_override("v_separation", 4)
	col.add_child(hair_row)
	facial_opt = OptionButton.new()
	for fh: String in CharacterLook.FACIAL_HAIR:
		facial_opt.add_item("No facial hair" if fh == "none" else fh.replace("_", " ").capitalize())
	facial_opt.item_selected.connect(func(i: int) -> void:
		look.facialHair = CharacterLook.FACIAL_HAIR[i]
		_reload_preview_model()
	)
	hair_opt = OptionButton.new()
	for cut: String in HAIR_STYLES:
		hair_opt.add_item("Original hair" if cut.is_empty() else cut.capitalize())
	hair_opt.item_selected.connect(func(i: int) -> void:
		look.hairStyle = HAIR_STYLES[i]
		_reload_preview_model()
	)
	var cuts := HBoxContainer.new()
	col.add_child(cuts)
	for opt: OptionButton in [hair_opt, facial_opt]:
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.fit_to_longest_item = false
		opt.clip_text = true
		cuts.add_child(opt)
	col.add_child(_section_label("Outfit dye"))
	cloth_row = HFlowContainer.new()
	cloth_row.add_theme_constant_override("h_separation", 4)
	cloth_row.add_theme_constant_override("v_separation", 4)
	col.add_child(cloth_row)

	height_lbl = Label.new()
	height_lbl.add_theme_font_size_override("font_size", 12)
	height_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	col.add_child(height_lbl)
	height_slider = _slider(col, 0.9, 1.1, 1.0, func(v: float) -> void: look.height = v)
	col.add_child(_small("Build  ·  slender to broad"))
	build_slider = _slider(col, -1.0, 1.0, 0.0, func(v: float) -> void: look.build = v)
	col.add_child(_small("Head size"))
	head_slider = _slider(col, 0.9, 1.1, 1.0, func(v: float) -> void: look.headSize = v)
	_refresh_swatches()


func _small(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	return l


func _slider(parent: Control, lo: float, hi: float, val: float, on_change: Callable) -> HSlider:
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = 0.01
	sl.value = val
	sl.custom_minimum_size.y = 18
	# Rebuild the preview when the drag ends, not on every step.
	sl.value_changed.connect(func(v: float) -> void: on_change.call(v))
	sl.drag_ended.connect(func(_c: bool) -> void: _reload_preview_model())
	parent.add_child(sl)
	return sl


func _swatch(color_hex: String, selected: bool, on_pick: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(26, 26)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var sb := StyleBoxFlat.new()
	if color_hex.is_empty():
		sb.bg_color = Color(0.12, 0.13, 0.17)
		b.text = "∅"
		b.add_theme_font_size_override("font_size", 12)
	else:
		sb.bg_color = Color.from_string(color_hex, Color.GRAY)
	sb.set_corner_radius_all(13)
	sb.set_border_width_all(2 if selected else 1)
	sb.border_color = UIStyle.GOLD_LIGHT if selected else Color(0, 0, 0, 0.6)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.border_color = UIStyle.GOLD_PRIMARY
	hov.set_border_width_all(2)
	for st: String in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("hover", hov)
	b.pressed.connect(on_pick)
	return b


func _refresh_swatches() -> void:
	if skin_row == null:
		return
	var prof := CharacterLook.race_profile(_race())
	for row: HFlowContainer in [skin_row, hair_row, cloth_row]:
		for c in row.get_children():
			c.queue_free()
	var cur_skin := str(look.skinTone)
	if cur_skin.is_empty():
		cur_skin = (prof.skin as Array)[0] if _race() != "human" else (prof.skin as Array)[2]
	for hex: String in prof.skin:
		var h := hex
		skin_row.add_child(_swatch(h, h == cur_skin, func() -> void:
			look.skinTone = h
			_refresh_swatches()
			_reload_preview_model()
		))
	var cur_hair := str(look.hairColor)
	if cur_hair.is_empty():
		cur_hair = (prof.hair as Array)[1]
	for hex: String in prof.hair:
		var h := hex
		hair_row.add_child(_swatch(h, h == cur_hair, func() -> void:
			look.hairColor = h
			_refresh_swatches()
			_reload_preview_model()
		))
	cloth_row.add_child(_swatch("", str(look.cloth).is_empty(), func() -> void:
		look.cloth = ""
		_refresh_swatches()
		_reload_preview_model()
	, "The outfit's own colours"))
	for hex: String in CharacterLook.CLOTH_PALETTE:
		var h := hex
		cloth_row.add_child(_swatch(h, h == str(look.cloth), func() -> void:
			look.cloth = h
			_refresh_swatches()
			_reload_preview_model()
		))


func _randomize_look() -> void:
	var prof := CharacterLook.race_profile(_race())
	look.skinTone = (prof.skin as Array).pick_random()
	look.hairColor = (prof.hair as Array).pick_random()
	look.cloth = ([""] + CharacterLook.CLOTH_PALETTE).pick_random()
	look.hairStyle = HAIR_STYLES.pick_random()
	look.facialHair = CharacterLook.FACIAL_HAIR.pick_random() if randf() < 0.5 else "none"
	look.height = randf_range(0.94, 1.06)
	look.build = randf_range(-0.7, 0.8)
	look.headSize = randf_range(0.96, 1.04)
	_sync_appearance_controls()
	_reload_preview_model()


func _sync_appearance_controls() -> void:
	if frame_opt:
		frame_opt.select(maxi(0, CharacterLook.FRAMES.find(look.frame)))
	if hair_opt:
		hair_opt.select(maxi(0, HAIR_STYLES.find(look.hairStyle)))
	if facial_opt:
		facial_opt.select(maxi(0, CharacterLook.FACIAL_HAIR.find(look.facialHair)))
	for pair: Array in [[height_slider, "height"], [build_slider, "build"], [head_slider, "headSize"]]:
		if pair[0]:
			(pair[0] as HSlider).set_value_no_signal(float(look[pair[1]]))
	_refresh_swatches()


func _read_premises() -> void:
	premises = []
	save_premise.disabled = false
	if FileAccess.file_exists(premise_path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(premise_path))
		if data is Array and data.all(func(p): return p is Dictionary and p.get("title") is String and p.get("text") is String):
			premises = data
		else:
			save_premise.disabled = true
			status_lbl.text = "Saved premises could not be read. The original file was preserved."
	_refresh_premises(0)


func _refresh_premises(selection: int) -> void:
	saved_premises.clear()
	saved_premises.add_item("Saved premises (%d)" % premises.size())
	for entry in premises:
		saved_premises.add_item(entry.title)
	saved_premises.select(selection)
	delete_premise.disabled = selection == 0


func _load_premise(selection: int) -> void:
	delete_premise.disabled = selection == 0
	if selection > 0:
		var entry: Dictionary = premises[selection - 1]
		title_edit.text = entry.title
		premise_edit.text = entry.text
		status_lbl.text = "Loaded premise. Your hero is unchanged."


func _confirm_premise(question: String, action: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Saved premises"
	dialog.dialog_text = question
	dialog.confirmed.connect(action)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()


func _save_premise() -> void:
	var entry := {"title": title_edit.text.strip_edges(), "text": premise_edit.text.strip_edges()}
	if entry.title.is_empty() or entry.text.is_empty():
		status_lbl.text = "Give your premise a title and a description before saving."
		return
	var updated := premises.duplicate()
	for i in updated.size():
		if updated[i].title.nocasecmp_to(entry.title) == 0:
			updated[i] = entry
			_confirm_premise("Replace the saved premise “%s”?" % entry.title, _write_premises.bind(updated, i + 1))
			return
	updated.append(entry)
	_write_premises(updated, updated.size())


func _remove_premise(index: int) -> void:
	var updated := premises.duplicate()
	updated.remove_at(index)
	_write_premises(updated, 0)


func _write_premises(updated: Array, selection: int) -> void:
	var temp := premise_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		status_lbl.text = "Could not open the premise library for writing."
		return
	var written := file.store_string(JSON.stringify(updated))
	file.close()
	if not written or DirAccess.rename_absolute(temp, premise_path) != OK:
		status_lbl.text = "Could not save the changes to your premise library."
		return
	premises = updated
	_refresh_premises(selection)
	status_lbl.text = "Premise saved locally." if selection else "Premise removed. The current draft is still open."


func _restore_traits(saved: Array) -> void:
	for i in trait_opts.size():
		var option := trait_opts[i]
		option.select(0)
		if i < saved.size():
			for index in range(1, option.item_count):
				if option.get_item_metadata(index) == saved[i]:
					option.select(index)
					break
	_on_trait_picked()

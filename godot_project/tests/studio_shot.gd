extends Control
## Opens the Hero Studio on its own and saves a screenshot. Args: --out=path [--race=elf] [--class=arcanist]

func _ready() -> void:
	var out := ""
	var race := ""
	var cls := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--race="):
			race = a.substr(7)
		elif a.begins_with("--class="):
			cls = a.substr(8)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var st := HeroStudioModal.new()
	add_child(st)
	size = get_viewport_rect().size
	st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	st.open_studio()
	if not cls.is_empty():
		st.select_class_by_name(cls)
	if not race.is_empty():
		for i in st.race_opt.item_count:
			if st.race_opt.get_item_text(i).to_lower() == race:
				st.race_opt.select(i)
				st.race_opt.item_selected.emit(i)
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("[Studio] saved ", out, " body=", st.preview_unit.body_id if st.preview_unit else "none")
	get_tree().quit()

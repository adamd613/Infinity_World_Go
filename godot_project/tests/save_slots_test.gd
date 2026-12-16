extends SceneTree
## Checks per-campaign autosaves. Run with HOME pointed at a scratch folder so real saves are untouched:
## HOME=/tmp/x godot --headless --path godot_project -s res://tests/save_slots_test.gd

func _fake_state(title: String, zone: String) -> Dictionary:
	return {"campaignTitle": title, "scene": {"name": zone}, "entities": {"h": {"name": "Hero"}}, "combat": {}, "partyIds": ["h"]}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var gb: Node = root.get_node_or_null("GameBridge")
	if gb == null:
		print("SAVETEST FAIL no GameBridge autoload")
		quit(1)
		return
	var ok := true
	gb.game_state = _fake_state("Campaign A", "Crypt")
	gb._autosave()
	gb.game_state = _fake_state("Campaign A", "Forest")
	gb._autosave()
	gb.game_state = _fake_state("Campaign B", "Harbor")
	gb._autosave()
	var slots: Array = gb.list_save_slots()
	var labels := []
	for s in slots:
		if not s.empty:
			labels.append("%d:%s:%s" % [s.slot, s.get("campaign", ""), s.zone])
	print("SAVETEST slots ", labels)
	ok = ok and "0:Campaign B:Harbor" in labels and "200:Campaign A:Forest" in labels
	ok = ok and not labels.any(func(l: String) -> bool: return l.begins_with("100:"))
	# Going back to A: B is kept aside in turn, and A's own aside copy is dropped.
	var loaded: bool = gb._slot_path(200) != "" and FileAccess.file_exists(gb._slot_path(200))
	var f := FileAccess.open(gb._slot_path(200), FileAccess.READ)
	var a_save: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	gb.game_state = a_save.state
	gb._autosave()
	labels = []
	for s in gb.list_save_slots():
		if not s.empty:
			labels.append("%d:%s:%s" % [s.slot, s.get("campaign", ""), s.zone])
	print("SAVETEST after switching back ", labels)
	ok = ok and loaded and "0:Campaign A:Forest" in labels and "200:Campaign B:Harbor" in labels and labels.size() == 2
	print("SAVETEST ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)

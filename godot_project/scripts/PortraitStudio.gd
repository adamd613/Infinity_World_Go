class_name PortraitStudio
extends Node

## Takes a head-and-shoulders picture of each character from their own 3D model, so every NPC and
## hero gets a portrait that matches what's on the board. Pictures are made one at a time in an
## off-screen viewport and cached; until one is ready the caller shows its stock portrait.

signal portrait_ready(entity_id: String)

const SIZE := 192
const HEAD_BONES := ["DEF-head", "DEF-spine.006", "head", "Head", "mixamorig:Head", "Bip01 Head"]

var scene_builder: SceneBuilder
var _viewport: SubViewport
var _camera: Camera3D
var _stage: Node3D
var _cache: Dictionary = {}     # entity id -> {key, tex}
var _queue: Array[String] = []
var _busy := false


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(SIZE, SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.68)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)

	# Warm key from the front left, cool rim from behind, soft fill from the right.
	_add_light(Vector3(-35, -150, 0), Color(1.0, 0.88, 0.74), 1.45)
	_add_light(Vector3(-20, 20, 0), Color(0.55, 0.7, 1.0), 1.4)
	_add_light(Vector3(-10, 140, 0), Color(0.8, 0.82, 0.95), 0.45)

	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.current = true
	_viewport.add_child(_camera)

	_stage = Node3D.new()
	_viewport.add_child(_stage)


func _add_light(rot_deg: Vector3, col: Color, energy: float) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot_deg
	l.light_color = col
	l.light_energy = energy
	_viewport.add_child(l)


## The portrait for `entity_id`, or null while it is still being made (or can't be).
func portrait_for(entity_id: String, ent: Dictionary) -> Texture2D:
	var unit := _unit(entity_id)
	if unit == null:
		var cached: Dictionary = _cache.get(entity_id, {})
		return cached.get("tex")
	var key := _key_for(unit, ent)
	var entry: Dictionary = _cache.get(entity_id, {})
	if str(entry.get("key", "")) == key:
		return entry.get("tex")
	if not entity_id in _queue:
		_queue.append(entity_id)
		if not _busy:
			_render_next.call_deferred()
	return entry.get("tex")  # an older picture, if any, until the new one is ready


## Changes whenever the portrait does, for callers that cache their widgets.
func version_of(entity_id: String) -> String:
	return str(_cache.get(entity_id, {}).get("key", ""))


func _unit(entity_id: String) -> UnitController:
	if scene_builder == null or not scene_builder.units_by_id.has(entity_id):
		return null
	var u: UnitController = scene_builder.units_by_id[entity_id]
	if not is_instance_valid(u) or u.model_root == null:
		return null
	return u


func _key_for(unit: UnitController, ent: Dictionary) -> String:
	var src := ""
	if unit.model_root.get_child_count() > 0:
		src = unit.model_root.get_child(0).scene_file_path
	return "%s|%s|%s|%s" % [src, JSON.stringify(ent.get("appearance", {})), unit.model_root.scale, unit.gear_sig]


func _render_next() -> void:
	if _busy:
		return
	_busy = true
	while not _queue.is_empty():
		var eid: String = _queue.pop_front()
		var unit := _unit(eid)
		if unit == null:
			continue
		var ent: Dictionary = GameBridge.game_state.get("entities", {}).get(eid, {})
		var key := _key_for(unit, ent)
		var tex := await _shoot(unit)
		if tex != null:
			_cache[eid] = {"key": key, "tex": tex}
			portrait_ready.emit(eid)
	_busy = false


func _shoot(unit: UnitController) -> Texture2D:
	var model := unit.model_root.duplicate() as Node3D
	model.transform = Transform3D(Basis.from_scale(unit.model_root.scale), Vector3.ZERO)
	for torch_node in model.find_children("Torch*", "", true, false):
		torch_node.queue_free()
	_stage.add_child(model)
	# Let the idle animation settle into a pose.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(model):
		return null

	var bounds := _bounds(model)
	var height := maxf(0.4, bounds.size.y)
	var head := _head_point(model, bounds)
	# Frame from the top of the head down to the chest; the camera sits a little to the
	# character's left and slightly above eye level (characters face -z).
	var frame_h := clampf(height * 0.36, 0.45, 2.2)
	var dist := frame_h / (2.0 * tan(deg_to_rad(_camera.fov * 0.5)))
	var aim := head + Vector3(0, -frame_h * 0.1, 0)
	_camera.position = aim + Vector3(-0.38, 0.12, -1.0).normalized() * dist
	_camera.look_at(aim, Vector3.UP)
	_camera.near = 0.05
	_camera.far = dist * 4.0

	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _viewport.get_texture().get_image()
	model.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var box := mi.global_transform * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _head_point(root: Node3D, bounds: AABB) -> Vector3:
	for node in root.find_children("*", "Skeleton3D", true, false):
		var sk := node as Skeleton3D
		for bone_name: String in HEAD_BONES:
			var idx := sk.find_bone(bone_name)
			if idx >= 0:
				var p := sk.global_transform * sk.get_bone_global_pose(idx).origin
				if bounds.has_point(p) or bounds.grow(0.3).has_point(p):
					return p + Vector3(0, bounds.size.y * 0.03, 0)
	# Creatures without a named head bone: near the top, toward the front.
	var c := bounds.get_center()
	return Vector3(c.x, bounds.end.y - bounds.size.y * 0.14, bounds.position.z + bounds.size.z * 0.3)


func _exit_tree() -> void:
	_cache.clear()
	_queue.clear()

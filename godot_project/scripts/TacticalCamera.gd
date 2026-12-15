extends Node3D
class_name TacticalCamera

signal ground_clicked(cell_x: int, cell_z: int)
signal entity_clicked(entity_id: String)
signal interactable_clicked(interactable_id: String)
signal exit_clicked(exit_id: String)

@export var tile_size: float = 2.0
@export var pan_speed: float = 16.0
@export var zoom_min: float = 7.0
@export var zoom_max: float = 34.0

var cam: Camera3D
var hover_ring: MeshInstance3D
var yaw_deg: float = -35.0
var pitch_deg: float = -44.0
var distance: float = 14.5
var target_position: Vector3 = Vector3(0.0, 0.0, 0.0)
var dragging_orbit: bool = false
var orbit_demo_mode: bool = false


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 44.0
	cam.near = 0.2
	cam.far = 220.0
	add_child(cam)

	# Golden tactical tile hover cursor
	hover_ring = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(tile_size * 0.92, tile_size * 0.92)
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.albedo_color = Color(0.95, 0.80, 0.35, 0.24)
	plane.material = hmat
	hover_ring.mesh = plane
	hover_ring.position.y = 0.03
	hover_ring.visible = false
	add_child(hover_ring)
	hover_ring.top_level = true

	_apply_transform(1.0)


func focus_world_point(world_pos: Vector3) -> void:
	target_position = Vector3(world_pos.x, 0.0, world_pos.z)


func snap_world_point(world_pos: Vector3) -> void:
	target_position = Vector3(world_pos.x, 0.0, world_pos.z)
	global_position = target_position
	_apply_transform(1.0)


func _process(delta: float) -> void:
	if orbit_demo_mode:
		yaw_deg += 8.5 * delta
		hover_ring.visible = false
		_apply_transform(minf(1.0, delta * 8.0))
		return

	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_key_pressed(KEY_Q):
		yaw_deg -= 75.0 * delta
	if Input.is_key_pressed(KEY_E):
		yaw_deg += 75.0 * delta

	var gui_focused := get_viewport().gui_get_focus_owner() != null
	if not gui_focused and move != Vector2.ZERO:
		var yaw_rad := deg_to_rad(yaw_deg)
		var forward := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
		var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		var dir := (right * move.x + forward * (-move.y)).normalized()
		target_position += dir * pan_speed * delta

	_update_hover_ring()
	_apply_transform(minf(1.0, delta * 12.0))


func _update_hover_ring() -> void:
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	if absf(dir.y) <= 0.001:
		hover_ring.visible = false
		return
	var t := -from.y / dir.y
	if t <= 0.0:
		hover_ring.visible = false
		return
	var world_hit := from + dir * t
	var cx := floorf(world_hit.x / tile_size)
	var cz := floorf(world_hit.z / tile_size)
	hover_ring.global_position = Vector3((cx + 0.5) * tile_size, 0.035, (cz + 0.5) * tile_size)
	hover_ring.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if orbit_demo_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distance = clampf(distance - 1.4, zoom_min, zoom_max)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distance = clampf(distance + 1.4, zoom_min, zoom_max)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			dragging_orbit = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_pick_screen_point(mb.position)
	elif event is InputEventMouseMotion and dragging_orbit:
		var mm := event as InputEventMouseMotion
		yaw_deg -= mm.relative.x * 0.32
		pitch_deg = clampf(pitch_deg - mm.relative.y * 0.22, -72.0, -22.0)


func _pick_screen_point(screen_pos: Vector2) -> void:
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 160.0)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit.get("collider")
		if col is Node:
			var n := col as Node
			if n.has_meta("entity_id"):
				entity_clicked.emit(str(n.get_meta("entity_id")))
				return
			if n.has_meta("interactable_id"):
				interactable_clicked.emit(str(n.get_meta("interactable_id")))
				return
			if n.has_meta("exit_id"):
				exit_clicked.emit(str(n.get_meta("exit_id")))
				return

	if absf(dir.y) > 0.001:
		var t := -from.y / dir.y
		if t > 0.0:
			var world_hit := from + dir * t
			var cx := int(floor(world_hit.x / tile_size))
			var cz := int(floor(world_hit.z / tile_size))
			ground_clicked.emit(cx, cz)


func _apply_transform(alpha: float) -> void:
	global_position = global_position.lerp(target_position, alpha)
	var yaw_rad := deg_to_rad(yaw_deg)
	var pitch_rad := deg_to_rad(pitch_deg)
	var cos_p := cos(-pitch_rad)
	var offset := Vector3(
		sin(yaw_rad) * cos_p * distance,
		sin(-pitch_rad) * distance,
		cos(yaw_rad) * cos_p * distance
	)
	cam.global_position = global_position + offset
	cam.look_at(global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP)

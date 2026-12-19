extends Node3D
class_name TacticalCamera

signal ground_clicked(cell_x: int, cell_z: int)
signal entity_clicked(entity_id: String)
signal interactable_clicked(interactable_id: String)
signal exit_clicked(exit_id: String)
signal cell_hovered(cell_x: int, cell_z: int)
signal entity_hovered(entity_id: String, interactable_id: String)
signal context_menu_requested(screen_pos: Vector2, entity_id: String, interactable_id: String)
signal right_click_pressed()

@export var tile_size: float = 2.0
@export var pan_speed: float = 16.0
@export var zoom_min: float = 7.0
@export var zoom_max: float = 34.0

@onready var terrain: SceneBuilder = $"../SceneBuilder"
var cam: Camera3D
var hover_ring: MeshInstance3D
var hover_mat: StandardMaterial3D
var breadcrumb_root: Node3D
var targeting_root: Node3D
var move_ring_root: Node3D

var yaw_deg: float = -35.0
var pitch_deg: float = -44.0
var distance: float = 14.5
var target_position: Vector3 = Vector3(0.0, 0.0, 0.0)
var dragging_orbit: bool = false
var orbit_demo_mode: bool = false
var left_demo_orbit: bool = false

var follow_target: Node3D = null
var follow_enabled: bool = true
var follow_paused_by_pan: bool = false
var suppress_next_context_menu: bool = false

var last_hover_cell: Vector2i = Vector2i(-999, -999)
var last_hover_eid: String = ""
var last_hover_it: String = ""
var rmb_press_pos: Vector2 = Vector2.ZERO
var rmb_drag_dist: float = 0.0
## Left button: a click picks on release; holding and dragging past a few pixels pans the map instead.
var lmb_down: bool = false
var lmb_press_pos: Vector2 = Vector2.ZERO
var lmb_panning: bool = false
const LMB_PAN_THRESHOLD := 7.0
var shake_trauma: float = 0.0
var shake_time: float = 0.0

# Conversation camera: an over-the-shoulder shot that cuts between speaker and listener.
var cinematic: bool = false
var cine_blend: float = 0.0
var cine_pos: Vector3 = Vector3.ZERO
var cine_look: Vector3 = Vector3.ZERO
var cine_goal_pos: Vector3 = Vector3.ZERO
var cine_goal_look: Vector3 = Vector3.ZERO
## Set by Main: returns true when a world point is inside a wall, prop or off the map.
var cine_blocked: Callable


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 44.0
	cam.near = 0.2
	cam.far = 220.0
	add_child(cam)

	hover_ring = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(tile_size * 0.92, tile_size * 0.92)
	hover_mat = StandardMaterial3D.new()
	hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hover_mat.albedo_color = Color(0.95, 0.80, 0.35, 0.24)
	plane.material = hover_mat
	hover_ring.mesh = plane
	hover_ring.position.y = 0.03
	hover_ring.visible = false
	add_child(hover_ring)
	hover_ring.top_level = true

	breadcrumb_root = Node3D.new()
	breadcrumb_root.top_level = true
	add_child(breadcrumb_root)

	targeting_root = Node3D.new()
	targeting_root.top_level = true
	add_child(targeting_root)

	move_ring_root = Node3D.new()
	move_ring_root.top_level = true
	add_child(move_ring_root)

	_apply_transform(1.0)


func set_follow_target(node: Node3D, resume_follow: bool = true) -> void:
	follow_target = node
	if resume_follow:
		follow_paused_by_pan = false
		if node and is_instance_valid(node):
			focus_world_point(node.global_position)


## Close shot of `subject`, seen from the side facing `other` (BG3-style shot/reverse-shot).
## Tries several angles and distances and keeps the first one with a clear line of sight.
func cine_frame(subject: Vector3, other: Vector3) -> void:
	var dir := other - subject
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3(sin(deg_to_rad(yaw_deg)), 0.0, cos(deg_to_rad(yaw_deg)))
	dir = dir.normalized()
	var right := dir.cross(Vector3.UP).normalized()
	# Swing wider to the side when the other person stands close, so they don't block the shot.
	var close := clampf(1.0 - ((other - subject).length() - 1.0) / 3.0, 0.0, 1.0)
	var look := subject + Vector3(0.0, 1.4, 0.0)
	var dist := lerpf(2.8, 2.3, close)
	var side := lerpf(0.9, 1.7, close)
	var best := Vector3.INF
	for c: Array in [[dist, side, 0.0], [dist, -side, 0.0], [dist * 0.75, side * 1.6, 0.0], [dist * 0.75, -side * 1.6, 0.0],
			[dist * 0.6, side, 0.3], [dist * 0.6, -side, 0.3], [-dist * 0.8, side, 0.2], [-dist * 0.8, -side, 0.2]]:
		var cand := subject + dir * float(c[0]) + right * float(c[1]) + Vector3(0.0, 1.8 + float(c[2]), 0.0)
		if _shot_clear(look, cand):
			best = cand
			break
	if best == Vector3.INF:
		# Nothing at eye level is clear: look down from above, like the tactical view but close.
		best = subject + dir * 1.6 + Vector3(0.0, 4.2, 0.0)
	cine_goal_look = look
	cine_goal_pos = best
	if not cinematic:
		cinematic = true
		cine_pos = cam.global_position
		cine_look = global_position + Vector3(0.0, 0.85, 0.0)


## True when nothing solid on the map stands between the subject's head and the camera.
func _shot_clear(from: Vector3, to: Vector3) -> bool:
	if cine_blocked.is_null():
		return true
	var seg := to - from
	var n := int(ceil(seg.length() / 0.35))
	for i in range(1, n + 1):
		var p := from + seg * (float(i) / n)
		# Skip the subject's own body around the head.
		if p.distance_to(from) < 0.7:
			continue
		if cine_blocked.call(p):
			return false
	return true


func cine_exit() -> void:
	cinematic = false


func focus_world_point(world_pos: Vector3) -> void:
	target_position = Vector3(world_pos.x, 0.0, world_pos.z)


func snap_world_point(world_pos: Vector3) -> void:
	target_position = Vector3(world_pos.x, 0.0, world_pos.z)
	global_position = target_position
	_apply_transform(1.0)


func set_hover_ring_color(col: Color) -> void:
	if hover_mat:
		hover_mat.albedo_color = col


func set_targeting_visuals(active: bool, origin_world: Vector3, range_m: float, col: Color, hover_world: Vector3 = Vector3.INF) -> void:
	for c in targeting_root.get_children():
		c.queue_free()
	if not active:
		return

	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mat.vertex_color_use_as_albedo = true
	line_mat.albedo_color = Color(col.r, col.g, col.b, 0.85)

	var ring_mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINE_STRIP)
	var segs := 56
	for i in range(segs + 1):
		var a := float(i) / float(segs) * TAU
		st.set_color(col)
		st.add_vertex(Vector3(cos(a) * range_m, 0.07, sin(a) * range_m))
	ring_mesh = st.commit()
	var rm := MeshInstance3D.new()
	rm.mesh = ring_mesh
	rm.material_override = line_mat
	rm.position = Vector3(origin_world.x, origin_world.y, origin_world.z)
	targeting_root.add_child(rm)

	if hover_world != Vector3.INF and origin_world.distance_to(hover_world) > 0.6:
		var st_arc := SurfaceTool.new()
		st_arc.begin(Mesh.PRIMITIVE_LINE_STRIP)
		var p0 := origin_world + Vector3(0.0, 1.15, 0.0)
		var p1 := hover_world + Vector3(0.0, 0.25, 0.0)
		var apex := clampf(p0.distance_to(p1) * 0.25, 0.7, 3.4)
		for i in range(19):
			var t := float(i) / 18.0
			var pt := p0.lerp(p1, t)
			pt.y += sin(t * PI) * apex
			st_arc.set_color(col)
			st_arc.add_vertex(pt)
		var am := MeshInstance3D.new()
		am.mesh = st_arc.commit()
		am.material_override = line_mat
		targeting_root.add_child(am)


func set_combat_move_ring(active: bool, origin_world: Vector3, radius_m: float) -> void:
	for c in move_ring_root.get_children():
		c.queue_free()
	if not active or radius_m <= 0.5:
		return
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mat.albedo_color = Color(0.32, 0.85, 0.62, 0.42)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINE_STRIP)
	var segs := 56
	for i in range(segs + 1):
		var a := float(i) / float(segs) * TAU
		st.add_vertex(Vector3(cos(a) * radius_m, 0.05, sin(a) * radius_m))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = line_mat
	mi.position = Vector3(origin_world.x, origin_world.y, origin_world.z)
	move_ring_root.add_child(mi)


## Draws the hovered path. In combat, `budget_cells` is the movement left: steps within it are gold,
## steps only reachable with Dash are amber, and steps beyond that are red (BG3-style cost preview).
func render_path_breadcrumbs(path_cells: Array, is_hazard: bool = false, budget_cells: int = -1, dash_cells: int = 0) -> void:
	for c in breadcrumb_root.get_children():
		c.queue_free()
	if path_cells.size() < 2:
		return
	var mats := {}
	for key: String in ["ok", "dash", "far", "hazard"]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = {"ok": Color(0.95, 0.82, 0.38, 0.78), "dash": Color(0.98, 0.58, 0.18, 0.82),
			"far": Color(0.92, 0.22, 0.22, 0.55), "hazard": Color(0.96, 0.35, 0.22, 0.80)}[key]
		mats[key] = mat
	for i in range(1, path_cells.size()):
		var pt: Variant = path_cells[i]
		if typeof(pt) != TYPE_DICTIONARY:
			continue
		var gx := int(pt.get("x", 0))
		var gz := int(pt.get("z", 0))
		var band := "ok"
		if budget_cells >= 0 and i > budget_cells:
			band = "dash" if i <= budget_cells + dash_cells else "far"
		if is_hazard and band == "ok":
			band = "hazard"
		var dot := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var is_last := (i == path_cells.size() - 1)
		cm.top_radius = 0.28 if is_last else 0.12
		cm.bottom_radius = 0.31 if is_last else 0.14
		cm.height = 0.03
		cm.material = mats[band]
		dot.mesh = cm
		dot.position = Vector3((gx + 0.5) * tile_size, terrain.ground_y(int(gx), int(gz)) + 0.04, (gz + 0.5) * tile_size)
		breadcrumb_root.add_child(dot)


func add_trauma(amount: float) -> void:
	shake_trauma = clampf(shake_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if shake_trauma > 0.0:
		shake_trauma = maxf(0.0, shake_trauma - delta * 2.4)
		shake_time += delta * 42.0
	if orbit_demo_mode:
		# Landing screen: a slow, low orbit, with the scene framed right of the menu card.
		yaw_deg += 3.2 * delta
		pitch_deg = lerpf(pitch_deg, -21.0, minf(1.0, delta * 3.0))
		hover_ring.visible = false
		_apply_transform(minf(1.0, delta * 8.0))
		cam.h_offset = -2.3
		cam.v_offset = 0.35
		left_demo_orbit = true
		return
	if left_demo_orbit:
		left_demo_orbit = false
		pitch_deg = -44.0

	var move := Vector2.ZERO
	# Polling bypasses GUI event consumption. Check focus before reading any keys.
	if get_viewport().gui_get_focus_owner() == null:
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
	if move != Vector2.ZERO:
		follow_paused_by_pan = true
		var yaw_rad := deg_to_rad(yaw_deg)
		var forward := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
		var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		var dir := (right * move.x + forward * (-move.y)).normalized()
		target_position += dir * pan_speed * delta
	elif follow_enabled and not follow_paused_by_pan and follow_target != null and is_instance_valid(follow_target):
		var fp := follow_target.global_position
		target_position = target_position.lerp(Vector3(fp.x, 0.0, fp.z), minf(1.0, delta * 5.5))

	if zoom_goal > 0.0:
		distance = lerpf(distance, zoom_goal, minf(1.0, delta * 12.0))
		if absf(distance - zoom_goal) < 0.01:
			distance = zoom_goal
			zoom_goal = -1.0
	_update_hover_ring()
	_apply_transform(minf(1.0, delta * 12.0))
	_apply_cinematic(delta)


func _apply_cinematic(delta: float) -> void:
	cine_blend = move_toward(cine_blend, 1.0 if cinematic else 0.0, delta * (1.6 if cinematic else 2.2))
	if cine_blend <= 0.0:
		return
	if cinematic:
		var k := minf(1.0, delta * 3.2)
		cine_pos = cine_pos.lerp(cine_goal_pos, k)
		cine_look = cine_look.lerp(cine_goal_look, k)
	var t := smoothstep(0.0, 1.0, cine_blend)
	var normal_look := global_position + Vector3(0.0, 0.85, 0.0)
	cam.global_position = cam.global_position.lerp(cine_pos, t)
	var look := normal_look.lerp(cine_look, t)
	if not cam.global_position.is_equal_approx(look):
		cam.look_at(look, Vector3.UP)
	cam.fov = lerpf(44.0, 36.0, t)


func _terrain_hit(origin: Vector3, direction: Vector3, distance_to_plane: float) -> Vector3:
	var hit := origin + direction * distance_to_plane
	for i in range(3):
		var elevation := terrain.ground_y(floori(hit.x / tile_size), floori(hit.z / tile_size))
		if absf(hit.y - elevation) < 0.001:
			break
		hit = origin + direction * ((elevation - origin.y) / direction.y)
	return hit


func _update_hover_ring() -> void:
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	if absf(dir.y) <= 0.001:
		hover_ring.visible = false
		return

	# Check physics hover for entities & interactables
	if not dragging_orbit:
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 160.0)
		q.collide_with_areas = false
		var p_hit := space.intersect_ray(q)
		var h_eid := ""
		var h_it := ""
		if not p_hit.is_empty():
			var col: Object = p_hit.get("collider")
			if col is Node:
				var n := col as Node
				if n.has_meta("entity_id"):
					h_eid = str(n.get_meta("entity_id"))
				elif n.has_meta("interactable_id"):
					h_it = str(n.get_meta("interactable_id"))
		if h_eid != last_hover_eid or h_it != last_hover_it:
			last_hover_eid = h_eid
			last_hover_it = h_it
			entity_hovered.emit(h_eid, h_it)

	var t := -from.y / dir.y
	if t <= 0.0:
		hover_ring.visible = false
		return
	var world_hit := _terrain_hit(from, dir, t)
	var cx := int(floorf(world_hit.x / tile_size))
	var cz := int(floorf(world_hit.z / tile_size))
	hover_ring.global_position = Vector3((cx + 0.5) * tile_size, terrain.ground_y(cx, cz) + 0.035, (cz + 0.5) * tile_size)
	hover_ring.visible = true

	var cur_cell := Vector2i(cx, cz)
	if cur_cell != last_hover_cell and not dragging_orbit:
		last_hover_cell = cur_cell
		cell_hovered.emit(cx, cz)


## Smooth zoom: input moves a goal distance and _process eases toward it.
var zoom_goal: float = -1.0


func _zoom_goal_or_distance() -> float:
	return zoom_goal if zoom_goal > 0.0 else distance


func zoom_by(amount: float) -> void:
	if cinematic:
		return
	zoom_goal = clampf(_zoom_goal_or_distance() + amount, zoom_min, zoom_max)


func _unhandled_input(event: InputEvent) -> void:
	if orbit_demo_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(-1.4 * (mb.factor if mb.factor > 0.0 else 1.0))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(1.4 * (mb.factor if mb.factor > 0.0 else 1.0))
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				dragging_orbit = true
				rmb_press_pos = mb.position
				rmb_drag_dist = 0.0
			else:
				dragging_orbit = false
				if rmb_drag_dist < 6.0:
					suppress_next_context_menu = false
					right_click_pressed.emit()
					if not suppress_next_context_menu:
						_check_context_menu(mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.shift_pressed:
					_check_context_menu(mb.position)
				else:
					lmb_down = true
					lmb_panning = false
					lmb_press_pos = mb.position
			elif lmb_down:
				lmb_down = false
				if lmb_panning:
					lmb_panning = false
					Input.set_default_cursor_shape(Input.CURSOR_ARROW)
				else:
					_pick_screen_point(lmb_press_pos)
	elif event is InputEventMagnifyGesture:
		# Trackpad pinch: spread fingers to zoom in.
		var mg := event as InputEventMagnifyGesture
		zoom_by((1.0 - mg.factor) * _zoom_goal_or_distance() * 1.6)
	elif event is InputEventPanGesture:
		# Trackpad two-finger scroll (macOS sends these instead of wheel clicks): vertical swipe zooms.
		var pg := event as InputEventPanGesture
		if absf(pg.delta.y) > absf(pg.delta.x) * 0.5:
			zoom_by(pg.delta.y * 0.55)
	elif event is InputEventMouseMotion and lmb_down and not dragging_orbit:
		var lm := event as InputEventMouseMotion
		if not lmb_panning and lm.position.distance_to(lmb_press_pos) > LMB_PAN_THRESHOLD:
			lmb_panning = true
			Input.set_default_cursor_shape(Input.CURSOR_DRAG)
			# Apply the movement so far, so the map doesn't jump when the drag starts.
			_drag_pan(lm.position - lmb_press_pos)
		elif lmb_panning:
			_drag_pan(lm.relative)
	elif event is InputEventMouseMotion and dragging_orbit:
		var mm := event as InputEventMouseMotion
		rmb_drag_dist += mm.relative.length()
		yaw_deg -= mm.relative.x * 0.32
		pitch_deg = clampf(pitch_deg - mm.relative.y * 0.22, -72.0, -22.0)


## Grab the ground and drag it: the point under the cursor stays under the cursor.
func _drag_pan(pixels: Vector2) -> void:
	if cinematic:
		return
	var vp_h := maxf(1.0, get_viewport().get_visible_rect().size.y)
	var world_per_px := 2.0 * distance * tan(deg_to_rad(cam.fov) * 0.5) / vp_h
	var yaw_rad := deg_to_rad(yaw_deg)
	var forward := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	# Looking down at an angle stretches the ground along the view direction.
	var depth_stretch := 1.0 / maxf(0.35, sin(deg_to_rad(-pitch_deg)))
	target_position += (-right * pixels.x + forward * pixels.y * depth_stretch) * world_per_px
	follow_paused_by_pan = true


func _check_context_menu(screen_pos: Vector2) -> void:
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 160.0)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit.get("collider")
		if col is Node:
			var n := col as Node
			if n.has_meta("entity_id"):
				context_menu_requested.emit(screen_pos, str(n.get_meta("entity_id")), "")
			elif n.has_meta("interactable_id"):
				context_menu_requested.emit(screen_pos, "", str(n.get_meta("interactable_id")))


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
			var world_hit := _terrain_hit(from, dir, t)
			var cx := int(floorf(world_hit.x / tile_size))
			var cz := int(floorf(world_hit.z / tile_size))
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
	if shake_trauma > 0.001:
		var mag := shake_trauma * shake_trauma * 0.24
		cam.h_offset = sin(shake_time * 1.13) * mag
		cam.v_offset = cos(shake_time * 1.47) * mag
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

extends Node3D
class_name VfxManager

static var _soft_dot: GradientTexture2D


## A round, soft-edged glow sprite shared by embers, sparks and motes (instead of square specks).
static func soft_dot_texture() -> GradientTexture2D:
	if _soft_dot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.22, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		_soft_dot = GradientTexture2D.new()
		_soft_dot.gradient = g
		_soft_dot.fill = GradientTexture2D.FILL_RADIAL
		_soft_dot.fill_from = Vector2(0.5, 0.5)
		_soft_dot.fill_to = Vector2(1.0, 0.5)
		_soft_dot.width = 64
		_soft_dot.height = 64
	return _soft_dot


## A camera-facing glowing particle quad. The particle's color (from the process material) tints it.
static func glow_sprite_mesh(size: float, col: Color, energy: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = soft_dot_texture()
	mat.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, col.a)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = mat
	return q


## When each spot is free for its next floating text (msec): texts at one spot queue up
## a beat apart instead of piling on top of each other.
var _text_slots: Dictionary = {}
const TEXT_GAP_MS := 420


func spawn_floating_text(world_pos: Vector3, text: String, color_hex: String = "#facc15") -> void:
	if text.is_empty():
		return
	var key := Vector2i(roundi(world_pos.x), roundi(world_pos.z))
	var now := Time.get_ticks_msec()
	var free_at := maxi(now, int(_text_slots.get(key, 0)))
	_text_slots[key] = free_at + TEXT_GAP_MS
	if free_at > now:
		get_tree().create_timer((free_at - now) / 1000.0).timeout.connect(func() -> void:
			if is_instance_valid(self):
				_show_floating_text(world_pos, text, color_hex)
		)
		return
	_show_floating_text(world_pos, text, color_hex)


func _show_floating_text(world_pos: Vector3, text: String, color_hex: String) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 42
	lbl.outline_size = 8
	lbl.pixel_size = 0.0055
	lbl.modulate = Color.from_string(color_hex, Color(0.98, 0.80, 0.22))
	lbl.position = world_pos + Vector3(randf_range(-0.25, 0.25), 2.15, randf_range(-0.25, 0.25))
	add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.15, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.15).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_action_vfx(from_pos: Vector3, to_pos: Vector3, action_type: String) -> void:
	var low := action_type.to_lower()
	if low == "cast" or low == "spell":
		_spawn_projectile_bolt(from_pos + Vector3(0, 1.25, 0), to_pos + Vector3(0, 1.15, 0), Color(0.45, 0.85, 1.0))
	elif low == "heal":
		_spawn_burst_particles(to_pos + Vector3(0, 1.0, 0), Color(0.32, 0.96, 0.58), 18)
	elif low == "attack" or low == "hit":
		_spawn_burst_particles(to_pos + Vector3(0, 1.15, 0), Color(1.0, 0.52, 0.22), 14)


func _spawn_projectile_bolt(start_p: Vector3, end_p: Vector3, col: Color) -> void:
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.2
	sm.material = mat
	orb.mesh = sm
	orb.position = start_p
	add_child(orb)

	var tw := create_tween()
	tw.tween_property(orb, "position", end_p, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_spawn_burst_particles(end_p, col, 20)
		orb.queue_free()
	)


func _spawn_burst_particles(world_pos: Vector3, col: Color, amount: int) -> void:
	var gp := GPUParticles3D.new()
	gp.position = world_pos
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.amount = amount
	gp.lifetime = 0.55

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 3.8
	pm.gravity = Vector3(0, -3.5, 0)
	pm.scale_min = 0.45
	pm.scale_max = 1.0
	pm.color = col
	gp.process_material = pm

	gp.draw_pass_1 = glow_sprite_mesh(0.18, Color.WHITE, 1.6)

	add_child(gp)
	gp.emitting = true
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if is_instance_valid(gp):
			gp.queue_free()
	)


func create_fire_particles(col: Color, radius: float = 0.35) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = 18
	gp.lifetime = 1.15
	gp.preprocess = 0.5

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.75
	pm.initial_velocity_max = 1.65
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.05
	pm.color = col
	gp.process_material = pm

	gp.draw_pass_1 = glow_sprite_mesh(0.11, Color.WHITE, 1.8)
	return gp


func create_surface_patch(world_pos: Vector3, surface_type: String, tile_size: float) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var low := surface_type.to_lower()

	var color_map := {
		"fire": Color(1.0, 0.40, 0.12, 0.65),
		"poison": Color(0.28, 0.88, 0.24, 0.60),
		"ice": Color(0.62, 0.90, 1.0, 0.62),
		"water": Color(0.18, 0.48, 0.86, 0.52),
		"electrified_water": Color(0.32, 0.78, 1.0, 0.68),
		"blessed": Color(1.0, 0.88, 0.40, 0.62),
		"oil": Color(0.14, 0.10, 0.08, 0.78),
		"mud": Color(0.30, 0.22, 0.14, 0.70),
		"steam": Color(0.84, 0.90, 0.96, 0.40),
		"blood": Color(0.55, 0.05, 0.06, 0.72),
	}
	var c: Color = color_map.get(low, Color(0.45, 0.55, 0.70, 0.5))

	var decal_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(tile_size * 0.92, tile_size * 0.92)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.18 if low in ["water", "ice", "oil", "blood", "electrified_water"] else 0.75
	if low in ["fire", "poison", "blessed", "electrified_water", "ice"]:
		mat.emission_enabled = true
		mat.emission = Color(c.r, c.g, c.b)
		mat.emission_energy_multiplier = 1.65 if low == "fire" or low == "blessed" else 1.1
	pm.material = mat
	decal_mesh.mesh = pm
	decal_mesh.position.y = 0.025
	root.add_child(decal_mesh)

	if low in ["fire", "poison", "blessed", "electrified_water", "steam"]:
		var embers := create_fire_particles(Color(c.r, c.g, c.b, 0.95), tile_size * 0.34)
		embers.position.y = 0.12
		embers.amount = 10
		root.add_child(embers)

	return root


func spawn_click_ring(world_pos: Vector3, col: Color = Color(0.95, 0.82, 0.36)) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.52
	ring.mesh = tm
	ring.position = Vector3(world_pos.x, 0.05, world_pos.z)
	ring.scale = Vector3(0.45, 0.3, 0.45)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.88)
	ring.material_override = mat
	add_child(ring)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.25, 0.3, 1.25), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.36)
	tw.chain().tween_callback(ring.queue_free)


func create_range_ring_mesh(radius: float, col: Color, segments: int = 56) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(segments + 1):
		var a := float(i) / float(segments) * TAU
		st.set_color(col)
		st.add_vertex(Vector3(cos(a) * radius, 0.06, sin(a) * radius))
	return st.commit()


func create_arc_curve_mesh(start_p: Vector3, end_p: Vector3, col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINE_STRIP)
	var steps := 18
	var mid_h := clampf(start_p.distance_to(end_p) * 0.28, 0.8, 3.6)
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var pt := start_p.lerp(end_p, t)
		pt.y += sin(t * PI) * mid_h
		st.set_color(col)
		st.add_vertex(pt)
	return st.commit()


## A prop breaking apart: wood or ice splinters flying out, plus a fireball for powder and oil barrels.
func spawn_prop_break(world_pos: Vector3, kind: String) -> void:
	var chunk_col := Color(0.42, 0.28, 0.16)
	if kind == "frozen_pillar":
		chunk_col = Color(0.7, 0.88, 1.0)
	elif kind == "bramble_wall":
		chunk_col = Color(0.25, 0.35, 0.15)
	var gp := GPUParticles3D.new()
	gp.position = world_pos + Vector3(0, 0.6, 0)
	gp.one_shot = true
	gp.explosiveness = 1.0
	gp.amount = 26
	gp.lifetime = 1.1
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 5.5
	pm.gravity = Vector3(0, -12.0, 0)
	pm.angular_velocity_min = -540.0
	pm.angular_velocity_max = 540.0
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.color = chunk_col
	gp.process_material = pm
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.05, 0.08)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	bm.material = mat
	gp.draw_pass_1 = bm
	add_child(gp)
	gp.emitting = true
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if is_instance_valid(gp):
			gp.queue_free()
	)
	_spawn_burst_particles(world_pos + Vector3(0, 0.7, 0), chunk_col.lightened(0.3), 14)
	if kind in ["explosive_barrel", "oil_barrel"]:
		_spawn_burst_particles(world_pos + Vector3(0, 0.8, 0), Color(1.0, 0.55, 0.15), 60)
		# A quick fireball that swells and fades.
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		ball.mesh = sm
		var fm := ShaderMaterial.new()
		fm.shader = _fireball_shader()
		fm.set_shader_parameter("tint", Color(1.0, 0.5, 0.12, 1.0))
		ball.material_override = fm
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.position = world_pos + Vector3(0, 0.9, 0)
		ball.scale = Vector3.ONE * 0.3
		add_child(ball)
		var bt := create_tween().set_parallel(true)
		bt.tween_property(ball, "scale", Vector3(2.4, 1.9, 2.4), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		bt.tween_method(func(v: float) -> void: fm.set_shader_parameter("tint", Color(1.0, 0.5 * v + 0.1, 0.12 * v, v)), 1.0, 0.0, 0.6).set_ease(Tween.EASE_IN)
		bt.chain().tween_callback(ball.queue_free)
		var flash := OmniLight3D.new()
		flash.position = world_pos + Vector3(0, 1.2, 0)
		flash.light_color = Color(1.0, 0.6, 0.25)
		flash.light_energy = 9.0
		flash.omni_range = 9.0
		add_child(flash)
		var tw := create_tween()
		tw.tween_property(flash, "light_energy", 0.0, 0.5).set_ease(Tween.EASE_OUT)
		tw.tween_callback(flash.queue_free)
		AudioManager.play_sfx("SFX_SpellImpact")
	else:
		AudioManager.play_sfx("SFX_HitImpact")


static var _fireball_shader_cache: Shader

## Soft-edged glowing ball: bright in the middle, fading to nothing at the rim.
static func _fireball_shader() -> Shader:
	if _fireball_shader_cache == null:
		_fireball_shader_cache = Shader.new()
		_fireball_shader_cache.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.12, 1.0);
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float core = pow(facing, 2.2);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.9, 0.6), core * 0.6) * 2.0;
	ALPHA = core * tint.a;
}"""
	return _fireball_shader_cache

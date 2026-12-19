extends Node
## Applies Settings > Graphics to the running game: render scale, anti-aliasing, shadow quality
## and how many torches cast shadows, post-processing (ambient occlusion, depth of field, colour
## grading), texture detail, anisotropic filtering, particle density, and the tile grid.
## Also lowers the preset by a step when the frame rate stays low, if the player allows it.

const SHADOW_ATLAS := {"off": 1024, "low": 1024, "medium": 2048, "high": 4096, "ultra": 8192}
const SOFT_SHADOWS := {
	"off": RenderingServer.SHADOW_QUALITY_HARD, "low": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
	"medium": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "high": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	"ultra": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
}
const MIP_BIAS := {"low": 1.0, "medium": 0.5, "high": 0.0, "ultra": -0.3}
const ANISO_LEVEL := {0: 0, 2: 1, 4: 2, 8: 3, 16: 4}
## Below this frame rate for LAG_SECS in a row, the preset steps down once.
const LAG_FPS := 32.0
const LAG_SECS := 6

var _sb: Node
var _grid: MeshInstance3D
var _grid_sig := ""
var _light_timer := 0.0
var _lag_secs := 0
var _fps_timer := 0.0
var _adapt_cooldown := 0.0
var _apply_queued := false
var _autotest := false


func _ready() -> void:
	_autotest = "--iw-autotest" in OS.get_cmdline_user_args()
	get_parent().changed.connect(func(key: String) -> void:
		if key != "usage":
			queue_apply()
	)
	get_tree().node_added.connect(_on_node_added)
	queue_apply()


func queue_apply() -> void:
	if _apply_queued:
		return
	_apply_queued = true
	(func() -> void:
		_apply_queued = false
		apply_now()
	).call_deferred()


func _prefs() -> Node:
	return get_parent()


func _scene_builder() -> Node:
	if is_instance_valid(_sb):
		return _sb
	var cs := get_tree().current_scene
	_sb = cs.get_node_or_null("SceneBuilder") if cs else null
	if _sb and _sb.has_signal("scene_rebuilt") and not _sb.scene_rebuilt.is_connected(_on_rebuilt):
		_sb.scene_rebuilt.connect(_on_rebuilt)
	return _sb


func _on_rebuilt(_focus: Vector3) -> void:
	_grid_sig = ""
	queue_apply()


func apply_now() -> void:
	var p := _prefs()
	var vp := get_viewport()
	# Resolution and anti-aliasing.
	var scale := clampf(float(p.get_v("render_scale")), 0.5, 1.0)
	vp.scaling_3d_scale = scale
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	var aa := str(p.get_v("antialias"))
	vp.msaa_3d = Viewport.MSAA_4X if aa == "msaa" else Viewport.MSAA_DISABLED
	vp.use_taa = aa == "taa"
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if aa == "smaa" else (Viewport.SCREEN_SPACE_AA_FXAA if aa == "fxaa" else Viewport.SCREEN_SPACE_AA_DISABLED)
	vp.texture_mipmap_bias = float(MIP_BIAS.get(str(p.get_v("texture_detail")), 0.0))
	# Shadows.
	var sq := str(p.get_v("shadow_quality"))
	RenderingServer.directional_shadow_atlas_set_size(int(SHADOW_ATLAS.get(sq, 4096)), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SOFT_SHADOWS.get(sq, RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	RenderingServer.positional_soft_shadow_filter_set_quality(SOFT_SHADOWS.get(sq, RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	vp.positional_shadow_atlas_size = 2048 if sq in ["low", "medium"] else 4096
	var sb := _scene_builder()
	if sb == null:
		return
	if sb.sun_light:
		sb.sun_light.shadow_enabled = GameBridge.graphics_shadows and sq != "off"
	_update_light_shadows()
	# Post-processing.
	var post := bool(p.get_v("post_processing"))
	var env: Environment = sb.env_node.environment if sb.env_node else null
	if env:
		env.glow_enabled = GameBridge.graphics_bloom and post
		var ao := str(p.get_v("ssao"))
		env.ssao_enabled = post and ao != "off"
		RenderingServer.environment_set_ssao_quality(
			RenderingServer.ENV_SSAO_QUALITY_HIGH if ao == "full" else RenderingServer.ENV_SSAO_QUALITY_LOW,
			ao != "full", 0.5, 2, 50.0, 300.0)
		env.ssao_intensity = 1.6
		env.ssao_radius = 1.4
		env.adjustment_enabled = post and bool(p.get_v("color_grading"))
		env.adjustment_contrast = 1.07
		env.adjustment_saturation = 1.1
		env.adjustment_brightness = 1.0
	var cam := vp.get_camera_3d()
	if cam:
		var want_dof := post and bool(p.get_v("dof"))
		if want_dof and cam.attributes == null:
			cam.attributes = CameraAttributesPractical.new()
		var attrs := cam.attributes as CameraAttributesPractical
		if attrs:
			attrs.dof_blur_far_enabled = want_dof
			attrs.dof_blur_far_distance = 34.0
			attrs.dof_blur_far_transition = 22.0
			attrs.dof_blur_amount = 0.08
	# Floors seen at a grazing angle are where anisotropic filtering shows.
	var aniso := int(p.get_v("anisotropy"))
	vp.anisotropic_filtering_level = ANISO_LEVEL.get(aniso, 2)
	var filt := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if aniso > 0 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for m: Variant in sb.biome_mat_cache.values() + [sb.weathered_stone_mat, sb.weathered_wood_mat]:
		if m is BaseMaterial3D:
			(m as BaseMaterial3D).texture_filter = filt
	for particle_class in ["GPUParticles3D", "CPUParticles3D"]:
		for n in get_tree().root.find_children("*", particle_class, true, false):
			_tune_particles(n)
	_update_grid()


## Only the torches nearest the camera cast shadows, up to the chosen count.
func _update_light_shadows() -> void:
	var sb := _scene_builder()
	var cam := get_viewport().get_camera_3d()
	if sb == null or cam == null:
		return
	var allowed := int(_prefs().get_v("shadow_lights")) if GameBridge.graphics_shadows and str(_prefs().get_v("shadow_quality")) != "off" else 0
	var lights: Array = []
	for l in sb.find_children("*", "OmniLight3D", true, false):
		var ol := l as OmniLight3D
		if ol.visible and ol.omni_range >= 3.0 and ol.is_inside_tree():
			lights.append(ol)
	var cpos := cam.global_position
	lights.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(cpos) < b.global_position.distance_squared_to(cpos))
	for i in lights.size():
		var on := i < allowed
		if (lights[i] as OmniLight3D).shadow_enabled != on:
			(lights[i] as OmniLight3D).shadow_enabled = on


func _on_node_added(n: Node) -> void:
	if n is GPUParticles3D or n is CPUParticles3D:
		_tune_particles.call_deferred(n)


func _tune_particles(n: Node) -> void:
	if not is_instance_valid(n):
		return
	var density := clampf(float(_prefs().get_v("particle_density")), 0.1, 1.0)
	if n is GPUParticles3D:
		n.amount_ratio = density
	elif n is CPUParticles3D:
		# CPU emitters have no amount_ratio. Always scale the authored count.
		if not n.has_meta("full_count"):
			n.set_meta("full_count", n.amount)
		var count := maxi(1,roundi(int(n.get_meta("full_count")) * density))
		if n.amount != count:
			n.amount = count


## A faint outline on every walkable tile, rebuilt when the map changes.
func _update_grid() -> void:
	var sb := _scene_builder()
	var on := bool(_prefs().get_v("show_grid"))
	if not on:
		if is_instance_valid(_grid):
			_grid.visible = false
		return
	var sig := "%s:%d:%d" % [sb.current_scene_id, sb.scene_width, sb.scene_depth]
	if is_instance_valid(_grid) and sig == _grid_sig:
		_grid.visible = true
		return
	_grid_sig = sig
	if not is_instance_valid(_grid):
		_grid = MeshInstance3D.new()
		_grid.name = "TileGrid"
		_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.92, 0.9, 0.8, 0.16)
		_grid.material_override = mat
		sb.add_child(_grid)
	var ts: float = sb.tile_size
	var verts := PackedVector3Array()
	var inset := 0.04 * ts
	for z in sb.scene_depth:
		for x in sb.scene_width:
			var cell := Vector2i(x, z)
			if sb.nav_grid.is_in_boundsv(cell) and sb.nav_grid.is_point_solid(cell):
				continue
			var y: float = sb.ground_y(x, z) + 0.03
			var a := Vector3(x * ts + inset, y, z * ts + inset)
			var b := Vector3((x + 1) * ts - inset, y, z * ts + inset)
			var c := Vector3((x + 1) * ts - inset, y, (z + 1) * ts - inset)
			var d := Vector3(x * ts + inset, y, (z + 1) * ts - inset)
			verts.append_array([a, b, b, c, c, d, d, a])
	var am := ArrayMesh.new()
	if not verts.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	_grid.mesh = am
	_grid.visible = true


func _process(delta: float) -> void:
	_light_timer -= delta
	if _light_timer <= 0.0:
		_light_timer = 0.5
		if _scene_builder():
			_update_light_shadows()
	_adapt_cooldown = maxf(0.0, _adapt_cooldown - delta)
	_fps_timer += delta
	if _fps_timer < 1.0:
		return
	_fps_timer = 0.0
	if _autotest or not bool(_prefs().get_v("gfx_auto_adapt")) or GameBridge.game_state.is_empty() \
			or not get_window().has_focus() or _adapt_cooldown > 0.0:
		_lag_secs = 0
		return
	_lag_secs = _lag_secs + 1 if Engine.get_frames_per_second() < LAG_FPS else 0
	if _lag_secs >= LAG_SECS:
		_lag_secs = 0
		_adapt_cooldown = 30.0
		var cur := str(_prefs().get_v("gfx_tier"))
		var order: Array = _prefs().TIER_ORDER
		var idx := order.find(cur)
		if idx < 0:
			idx = 1
		if idx < order.size() - 1:
			var nxt: String = order[idx + 1]
			_prefs().apply_tier(nxt)
			GameBridge.status_changed.emit("Graphics lowered to %s to keep the game smooth. Change it in Settings > Graphics." % nxt.capitalize())

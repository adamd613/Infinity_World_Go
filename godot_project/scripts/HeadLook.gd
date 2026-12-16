class_name HeadLook
extends SkeletonModifier3D
## Turns a character's neck and head toward a world point after the animation has posed them,
## like BG3 characters glancing at whoever is speaking. Works in skeleton space, so it does not
## depend on how each rig's bones are oriented. Yaw only (plus a little pitch), clamped and eased.

var head_bone := -1
var neck_bone := -1
## World point to look at, or Vector3.INF for none.
var target := Vector3.INF
var max_yaw := deg_to_rad(65.0)
var max_pitch := deg_to_rad(20.0)
var _yaw := 0.0
var _pitch := 0.0
var _last_ms := 0


var body: Node3D


func setup(skel: Skeleton3D, owner_body: Node3D) -> bool:
	body = owner_body
	for n in ["DEF-head", "head", "Head", "mixamorig:Head"]:
		head_bone = skel.find_bone(n)
		if head_bone >= 0:
			break
	for n in ["DEF-neck", "neck", "Neck", "mixamorig:Neck"]:
		neck_bone = skel.find_bone(n)
		if neck_bone >= 0:
			break
	return head_bone >= 0


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or head_bone < 0:
		return
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _last_ms) / 1000.0, 0.0, 0.1) if _last_ms > 0 else 0.016
	_last_ms = now
	var want_yaw := 0.0
	var want_pitch := 0.0
	if body == null:
		return
	if target != Vector3.INF:
		var head_world := skel.global_transform * skel.get_bone_global_pose(head_bone).origin
		var to := target - head_world
		var fwd := -body.global_basis.z
		fwd.y = 0.0
		var flat := Vector3(to.x, 0.0, to.z)
		if flat.length() > 0.05 and fwd.length() > 0.01:
			want_yaw = clampf(fwd.normalized().signed_angle_to(flat.normalized(), Vector3.UP), -max_yaw, max_yaw)
			want_pitch = clampf(atan2(to.y, flat.length()), -max_pitch, max_pitch)
	var k := minf(1.0, dt * 6.0)
	_yaw = lerpf(_yaw, want_yaw, k)
	_pitch = lerpf(_pitch, want_pitch, k)
	if absf(_yaw) < 0.002 and absf(_pitch) < 0.002:
		return
	# Up and right axes of the character, expressed in skeleton space.
	var inv := skel.global_basis.orthonormalized().inverse()
	var up_s := (inv * Vector3.UP).normalized()
	var right_s := (inv * body.global_basis.x).normalized()
	var split := [[neck_bone, 0.4], [head_bone, 0.6]] if neck_bone >= 0 else [[head_bone, 1.0]]
	for pair: Array in split:
		var bone: int = pair[0]
		var w: float = pair[1]
		var gp := skel.get_bone_global_pose(bone)
		var rot := Basis(up_s, _yaw * w) * Basis(right_s, -_pitch * w)
		var new_basis := rot * gp.basis
		var parent := skel.get_bone_parent(bone)
		var pg := skel.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
		skel.set_bone_pose_rotation(bone, (pg.basis.orthonormalized().inverse() * new_basis.orthonormalized()).get_rotation_quaternion())

class_name BodyMorph
extends SkeletonModifier3D
## Race proportions on top of the animation: a bigger head for dwarves, halflings and gnomes,
## a slightly smaller one for tall folk. Runs after the animation has posed the skeleton.

var head_bone := -1
var head_scale := 1.0


func setup(skel: Skeleton3D, k: float) -> bool:
	head_bone = skel.find_bone("DEF-head")
	head_scale = k
	return head_bone >= 0


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or head_bone < 0 or is_equal_approx(head_scale, 1.0):
		return
	skel.set_bone_pose_scale(head_bone, Vector3.ONE * head_scale)

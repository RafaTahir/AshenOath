extends SkeletonModifier3D
## The healed break is part of Senn's hand shape, including during his normal grip.

@export var middle_turn := Quaternion.IDENTITY
@export var tip_turn := Quaternion.IDENTITY

var _middle := -1
var _tip := -1

func _ready() -> void:
	var rig := get_parent() as Skeleton3D
	if rig != null:
		_middle = rig.find_bone(&"pinky_02_r")
		_tip = rig.find_bone(&"pinky_03_r")
	active = _middle >= 0 and _tip >= 0 and rig.get_bone_parent(_tip) == _middle

func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	if rig == null or _middle < 0 or _tip < 0: return
	rig.set_bone_pose_rotation(_middle, (rig.get_bone_pose_rotation(_middle) * middle_turn).normalized())
	rig.set_bone_pose_rotation(_tip, (rig.get_bone_pose_rotation(_tip) * tip_turn).normalized())

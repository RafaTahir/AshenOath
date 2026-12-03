extends MeshInstance3D

## The shape clock belongs to Elna's spoken recollection. The pair is hers.
const RIGHT := Vector3(.103, .093, .310)
const REST := Vector3(-.105, .093, .307)
const HELD := Vector3(-.126, .195, .276)

func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED: set_progress(0.0)

func set_progress(t: float, reduced := false) -> void:
	if mesh == null: return
	var p := clampf(t,0.,1.)
	var down := 1.0 if reduced else smoothstep(.07,.61,p)
	var away := 1.0 if reduced else smoothstep(.65,.97,p)
	set_blend_shape_value(0,down*(1.-away))
	set_blend_shape_value(1,away)
	$LeftShoe.position=HELD.lerp(REST,down)
	$LeftShoe.rotation=Vector3(lerpf(-.105,0.,down),lerpf(-.12,-.08,down),lerpf(-.055,0.,down))
	$RightShoe.position=RIGHT
	$RightShoe.rotation.y=.095
	for key: String in ["HarlFace","HarlFingers"]:
		var marks: PackedVector3Array=mesh.get_meta(key)
		var mark:=get_node(NodePath(key)) as Marker3D
		mark.position=marks[0].lerp(marks[1],down).lerp(marks[2],away)
	var heel: PackedVector3Array=mesh.get_meta("HeelInShoe")
	$LeftHeel.transform=Transform3D($LeftShoe.basis,$LeftShoe.transform*heel[0])

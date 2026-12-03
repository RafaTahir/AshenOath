extends SceneTree

## The plate and hide already follow Shoulder.R. Author the held step on those
## native bones, in the frame of the original model (nose points toward +Z).
const ACTOR := "res://assets_external/characters_prepared/monsters/9b917237c5f1da73cb1ee634.scn"
const DEST := "res://assets/characters/wychwood_hunters/m02_interrupted_step.res"
const KEYS := [0., .14, .37, .61, .91]
# Each row is an additive angle in the donor's axes, not a replacement walk cycle.
const BONES := {
	"Shoulder.R":[Vector3.ZERO,Vector3(0.,0.,-1.),Vector3(-1.,0.,-7.5),Vector3(-1.8,-1.,-11.),Vector3(-1.8,-1.,-11.)],
	"Arm1.R":[Vector3.ZERO,Vector3.ZERO,Vector3(-.7,0.,2.),Vector3(-2.,.9,3.8),Vector3(-2.4,1.1,3.8)],
	"Arm2.R":[Vector3.ZERO,Vector3.ZERO,Vector3(.8,-1.,0.),Vector3(4.2,-2.,1.),Vector3(5.2,-2.,1.)],
	"Hand.R":[Vector3.ZERO,Vector3.ZERO,Vector3(2.1,0.,.7),Vector3(11.,-.5,1.5),Vector3(18.,-1.2,2.)],
	"FingB1.R":[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3(1.8,0.,0.),Vector3(4.,0.,.7)],
	"FingC1.R":[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3(1.4,0.,0.),Vector3(3.,0.,-.7)]
}

func _initialize() -> void:
	var creature := (load(ACTOR) as PackedScene).instantiate()
	var body := creature.find_child("Body_lod0",true,false) as MeshInstance3D
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var clip := Animation.new()
	clip.resource_name = "The step caught beside Bram’s wheel"
	clip.length = KEYS[-1]
	for name_: String in BONES:
		var bone := rig.find_bone(name_)
		var slot := -1
		for i in body.skin.get_bind_count():
			if body.skin.get_bind_name(i) == StringName(name_) or (body.skin.get_bind_name(i).is_empty() and body.skin.get_bind_bone(i) == bone):
				slot = i
				break
		if slot < 0 or bone < 0:
			push_error("Missing native Stalker joint "+name_)
			creature.free()
			quit(ERR_INVALID_DATA)
			return
		var frame := body.skin.get_bind_pose(slot).basis.inverse().orthonormalized().get_rotation_quaternion()
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath("Skeleton3D:"+name_))
		for k in KEYS.size():
			var angle: Vector3 = BONES[name_][k]
			var turn := Quaternion.from_euler(angle*(PI/180.))
			clip.rotation_track_insert_key(track,KEYS[k],(frame.inverse()*turn*frame).normalized())
	creature.free()
	var err := ResourceSaver.save(clip,DEST,ResourceSaver.FLAG_COMPRESS)
	print("Built the cart Stalker's shoulder, folded wrist and hanging fingers, ",error_string(err))
	quit(err)

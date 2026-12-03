extends SceneTree
## Bake the lateral kink in Senn's right little finger from his own named skin binds.

const CAST_INDEX := "res://data/prepared_actors.json"
const C07 := "captain_senn|res://assets_external/design_pack_v1/humans/C07_Captain_Senn.glb"
const BODY := ^"Armature/Skeleton3D/C07_MotionFittedAssembly"
const Fit := preload("res://scripts/views/senn_finger_fit.gd")
const OUTPUT := "res://assets/characters/senn_healed_little_finger.scn"

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAST_INDEX))
	var packed := load(str(catalog[C07]["path"])) as PackedScene
	var actor := packed.instantiate()
	var skin := (actor.get_node(BODY) as MeshInstance3D).skin
	var binds: Dictionary[StringName, Transform3D] = {}
	for index in skin.get_bind_count():
		binds[skin.get_bind_name(index)] = skin.get_bind_pose(index).affine_inverse()
	var middle: Transform3D = binds[&"pinky_02_r"]
	var tip: Transform3D = binds[&"pinky_03_r"]
	var ring: Transform3D = binds[&"ring_02_r"]
	var along := middle.origin.direction_to(tip.origin)
	var outside := (middle.origin - ring.origin).slide(along).normalized()
	var axis := along.cross(outside).normalized()
	# Keep the hand flat on the table. The middle joint turns out from the
	# ring finger; the last joint straightens slightly, carrying the native nail.
	var fit := Fit.new()
	fit.name = "SennHealedLittleFinger"
	fit.middle_turn = _local_turn(middle, axis, 19.0)
	fit.tip_turn = _local_turn(tip, axis, -5.0)
	var scene := PackedScene.new()
	var result := scene.pack(fit)
	if result == OK:
		result = ResourceSaver.save(scene, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	fit.free()
	actor.free()
	if result == OK:
		print("Built ", OUTPUT)
	else:
		push_error(error_string(result))
	quit(result)

func _local_turn(bind: Transform3D, axis: Vector3, degrees: float) -> Quaternion:
	var local_axis := (bind.basis.orthonormalized().inverse() * axis).normalized()
	return Quaternion(local_axis, deg_to_rad(degrees)).normalized()

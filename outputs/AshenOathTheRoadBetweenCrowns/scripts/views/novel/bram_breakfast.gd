extends RefCounted

const SCENE := "res://assets/narrative_props/prologue/bram_breakfast.tscn"
const FIGURE := "res://assets/narrative_props/prologue/bram_breakfast_figure.res"

static func available() -> bool:
	return ResourceLoader.exists(FIGURE,"ArrayMesh") and ResourceLoader.exists(SCENE,"PackedScene")

static func greet(setting: Node3D, screen: SubViewport, reduced_motion: bool) -> void:
	var person := setting.get_node_or_null("BramKett") as MeshInstance3D
	if person == null or person.mesh == null or reduced_motion: return
	var pose := person.find_blend_shape_by_name("BeforeRaisingTheHeel")
	if pose < 0: return
	person.set_blend_shape_value(pose,1.0)
	var lift := setting.create_tween()
	lift.tween_interval(.20)
	lift.tween_method(func(weight: float) -> void:
		person.set_blend_shape_value(pose,weight)
		screen.render_target_update_mode = SubViewport.UPDATE_ONCE,1.0,0.0,.77).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

static func frame(setting: Node3D) -> void:
	var person := setting.get_node_or_null("BramKett") as MeshInstance3D
	var camera := setting.get_node_or_null("Shot") as Camera3D
	if person == null or person.mesh == null or camera == null: return
	var eyes := person.to_global(person.mesh.get_meta("face_mark"))
	var bread := person.to_global(person.mesh.get_meta("loaf_mark"))
	var forward := (person.global_basis*Vector3(person.mesh.get_meta("face_forward"))).slide(Vector3.UP).normalized()
	if forward.is_zero_approx(): forward=Vector3.BACK
	var yard := setting.get_node("FreightYard") as Node3D
	yard.rotation.y = atan2(forward.x,forward.z)
	var right := Vector3.UP.cross(forward)
	var side := signf((bread-eyes).dot(right))
	var direction := (forward+right*.19*side+Vector3.UP*.025).normalized()
	var focus := eyes.lerp(bread,.40)-Vector3.UP*.054
	var size := camera.get_viewport().get_visible_rect().size
	camera.keep_aspect = Camera3D.KEEP_WIDTH if size.x < size.y else Camera3D.KEEP_HEIGHT
	var distance := maxf(.87,eyes.distance_to(bread)*1.90+.22)
	camera.look_at_from_position(focus+direction*distance,focus,Vector3.UP)

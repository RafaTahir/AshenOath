extends RefCounted

const SCENE := "res://assets/narrative_props/prologue/bram_breakfast.tscn"
const FIGURE := "res://assets/narrative_props/prologue/bram_breakfast_figure.res"

static func available() -> bool:
	return ResourceLoader.exists(FIGURE,"ArrayMesh") and ResourceLoader.exists(SCENE,"PackedScene")

static func greet(setting: Node3D, screen: SubViewport, reduced_motion: bool) -> void:
	var person := setting.get_node_or_null("BramKett") as MeshInstance3D
	if person == null or person.mesh == null: return
	var bread := person.find_blend_shape_by_name("BeforeRaisingTheHeel")
	if bread < 0: return
	var notice := person.find_blend_shape_by_name("AcrossTheYard")
	var leave := person.find_blend_shape_by_name("EyesBackToBreakfast")
	var settle := person.find_blend_shape_by_name("BowsToHisLoaf")
	if reduced_motion:
		# A single readable answer: his nearer brow goes up with the loaf.
		if notice >= 0: person.set_blend_shape_value(notice,1.)
		screen.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	_show(0.,person,screen,bread,notice,leave,settle)
	setting.create_tween().tween_method(_show.bind(person,screen,bread,notice,leave,settle),0.,2.04,2.04)


static func _show(t: float, person: MeshInstance3D, screen: SubViewport, bread: int, notice: int, leave: int, settle: int) -> void:
	if not is_instance_valid(person) or not is_instance_valid(screen): return
	# He glances across as the loaf comes up, lets the acknowledgement stand,
	# then drops his eyes to the crust before the rest of his head follows.
	person.set_blend_shape_value(bread,1.-smoothstep(.20,.97,t))
	var down := smoothstep(1.25,1.58,t)
	if notice>=0: person.set_blend_shape_value(notice,smoothstep(.04,.47,t)*(1.-down))
	if leave>=0: person.set_blend_shape_value(leave,down)
	if settle>=0: person.set_blend_shape_value(settle,smoothstep(1.52,1.99,t))
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE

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

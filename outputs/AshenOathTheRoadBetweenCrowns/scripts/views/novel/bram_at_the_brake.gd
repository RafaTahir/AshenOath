extends Node3D
## The first ledger frame returns to the hand players can see in the rut.
const BRAM := "res://assets_external/environment/forest/Wychwood_corpse_Evidence.res"
const MUD := "res://assets_external/textures/runtime/wet_mud_albedo.jpg"
const HAND := "res://assets/narrative_props/wychwood/kael_checks_bram.res"
const LEDGER := Vector3(.50,.061,-.37)
var grip: Vector3
var head: Vector3
var lens: Camera3D
var hunter: MeshInstance3D
var checking := false
var reach: Tween

static func mount(stage: Node3D, camera: Camera3D):
	if not ResourceLoader.exists(BRAM,"ArrayMesh"): return null
	var scene := load(BRAM) as ArrayMesh
	if scene == null or not scene.has_meta("rein_grip") or not scene.has_meta("carter_head"): return null
	var rut := new()
	rut.name = "BramByTheBrake"
	rut.grip = scene.get_meta("rein_grip")
	rut.head = scene.get_meta("carter_head")
	rut.lens = camera
	# This area has its own floor. The tabletop is used by the next frame.
	rut.position = Vector3(5,0,0)
	stage.add_child(rut)
	var person := MeshInstance3D.new()
	person.mesh = scene
	rut.add_child(person)
	if ResourceLoader.exists(HAND,"ArrayMesh"):
		var skin := load(HAND) as ArrayMesh
		if skin != null and skin.has_meta("neck"):
			rut.hunter = MeshInstance3D.new()
			rut.hunter.name = "KaelsHandAtTheCarter"
			rut.hunter.mesh = skin
			rut.hunter.hide()
			rut.add_child(rut.hunter)
	var bed := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(5,5)
	bed.mesh = surface
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("#766751") if ResourceLoader.exists(MUD,"Texture2D") else Color("#514435")
	if ResourceLoader.exists(MUD,"Texture2D"):
		earth.albedo_texture = load(MUD) as Texture2D
		earth.uv1_scale = Vector3(2.5,2.5,1)
	earth.roughness = .78
	bed.material_override = earth
	bed.position.y = -.002
	rut.add_child(bed)
	return rut

func show_beat(at_neck: bool, still: bool, redraw: Callable) -> void:
	if reach!=null and reach.is_valid(): reach.kill()
	checking = at_neck and is_instance_valid(hunter)
	if is_instance_valid(hunter): hunter.visible=checking
	if checking:
		var away: Vector3 = hunter.mesh.get_meta("retreat")
		hunter.position=Vector3.ZERO if still else away
		if not still:
			# The arm arrives first. Hold the two pads together on the neck
			# long enough to read before easing the hand back toward Kael.
			reach=create_tween()
			var pose := func(t: float) -> void:
				var leave := smoothstep(2.02,2.58,t)
				hunter.position=away*(1.-smoothstep(.05,.60,t)+.78*leave)
				redraw.call()
			reach.tween_method(pose,0.,2.58,2.58)
	frame()

func frame() -> void:
	if not visible: return
	if checking:
		var neck: Vector3=hunter.mesh.get_meta("neck")
		var wrist: Vector3=hunter.mesh.get_meta("wrist")
		var near_side: Vector3=hunter.mesh.get_meta("lens")
		var focus := neck.lerp(head,.20).lerp(wrist,.13)
		var close_size := get_viewport().get_visible_rect().size
		lens.keep_aspect=Camera3D.KEEP_WIDTH if close_size.x<close_size.y else Camera3D.KEEP_HEIGHT
		lens.look_at_from_position(to_global(focus+near_side*.69),to_global(focus),Vector3.UP)
		return
	var outside := (grip-head).slide(Vector3.UP).normalized()
	if outside.is_zero_approx(): outside = Vector3.BACK
	var target := grip.lerp(LEDGER,.19)
	var distance := clampf(.78+.24*grip.distance_to(LEDGER),.78,1.14)
	var direction := (outside*.58 + Vector3.UP*.90).normalized()
	var size := get_viewport().get_visible_rect().size
	lens.keep_aspect = Camera3D.KEEP_WIDTH if size.x < size.y else Camera3D.KEEP_HEIGHT
	lens.look_at_from_position(to_global(target+direction*distance),to_global(target),Vector3.UP)

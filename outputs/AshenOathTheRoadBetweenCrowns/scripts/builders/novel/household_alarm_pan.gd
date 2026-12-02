extends Node3D

const Work = preload("res://scripts/builders/novel/tabletop.gd")
const Held = preload("res://scripts/held_prop_geometry.gd")
const Sound = preload("res://scripts/core/household_pan_sound.gd")
const PATH_FROM_LAYER := "WorkAftermath/wall_pan/HouseholdPan"
const CUE := "household_pan_strike"
const REST_ANGLE := 0.09
const CONTACT_ANGLE := -0.48
const RELEASE_TIME := 0.22

var hanger: Node3D
var striker: Node3D
var face: MeshInstance3D
var knob: MeshInstance3D
var ringing_time := 0.0

static func mount(wall: Node3D) -> void:
	var pan := new()
	pan.name = "HouseholdPan"
	wall.add_child(pan)
	pan._fit()
	# Prepare this little local sound while setting out the work, ahead of Use.
	Sound.stream()

func _fit() -> void:
	set_process(false)
	var wood := Work.WOOD.darkened(0.13)
	var iron := Work.IRON.darkened(0.15)
	Work.box(self, Vector3(0, 0.47, 0), Vector3(0.11, 0.94, 0.12), wood)
	Work.box(self, Vector3(0.105, 0.835, 0.02), Vector3(0.45, 0.11, 0.095), wood)
	Work.box(self, Vector3(0, 0.864, 0.119), Vector3(0.015, 0.017, 0.15), iron)
	Work.box(self, Vector3(0.26, 0.807, 0.12), Vector3(0.015, 0.017, 0.16), iron)
	hanger = Node3D.new()
	hanger.name = "PanHanger"
	add_child(hanger)
	hanger.position = Vector3(0, 0.865, 0.15)
	var loop := TorusMesh.new()
	loop.inner_radius = 0.018
	loop.outer_radius = 0.026
	loop.rings = 12
	loop.ring_segments = 5
	Work.part(hanger, loop, Vector3(0, -0.013, 0), iron).rotation.x = PI * 0.5
	Work.box(hanger, Vector3(0, -0.109, 0), Vector3(0.038, 0.158, 0.013), iron)
	face = MeshInstance3D.new()
	face.name = "IronPan"
	face.mesh = Held.vessel(0.16, 0.125, 0.045, 0.007, 22)
	face.material_override = _pan_surface()
	face.position = Vector3(0, -0.335, -0.012)
	face.rotation.x = PI * 0.5
	hanger.add_child(face)
	striker = Node3D.new()
	striker.name = "Striker"
	add_child(striker)
	striker.position = Vector3(0.26, 0.807, 0.183)
	Work.part(striker, loop, Vector3(0, -0.015, 0), Work.LINEN.darkened(0.36)).rotation.x = PI * 0.5
	var stick := CylinderMesh.new()
	stick.top_radius = 0.012
	stick.bottom_radius = 0.016
	stick.height = 0.25
	stick.radial_segments = 9
	stick.rings = 0
	Work.part(striker, stick, Vector3(0, -0.16, 0), wood.lightened(0.14))
	var head := SphereMesh.new()
	head.radius = 0.030
	head.height = 0.071
	head.radial_segments = 10
	head.rings = 5
	knob = Work.part(striker, head, Vector3(0, -0.302, 0), wood.lightened(0.19))
	knob.name = "StrikingHead"
	_rest()

static func _pan_surface() -> StandardMaterial3D:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#524e44")
	iron.metallic = 0.44
	iron.roughness = 0.61
	return iron

## The input owner calls this once per physical blow. It owns the rhythm and
## its accessibility feedback. No timer or animation emits another cue.
static func strike(layer: Node, area: Node3D) -> void:
	if not is_instance_valid(area) or area.get("interaction_id") != "novel_alarm_test_2": return
	var game = layer.game
	var instrument = layer.get_node_or_null(PATH_FROM_LAYER)
	var source := area.global_position
	if is_instance_valid(instrument) and instrument.is_visible_in_tree():
		source = instrument.face.global_position
		var settings = game.input_router.settings_manager
		instrument._contact(settings != null and bool(settings.settings.get("reduced_motion", false)))
	if is_instance_valid(game.audio) and is_instance_valid(game.player):
		game.audio.play_spatial_event(CUE, source, game.player.global_position, 18.0, 0.0, 0.0)

func _contact(reduced: bool) -> void:
	if reduced:
		_rest()
		return
	ringing_time = 0.0
	striker.rotation.z = CONTACT_ANGLE
	hanger.rotation.z = 0.035
	set_process(true)

func _process(delta: float) -> void:
	ringing_time += delta
	var progress := minf(ringing_time / RELEASE_TIME, 1.0)
	pose_recoil(progress)
	if progress >= 1.0: _rest()

## Sample the same contact and resting positions without generating a cue.
func pose_recoil(progress: float) -> void:
	striker.rotation.z = lerpf(CONTACT_ANGLE, REST_ANGLE, 1.0 - pow(1.0 - progress, 3.0))
	hanger.rotation.z = 0.035 * cos(progress * TAU) * pow(1.0 - progress, 2.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		if is_instance_valid(striker) and is_instance_valid(hanger): _rest()

func _rest() -> void:
	set_process(false)
	striker.rotation.z = REST_ANGLE
	hanger.rotation.z = 0.0

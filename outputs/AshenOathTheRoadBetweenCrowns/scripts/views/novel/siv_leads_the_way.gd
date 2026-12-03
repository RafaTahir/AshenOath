extends Node
## Both native soles and the carrier's displacement share the director's clock.
## The unposed mesh is her balanced wait, including on Continue or a skipped shot.
const NAME := "SivTakesTheLastTwoSteps"
var carrier: MeshInstance3D
var destination: Vector3
var forward: Vector3
var track: Array
var direction: Node
var delay := 0.0
var walking := false
var complete := false

static func fitted(person: Node3D) -> bool:
	var body := person as MeshInstance3D
	return is_instance_valid(body) and body.is_visible_in_tree() and body.mesh != null \
			and body.mesh.has_meta("departure_steps") and body.find_blend_shape_by_name("LeftSole") >= 0

static func prepare(director: Node, person: Node3D) -> void:
	if director.has_node(NAME) or not fitted(person): return
	var step := new()
	step.name = NAME
	step.carrier = person as MeshInstance3D
	step.direction = director
	step.destination = person.position
	step.forward = person.basis.z.normalized()
	for authored: Dictionary in step.carrier.mesh.get_meta("departure_steps"):
		var key := authored.duplicate()
		key.index = step.carrier.find_blend_shape_by_name(key.pose)
		step.track.append(key)
	director.add_child(step)
	step.set_process(false)
	step._sample(0.)

static func depart(stage: Node3D, wait: float) -> void:
	var owner := stage.get_parent().get_node_or_null(NAME)
	if not is_instance_valid(owner): return
	owner.walking = true
	owner.delay = wait
	owner.set_process(true)
	stage.tree_exiting.connect(owner.settle,CONNECT_ONE_SHOT)

func _process(_delta: float) -> void:
	if not is_instance_valid(carrier) or not is_instance_valid(direction):
		set_process(false)
		return
	if not walking or direction.paused: return
	var t := maxf(0.,float(direction.elapsed)-delay)
	_sample(t)
	if t >= float(track.back().time): settle()

func _sample(t: float) -> void:
	for row: Dictionary in track:
		if row.index >= 0: carrier.set_blend_shape_value(row.index,0.)
	var i := 0
	while i < track.size()-2 and t > float(track[i+1].time):
		i += 1
	var a: Dictionary = track[i]
	var b: Dictionary = track[i+1]
	var portion := clampf(inverse_lerp(float(a.time),float(b.time),t),0.,1.)
	# Ease the takeoff and the arrival. Within the walk the mass continues over
	# each planted sole, including through the contact between the two strides.
	if i == 0: portion = portion*portion*(2.-portion)
	elif i == track.size()-2: portion = portion*(1.+portion-portion*portion)
	if a.index >= 0: carrier.set_blend_shape_value(a.index,1.-portion)
	if b.index >= 0: carrier.set_blend_shape_value(b.index,portion)
	var travel := lerpf(float(a.travel),float(b.travel),portion)
	carrier.position = destination+forward*(travel-float(track.back().travel))

func settle() -> void:
	if complete: return
	complete = true
	set_process(false)
	if not is_instance_valid(carrier): return
	for row: Dictionary in track:
		if row.index >= 0: carrier.set_blend_shape_value(row.index,0.)
	carrier.position = destination

func _exit_tree() -> void:
	settle()

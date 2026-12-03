extends Node3D

const SCENE := "res://assets/narrative_props/greyfen/tor_lets_go_of_the_chain.tscn"
const DURATION := 4.75
const LINKS := 25
const RUN := 16
const PITCH := .049
const FLOOR := .0155

@export var yew_costume: ArrayMesh
@export var original_shirt: ArrayMesh
@onready var figure: Node3D = $Tor
@onready var player: AnimationPlayer = $Tor/HandsAndFace
var iron: Array[MeshInstance3D] = []
var held := Vector3.ZERO
var previous_drop := -1.

static func earned(state: Node) -> bool:
	# The ambush opens the binding station. The last stroke belongs to the
	# Bell-Eater itself; legacy shrine closure does not record that defeat.
	return state.get_flag("bell_eater_defeated", false) == true and (int(state.get_flag("novel_step_chain_wedge", 0)) >= 2 or state.get_flag("novel_done_chain_wedge", false) == true)

static func passage() -> Dictionary:
	if not ResourceLoader.exists(SCENE, "PackedScene"): return {}
	return {"shots":[{"subject":"node:TorLooksAtHisOwnHand","framing":"insert","axis":Vector3(-.55,0.,1.).normalized(),
		"distance":1.38,"elevation_degrees":9.,"target_height":0.,"include_player":false,"seconds":DURATION,
		"caption":"Tor’s eyes are wet. He stares at the hand still gripping the chain. “Let go,” Kael says. Tor’s fingers open, and the iron settles in the mud."}]}

static func stage(root: Node3D, still: bool) -> void:
	var packed := load(SCENE) as PackedScene
	if packed == null: return
	var work = packed.instantiate()
	root.add_child(work)
	# The station is stored at ground level, even on a restored cemetery.
	work.show_release(still)

func _ready() -> void:
	var skin := $Tor/TorSkeleton/C04AtTheFallenChain as MeshInstance3D
	var labels: PackedStringArray = figure.get_meta("material_names")
	for i in labels.size():
		if labels[i] == "CleanShirt":
			skin.set_surface_override_material(i, original_shirt.surface_get_material(0))
		elif labels[i] != "LowerLid":
			var mat := yew_costume.surface_find_by_name(labels[i])
			if mat >= 0: skin.set_surface_override_material(i, yew_costume.surface_get_material(mat))
	held = figure.get_meta("link_held")
	var eyes: Vector3 = figure.get_meta("eyes_stares")
	var fingers: Vector3 = figure.get_meta("index_opens")
	$TorLooksAtHisOwnHand.position = eyes.lerp(fingers, .49) + Vector3.DOWN * .044
	var repaired := $Tor/BrightMend as MeshInstance3D
	var plain := $Tor/PlainLink as MeshInstance3D
	for i in LINKS:
		var link := MeshInstance3D.new()
		# Three links on, the pale weld from Tor's pre-fight repair is still there.
		link.mesh = repaired.mesh if i == 3 else plain.mesh
		$FallenLength.add_child(link)
		iron.append(link)

func show_release(still: bool) -> void:
	player.play(&"Unclasp")
	player.pause()
	if still:
		_pose(4.3)
	else:
		_pose(0.)
		create_tween().tween_method(_pose, 0., 4.30, 4.30)

func _pose(seconds: float) -> void:
	player.seek(seconds, true)
	# The thumb lifts first. The other pads stay around the iron until it
	# can actually drop between them. The end stays down after it lands.
	var falling := maxf(0.,seconds - 2.61)
	var fraction := clampf(4.905 * falling * falling / maxf(.001, held.y - FLOOR), 0., 1.)
	if is_equal_approx(previous_drop, fraction): return
	previous_drop = fraction
	var centers := PackedVector3Array([held - Vector3.UP * (held.y - FLOOR) * fraction])
	for k in range(1, LINKS):
		var path: Vector3 = centers[k-1]
		var h0 := (1. - smoothstep(0., 1., float(k-1)/RUN)) * (held.y - FLOOR)
		var h1 := (1. - smoothstep(0., 1., float(k)/RUN)) * (held.y - FLOOR)
		var held_rise := h1-h0
		var rise := held_rise*(1.-fraction)
		# Equal and opposite slack bows on the mud: adjacent links remain
		# one real pitch apart while the far, already grounded end stays put.
		var slack := sqrt(maxf(0.,held_rise*held_rise-rise*rise)) * (1. if 2*k<=RUN else -1.)
		var sweep := .010*sin((k-RUN)*.44) if k>RUN else 0.
		var stride := sqrt(maxf(0.,PITCH*PITCH-held_rise*held_rise-sweep*sweep))
		centers.append(path+Vector3(-stride,rise,slack+sweep))
	for i in iron.size():
		var axis := (centers[maxi(0,i-1)]-centers[mini(i+1,LINKS-1)]).normalized()
		if i == 0: axis = Vector3.RIGHT
		var roll := PI*.5 if i%2 else 0.
		var at_ground := 1.-smoothstep(FLOOR, FLOOR+.11, centers[i].y)
		var transverse := Vector3.UP.slide(axis).normalized().rotated(axis, roll - PI*.25*at_ground)
		iron[i].transform = Transform3D(Basis(axis, transverse, axis.cross(transverse)), centers[i])

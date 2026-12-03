extends "res://scripts/views/novel/field_stage.gd"

## The three station origins follow tor_wrist in act 2. Bank and load keep
## their original world position as the point of work moves into the yard.
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const BANK_OFFSETS := [Vector3.ZERO, Vector3(4.6,0,-2.9), Vector3(1.5,0,-3.1)]
const HINGE := Vector3(-1.24, 1.53, -1.52)
const FALLEN_ANGLE := -17.0
const SHORED_ANGLE := -4.0
var beat := -1
var rescue_drawn := 0.0

func _ready() -> void:
	if beat < 0:
		set_beat(0)

func set_beat(index: int) -> void:
	if beat == index:
		return
	beat = index
	var markers := get_node("Actors")
	for node in markers.get_children():
		markers.remove_child(node)
		node.queue_free()
	visible = beat >= 0 and beat < BANK_OFFSETS.size()
	if not visible:
		return
	var art := get_node("Mill/Art")
	for piece in ["GalleryBank", "Shores", "CaughtChain", "FreedChain"]:
		art.get_node(piece).position = BANK_OFFSETS[beat]
	art.get_node("FallenLoad").position = BANK_OFFSETS[beat] + HINGE
	art.get_node("Shores").visible = beat > 0
	art.get_node("CaughtChain").visible = beat == 0
	art.get_node("FreedChain").visible = beat > 0
	art.get_node("DressingBench").visible = beat == 1
	art.get_node("MarkingHorses").visible = beat == 2
	match beat:
		0:
			var keeper := _actor("wheelkeeper", "generic_villager_01", "kneel", Vector3(.91,.235,-.91), Vector3(.92,0,-.39))
			keeper.support = "mill_keeper"
			keeper.kneel_height = .45
			keeper.lean_degrees = 36.
			_hand(keeper, "LeftHand", Vector3(1.52,.875,-1.06))
			_hand(keeper, "RightHand", Vector3(1.15,.57,-.69))
			var tor := _actor("blacksmith_tor", "blacksmith_tor", "kneel", Vector3(.23,0,-.85), Vector3(.80,0,-.60))
			tor.support = "mill_belt"
			tor.kneel_height = .63
			tor.lean_degrees = 30.
			var nera := _actor("saga_nera", "saga_nera", "work", Vector3(-.75,0,.60), Vector3(.1,0,-1))
			_hand(nera, "RightHand", Vector3(-.65,.97,.26))
			_hand(tor, "LeftHand", Vector3(-.60,.64,-.92))
			_hand(tor, "RightHand", Vector3(-.03,1.01,-1.369))
		1:
			var tor := _actor("blacksmith_tor", "blacksmith_tor", "seated", Vector3(-.05,.49,-1.21), Vector3(.12,0,.99))
			_hand(tor, "LeftHand", Vector3(.20,.89,-.98))
			_hand(tor, "RightHand", Vector3(.04,.90,-.94))
			var mira := _actor("mira", "mira", "kneel", Vector3(.63,0,-.71), Vector3(-.82,0,-.57))
			mira.kneel_height = .50
			_hand(mira, "LeftHand", Vector3(.27,.88,-1.03))
			_hand(mira, "RightHand", Vector3(.18,.91,-.93))
		2:
			var horses := art.get_node("MarkingHorses") as Node3D
			var square := _edge(horses, "TrySquareEdge", Vector3(.23,.914,-.965), true)
			var near_edge := _edge(horses, "SillNearEdge", Vector3(-.77,.875,-.96), false)
			var far_edge := _edge(horses, "SillFarEdge", Vector3(-.73,.875,-1.16), true)
			var tor := _actor("blacksmith_tor", "blacksmith_tor", "kneel", Vector3(.69,0,-.57), Vector3(-.78,0,-.63))
			tor.support = "mill_square"
			tor.kneel_height = .70
			tor.lean_degrees = 32.
			_hand(tor, "RightHand", _thumb(square, &"square"))
			var nera := _actor("saga_nera", "saga_nera", "kneel", Vector3(-1.22,0,-1.06), Vector3(.99,0,-.06))
			nera.support = "mill_timber"
			nera.kneel_height = .75
			nera.lean_degrees = 29.
			_hand(nera, "LeftHand", _thumb(far_edge, &"far"))
			_hand(nera, "RightHand", _thumb(near_edge, &"near"))
			_edge(horses, "HeldSill", (_thumb(near_edge, &"near") + _thumb(far_edge, &"far")) * .5, false)
			_edge(horses, "BladeAtStock", Vector3(.09,.896,-.958), false)
	set_work(0.0)

# The try-square and the replacement beam are part of this single native
# trestle assembly. Each outward-facing frame sits on an actual timber face.
func _edge(horses: Node3D, label: String, at: Vector3, far: bool) -> Marker3D:
	var edge := horses.get_node_or_null(NodePath(label)) as Marker3D
	if edge == null:
		edge = Marker3D.new()
		edge.name = label
		horses.add_child(edge)
		edge.position = at
		edge.rotation.y = PI if far else 0.0
	return edge

func _thumb(edge: Marker3D, key: StringName) -> Vector3:
	var hands := get_meta(&"sill_hands", null) as Resource
	if hands == null or not hands.has_meta(key): return edge.position
	var hand: Dictionary = hands.get_meta(key)
	return edge.transform * Vector3(hand.contacts.thumb)

func set_work(progress: float) -> void:
	if beat < 0 or beat >= BANK_OFFSETS.size():
		return
	var lift := smoothstep(0.02, 0.92, clampf(progress,0.0,1.0)) if beat == 0 else 1.0
	var angle := lerpf(FALLEN_ANGLE, SHORED_ANGLE, lift)
	var load_mesh: Node3D = get_node("Mill/Art/FallenLoad")
	load_mesh.rotation.z = deg_to_rad(angle)
	if beat == 0:
		var tor := get_node("Actors/blacksmith_tor") as Marker3D
		var keeper := get_node("Actors/wheelkeeper") as Marker3D
		var nera := get_node("Actors/saga_nera") as Marker3D
		rescue_drawn = smoothstep(.56,1.,progress)
		keeper.position = Vector3(.91,.235,-.91).lerp(Vector3(.57,.235,-.13),rescue_drawn)
		tor.position = Vector3(.23,0,-.85).lerp(Vector3(-.07,0,-.25),rescue_drawn)
		var rail := Vector3(1.52,.875,-1.06)
		var free_hand := keeper.position + Vector3(.24,.31,-.06)
		keeper.get_node("LeftHand").position = keeper.transform.affine_inverse() * rail.lerp(free_hand,smoothstep(.04,.62,rescue_drawn))
		keeper.get_node("RightHand").position = keeper.transform.affine_inverse() * (keeper.position + Vector3(.24,.33,.22))
		nera.position.z = lerpf(.68,.26,smoothstep(.48,.78,progress))
		var belt := tor.get_node("RightHand") as Marker3D
		if not belt.has_meta(&"belt_axis"):
			belt.position = tor.transform.affine_inverse() * (keeper.position + Vector3(-.13,.53,.06))
		tor.get_node("LeftHand").position = tor.transform.affine_inverse() * (tor.position + Vector3(-.20,.64,.16))

func _actor(id: String, role: String, pose: String, at: Vector3, forward: Vector3) -> ActorMark:
	var marker := ActorMark.new()
	marker.name = id
	marker.position = at
	marker.rotation.y = atan2(-forward.x, -forward.z)
	marker.identity = id
	marker.role = role
	marker.pose = pose
	get_node("Actors").add_child(marker)
	return marker

func _hand(actor: Marker3D, label: String, contact: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = label
	marker.position = actor.transform.affine_inverse() * contact
	actor.add_child(marker)

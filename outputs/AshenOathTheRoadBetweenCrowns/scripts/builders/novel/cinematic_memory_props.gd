extends Node3D

const QuestManager = preload("res://scripts/quest_manager.gd")

## Objects and performances live under one shot root. The director supplies
## normalized time, so a cut can pause, skip or sample a still identically.
const Work = preload("res://scripts/builders/novel/tabletop.gd")
const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")
const FieldCast = preload("res://scripts/views/novel/field_cast.gd")
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const Writing = preload("res://scripts/views/novel/vale_waits_to_write.gd")
const GateRefusal = preload("res://scripts/builders/novel/old_gate_refusal.gd")
const WOOD := Color("#68503a")
const LINEN := Color("#968976")
const IRON := Color("#545450")

var action := ""
var moving: Node3D
var traveler_pivots: Array[Node3D] = []
var recorder: Writing
var nera: FieldCast
var source_work: Node3D
var left_grip: WeakRef
var refusal: GateRefusal

class UnsteadyGrip extends SkeletonModifier3D:
	var curl := 0.0
	var fingers: Array[int] = []

	func bind(rig: Skeleton3D) -> void:
		for finger: String in ["index", "middle", "ring", "pinky"]:
			for joint: int in [2, 3]:
				var bone := rig.find_bone("%s_0%d_l" % [finger, joint])
				if bone >= 0: fingers.append(bone)

	func _process_modification() -> void:
		var rig := get_skeleton()
		if rig == null: return
		for bone: int in fingers:
			var open := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			rig.set_bone_pose_rotation(bone, open * Quaternion(Vector3.RIGHT, curl))

func mill_action(subject: String, wrist: Node3D, cast: FieldCast) -> void:
	action = subject
	if subject == "LooseGrip":
		if cast == null or not is_instance_valid(cast.driver) or not is_instance_valid(cast.driver.skeleton): return
		var rig := cast.driver.skeleton
		var grip := UnsteadyGrip.new()
		grip.name = "UnsteadyGrip"
		rig.add_child(grip)
		grip.bind(rig)
		left_grip = weakref(grip)
	elif subject == "BindingHands":
		var tray := _mark(self, "MiraSteadiesTheSplints", Vector3.ZERO)
		tray.global_position = wrist.global_position
		tray.rotation.y = -.36
		Work.box(tray,Vector3(-.083,-.010,0),Vector3(.029,.019,.238), Color("#997c58")).rotation.z = .53
		moving = Work.box(tray,Vector3(.105,.022,-.026),Vector3(.032,.018,.223), Color("#ae9269"))
		moving.rotation.z = -.41

func dress(layer: Node, subject: String, beat: int) -> void:
	action = subject
	match subject:
		"LivingHart":
			var hart := layer.game.zone_root.find_child("WhiteHartWitnessDisplay", true, false) as Node3D
			var point := _mark(self, subject, Vector3(-1.4,1.50,-3.4))
			if hart != null: point.global_position = hart.global_position + Vector3.UP * 1.45
		"Wheel", "Wool":
			_mark(self, subject, Vector3(.23,.49,.01) if subject == "Wool" else Vector3(0,.50,0))
		"PanRim", "CalledName":
			_queue_memory(layer)
		"Crossbar", "HalvernRefuses", "RanksClose":
			_hide_work(layer, "old_gate_memory", beat)
			_gate()
			if subject != "Crossbar":
				refusal = GateRefusal.new()
				add_child(refusal)
				refusal.stage(layer.game.asset_helper)
				_mark(self, subject, refusal.focus())
		_:
			_hide_work(layer, "omitted_return", beat)
			_conversation(layer, beat)

func _hide_work(layer: Node, scene: String, beat: int) -> void:
	var site := layer.stations.get("novel_%s_%d" % [scene, beat]) as Node3D
	if not is_instance_valid(site) or site.is_queued_for_deletion(): return
	var work := site.get_node_or_null("Workpiece") as Node3D
	if work != null and work.visible:
		source_work = work
		source_work.hide()

func _exit_tree() -> void:
	if left_grip != null:
		var grip := left_grip.get_ref() as UnsteadyGrip
		if is_instance_valid(grip):
			grip.active = false
			grip.queue_free()
	if recorder != null:
		recorder.release()
		recorder = null
	if nera != null:
		nera.release()
		nera = null
	if is_instance_valid(source_work) and not source_work.is_queued_for_deletion(): source_work.show()

static func _mark(parent: Node3D, label: String, at: Vector3) -> Marker3D:
	var point := Marker3D.new()
	point.name = label
	parent.add_child(point)
	point.position = at
	return point

static func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 10
	shape.top_radius = radius
	shape.bottom_radius = radius * 1.08
	shape.height = a.distance_to(b)
	var stick := Work.part(parent, shape, (a + b) * .5, color)
	stick.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return stick

static func place_stool(parent: Node3D, x: float, z: float, yaw: float) -> Marker3D:
	var seat := _mark(parent, "Stool", Vector3(x,0,z))
	seat.rotation.y = yaw
	for i in 3:
		var phi := TAU * float(i) / 3.0
		var radial := Vector3(cos(phi),0,sin(phi))
		_rod(seat, radial * .21, radial * .13 + Vector3.UP*.41, .032, WOOD)
	for i in 3:
		Work.box(seat, Vector3(0,.438,-.135+i*.135),Vector3(.44-abs(i-1)*.045,.066,.13),WOOD.lightened(.034*i))
	return seat

func _conversation(layer: Node, beat: int) -> void:
	# The seats do not teleport when Kael crosses to the board for his account.
	var place := _mark(self, "PlaceOfConversation", Vector3(-2.3,0,1.0) if beat == 1 else Vector3.ZERO)
	place_stool(place, -.75, -.19, -.58)
	place_stool(place, .83, .27, .46)
	var stone := CylinderMesh.new()
	stone.radial_segments = 9
	stone.top_radius = .55
	stone.bottom_radius = .58
	stone.height = .20
	var table := Work.part(place, stone, Vector3(0,.18,-.15), Color("#645e52"))
	table.scale = Vector3(1.25,1,.75)
	var board := Work.box(place, Vector3(0,.306,-.15),Vector3(1.12,.043,.49),WOOD.darkened(.19))
	board.rotation.y = -.04
	if beat < 2:
		_seat_nera(layer, place)
		if beat == 1:
			var sheet := Paper.leaf(board,Vector3(-.17,.028,0),-.05)
			recorder = Writing.seat(layer,place,sheet)
			_mark(place,"BlankBoard",place.to_local(sheet.global_position))
			_mark(place,"PenWaits",place.to_local(sheet.to_global(Vector3(.026,.052,.020))))
			_mark(place,"NeraTurns",Vector3(.83,1.23,.27))
			return
		match action:
			"Stools": _mark(place, action, Vector3(.04,.59,-.05))
			"OpenSide": _mark(place, action, Vector3(1.10,.58,.42))
		return
	var correction := str(layer.game.story_state.get_flag("novel_kael_correction", ""))
	var own_sheet := Paper.leaf(board, Vector3(-.30,.028,-.02), -.12)
	var weight := SphereMesh.new()
	weight.radius = .055
	weight.height = .046
	Work.part(own_sheet, weight, Vector3(-.125,.024,-.055), Color("#625d50"))
	# The witness's text is never made legible here.
	var own_fold := Work.box(own_sheet,Vector3(0,.012,0),Vector3(.345,.015,.215), Work.PAPER.darkened(.06))
	own_fold.rotation.y = .02
	var separate := Paper.leaf(board, Vector3(.26,.030,.024), .07)
	match correction:
		"protected":
			separate.scale.x = .70
			Work.box(separate,Vector3(0,.012,-.04),Vector3(.35,.02,.12),Work.PAPER.darkened(.08))
			Work.box(separate,Vector3(.07,.024,0),Vector3(.015,.012,.235), LINEN.darkened(.45))
		"named":
			Paper.inscribe(separate, "Kael", Paper.IRON_GALL)
	match action:
		"OwnAccount": _mark(place, action, place.to_local(own_sheet.global_position))
		"NamedPage", "CrewFold", "BlankSheet": _mark(place, action, place.to_local(separate.global_position))
		_: _mark(place, action, Vector3(.0,.32,-.15))
	if action == "ClearPlace": moving = separate

func _seat_nera(layer: Node, place: Node3D) -> void:
	var quests := layer.game.quests as QuestManager
	if quests != null and quests.is_active("side_escort_04"): return
	var seat := ActorMark.new()
	seat.name = "NeraSeat"
	seat.identity = "saga_nera"
	seat.role = "saga_nera"
	seat.pose = "seated"
	place.add_child(seat)
	seat.position = Vector3(.83,.46,.27)
	seat.rotation.y = .57 if action == "PenWaits" else 1.40
	var performance := FieldCast.new()
	if performance.take(layer.game, self, seat, seat.identity, seat.role, {}, true):
		nera = performance
		if action == "NeraTurns": moving = seat

func _queue_memory(layer: Node) -> void:
	if action == "PanRim":
		var child := _person(layer, Vector3(.06,0,-.08), .69, 0)
		child.rotation.y = -.60
		moving = _mark(self, "SuspendedPan", Vector3(-.12,.54,.02))
		# The handle, rim and projecting side catch the light at knee height.
		_rod(moving, Vector3.ZERO, Vector3(.047,-.22,0), .015, WOOD)
		var iron := CylinderMesh.new()
		iron.radial_segments = 24
		iron.top_radius = .11
		iron.bottom_radius = .089
		iron.height = .086
		Work.part(moving, iron, Vector3(.052,-.25,0),IRON.lightened(.24))
		var lip := TorusMesh.new()
		lip.inner_radius = .093
		lip.outer_radius = .115
		lip.rings = 18
		lip.ring_segments = 6
		Work.part(moving,lip,Vector3(.052,-.207,0),IRON.lightened(.49))
		var inside := CylinderMesh.new()
		inside.top_radius = .096
		inside.bottom_radius = .095
		inside.height = .002
		Work.part(moving,inside,Vector3(.052,-.205,0),IRON.darkened(.48))
		_mark(self, action, Vector3(-.07,.30,.04))
	else:
		for i in 3:
			var person := _person(layer, Vector3(-.87+.90*i, 0,-.28-.28*(i%2)), [1.0,.92,1.04][i], i)
			traveler_pivots.append(person)
		var heads_visible := traveler_pivots.any(func(person: Node3D) -> bool: return not person.has_node("RoadShadow"))
		_mark(self, action, Vector3(.0,1.25,-.36) if heads_visible else Vector3(.0,.04,-.70))

func _person(layer: Node, foot: Vector3, height_scale: float, index: int) -> Node3D:
	var pivot := _mark(self, "Traveler_%d" % index, foot)
	pivot.scale = Vector3.ONE * height_scale
	var roles: Array[String] = ["villager_female_human", "villager_worker_human", "villager_hooded_human"]
	var role := roles[index]
	var path: String = layer.game.asset_helper.role_resource_path(role, true)
	if not path.is_empty() and ResourceLoader.exists(path):
		var person := layer.game.asset_helper.spawn_visual_role(role, "characters") as Node3D
		if person != null:
			pivot.add_child(person)
			if layer.game._configure_npc_animation(person, "gate_traveler_%d" % index):
				var driver := person.get_node_or_null("CharacterAnimationDriver")
				if driver != null: driver.set_distance_suspended(false)
			return pivot
	# The old road may arrive before an optional villager pack. Show the
	# movement as cast shadows on the earth while those assets are absent.
	var shade := Color("#32382f")
	var body := _mark(pivot, "RoadShadow", Vector3(0,.017,-.03))
	for offset: Vector3 in [Vector3(-.14,0,.07),Vector3(.13,0,.05)]:
		var footfall := SphereMesh.new()
		footfall.radius = .14
		footfall.height = .013
		Work.part(body,footfall,offset,shade).scale.z = 1.6
	var shadow := SphereMesh.new()
	shadow.radius = .25
	shadow.height = .013
	Work.part(body,shadow,Vector3(.03,0,-.39),shade).scale.z = 2.15
	Work.part(body,shadow,Vector3(.08,0,-.95),shade).scale = Vector3(.52,1,.64)
	return pivot

func _gate() -> void:
	var rail := _mark(self, "GateTimbers", Vector3(0,0,-.15))
	for side: float in [-1.,1.]:
		Work.box(rail,Vector3(side*1.05,.88,0),Vector3(.17,1.76,.20),WOOD.darkened(.14))
	for i in 12:
		Work.box(rail,Vector3(-.91+i*.166,.77,.014),Vector3(.16,1.54,.09),WOOD.lightened(.024*(i%3)))
	for h: float in [.42,1.35]:
		Work.box(rail,Vector3(0,h,.085),Vector3(2.04,.09,.07),WOOD.darkened(.17))
	for x: float in [-.86,.87]:
		for y: float in [.88,1.04]:
			Work.box(rail,Vector3(x,y,.15),Vector3(.073,.043,.17),IRON.darkened(.21))
		Work.box(rail,Vector3(x,.96,.23),Vector3(.073,.20,.046),IRON)
	moving = Work.box(rail,Vector3(0,.966,.147),Vector3(1.95,.111,.081),WOOD.lightened(.09))
	moving.name = "GateBar"
	Work.box(moving,Vector3(.91,0,0),Vector3(.119,.126,.096),IRON)
	if action == "Crossbar": _mark(self, action, Vector3(.35,.96,.05))

func shrine_door() -> void:
	action = "ShrineDoor"
	var porch := _mark(self, "PorchJamb", Vector3(0,0,-1.42))
	for x: float in [-.76,.76]:
		Work.box(porch,Vector3(x,1.01,0),Vector3(.17,2.02,.16),WOOD.darkened(.19))
	Work.box(porch,Vector3(0,2.01,0),Vector3(1.67,.12,.17),WOOD)
	moving = _mark(porch, "DoorHinge", Vector3(-.70,.02,0))
	for i in 7:
		Work.box(moving,Vector3(.10+i*.196,.91,0),Vector3(.189,1.82,.074),WOOD.lightened(.025*(i%3)))
	for y: float in [.38,1.42]:
		Work.box(moving,Vector3(.59,y,.049),Vector3(1.10,.068,.048),IRON.darkened(.15))
	Work.box(moving,Vector3(1.13,1.0,.09),Vector3(.19,.048,.10),IRON)
	_mark(self, action, Vector3(0,.93,-1.10))

func pose(t: float) -> void:
	if recorder != null: recorder.present(t if action == "PenWaits" else 0.)
	match action:
		"LooseGrip":
			if left_grip != null:
				var grip := left_grip.get_ref() as UnsteadyGrip
				if is_instance_valid(grip):
					grip.curl = .39 * smoothstep(.10,.37,t) * (1.0 - smoothstep(.43,.67,t))
		"BindingHands":
			moving.position.x = lerpf(.105,.054,smoothstep(.21,.83,t))
			moving.position.z = lerpf(-.026,.008,smoothstep(.12,.68,t))
		"CalledName":
			for i in traveler_pivots.size():
				var turn := smoothstep(.12+.11*i, .51+.12*i, t)
				traveler_pivots[i].rotation.y = lerpf(-.50+.12*i,.78+.20*i,turn)
		"NeraTurns":
			if moving != null: moving.rotation.y = lerpf(1.40,.57,smoothstep(.17,.72,t))
		"PanRim":
			moving.rotation.z = .16 * sin(TAU*t*1.5) - .06
		"Crossbar":
			moving.position.x = lerpf(-.95,.0,smoothstep(.12,.80,t))
		"HalvernRefuses", "RanksClose":
			moving.position.x = 0.0
			refusal.pose(t, action == "RanksClose")
		"ShrineDoor":
			moving.rotation.y = lerpf(-.16,-1.55,smoothstep(.06,.89,t))
		"ClearPlace":
			moving.position.x = lerpf(.26,.53,smoothstep(.22,.88,t))

extends RefCounted

const Woodwork = preload("res://scripts/builders/novel/tabletop.gd")
const Places = preload("res://scripts/builders/novel/working_places.gd")
const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")
const Artist = preload("res://scripts/views/novel/field_cast.gd")
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const CARTER_AT_THE_DOORS := "res://assets/narrative_props/greyfen/carter_at_the_doors.tscn"
const INK := Color("#382c29")
const CLOTH := Color("#756653")
const LIGHT_WOOD := Color("#967350")

static func mark(root: Node3D, id: String, point: Vector3) -> Node3D:
	var node := Marker3D.new()
	node.name = id
	root.add_child(node)
	node.position = point
	return node

static func stage(layer: Node, scene: String, beat: int, _phase: String, shot: int, root: Node3D) -> void:
	match scene:
		"bracken_brick":
			if beat == 1: preload("res://scripts/views/novel/cinematic_bracken_basket.gd").stage(root)
		"graves_in_spring": _spring_graves(layer, root, beat, shot)
		"chain_wedge":
			if beat == 0: preload("res://scripts/views/novel/tor_feeds_the_chain.gd").stage(layer, root, shot, _still(layer))
			elif beat == 1: preload("res://scripts/views/novel/tor_lets_go_of_the_chain.gd").stage(root, _still(layer))
			elif beat == 2: preload("res://scripts/views/novel/tor_sets_out_evins_plant.gd").stage(layer, root, shot, _still(layer))
		"blanket_count":
			preload("res://scripts/views/novel/passenger_keeps_his_pot.gd").stage(root, shot, _still(layer))
		"two_doors":
			var middle := mark(root, "BurialDoors", Vector3(0.12, 0.18, 0))
			_door(middle, -1.12)
			_door(middle, 0)
			mark(middle, "DoorLatch", Vector3(-1.43, 0.095, 0.16))
			if shot >= 1 and ResourceLoader.exists(CARTER_AT_THE_DOORS):
				var carter := load(CARTER_AT_THE_DOORS) as PackedScene
				if carter != null:
					var figure := carter.instantiate() as MeshInstance3D
					root.add_child(figure)
					if figure.has_method("place_in_shot"):
						figure.call("place_in_shot", shot == 1 and not _still(layer))
		"loaned_bell": _bell(layer, root, shot)
		"bell_return": _returned_bell(layer, root, shot)
		"tally_house": Paper.receipt(root)
		"freight_sill":
			var saved := str(layer.game.story_state.get_flag("novel_freight_saved", ""))
			preload("res://scripts/views/novel/cinematic_freight_sill.gd").dress(root, saved, shot, _still(layer))
		"rook_schedule":
			if beat == 1: _ladle(layer, root)
			else:
				Paper.schedule(root)
				var grip := root.find_child("CrewBook", true, false) as Node3D
				_worker(layer, root, "route_crew_reader", "villager_female_human", Vector3(0.42,0,-0.43), Vector3.ZERO, "work", grip)
		"culvert": _line(layer, root)
		"seals": Paper.order(root, beat == 2)
		"pear_and_broth": _hatch(root)
		"grain_lane": _assembly(layer, root, beat, shot)
		"open_road_ferry":
			mark(root, "LandingMark", Vector3(0, 0.65, 0))
		_:
			if scene.begins_with("spring_"): _spring(layer, root, scene)

static func _door(root: Node3D, x: float) -> void:
	var frame := mark(root, "Bier", Vector3(x, -0.13, 0))
	for i in 5:
		Woodwork.box(frame, Vector3(-0.35 + i * 0.18, 0.035, 0), Vector3(0.174, 0.07, 1.8), LIGHT_WOOD.darkened(i % 3 * 0.08))
	for z: float in [-0.6, 0.6]:
		Woodwork.box(frame, Vector3(0, 0.082, z), Vector3(0.85, 0.042, 0.075), Woodwork.WOOD)
	Woodwork.box(frame, Vector3(-0.30, 0.104, 0.16), Vector3(0.17, 0.043, 0.053), Woodwork.IRON)
	# Linen drawn over each occupied door; the third strip of earth stays open.
	var cloth := _linen(frame, true, Woodwork.LINEN.lightened(0.065 if x < 0 else 0))
	cloth.position = Vector3(0.028, 0.10, 0)
	cloth.rotation.y = 0.026 if x < 0 else -0.035

## Cut selvages and a few raised folds give the cloth a legible edge in raking
## light. The separate adults under the doors have shoulders, feet and a head
## beneath unbroken linen; the hand-sized bell cloth folds back on itself.
static func _linen(parent: Node3D, shroud: bool, tint: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width_steps := 16
	var length_steps := 32 if shroud else 12
	for j in range(length_steps + 1):
		var t := float(j) / length_steps
		for i in range(width_steps + 1):
			var u := 2.0 * float(i) / width_steps - 1.0
			var across := _linen_point(u + 0.002, t, shroud) - _linen_point(u - 0.002, t, shroud)
			var along := _linen_point(u, t + 0.002, shroud) - _linen_point(u, t - 0.002, shroud)
			surface.set_normal(along.cross(across).normalized())
			var selvedge := absf(u) > 0.91 or t < 0.035 or t > 0.965
			surface.set_color(tint.darkened(0.09 if selvedge else 0.022 * (1.0 + sin(8.0 * u + t * 5.0))))
			surface.add_vertex(_linen_point(u, t, shroud))
	for j in length_steps:
		for i in width_steps:
			var corner := j * (width_steps + 1) + i
			var next := corner + width_steps + 1
			for k: int in [corner, corner + 1, next, corner + 1, next + 1, next]: surface.add_index(k)
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var fabric := StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo = true
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = 0.97
	mesh.material_override = fabric
	parent.add_child(mesh)
	return mesh

static func _linen_point(u: float, t: float, shroud: bool) -> Vector3:
	var dome := maxf(0.0, 1.0 - u * u)
	if not shroud:
		return Vector3(u * (0.035 + 0.004 * sin(5.0 * t)), 0.008 * cos(7 * u - 4 * t) + 0.006 * sin(11 * t) + 0.005 * u, (t - 0.5) * 0.064 + 0.004 * sin(3.0 * u))
	var shoulder := exp(-pow((t - 0.30) / 0.125, 2))
	var head := exp(-pow((t - 0.12) / 0.074, 2))
	var waist := exp(-pow((t - 0.53) / 0.21, 2))
	var foot := exp(-pow((t - 0.90) / 0.075, 2))
	var width := 0.186 + 0.095 * shoulder + 0.071 * waist - 0.026 * t
	var height := 0.044 + 0.185 * head + 0.173 * shoulder + 0.110 * waist + 0.093 * foot
	var fold := 0.015 * sin(u * 11.0 + t * 19.0) * (0.35 + absf(u)) * sin(PI * t)
	var taper := smoothstep(0.0, 0.085, t) * (1.0 - smoothstep(0.94, 1.0, t))
	return Vector3(u * width + 0.018 * sin(4.1 * t), 0.008 + maxf(0.0, height * dome + fold) * taper, (t - 0.5) * 1.72)

static func bell_passage(custody: String, first: Dictionary, closing: Dictionary) -> Dictionary:
	return preload("res://scripts/views/novel/elna_bell_hands.gd").passage(custody,first,closing,_bell)

static func _bell(layer: Node, root: Node3D, shot: int, performance: Variant=null) -> void:
	var mouth:=mark(root,"BellMouth",Vector3(.20,1.02,.22))
	var bell:=borrowed_bell()
	if bell==null: return
	root.add_child(bell)
	if performance!=null and performance.hold(root,bell,mouth,shot): return
	# The outfit or hand solver can be unavailable on an older streamed visit.
	# Keep the original bell detail and authored account without moving a body.
	var elna:=preload("res://scripts/views/novel/field_cast.gd").resident(layer.game.zone_root,"widow_elna")
	var rig:=elna.find_child("Skeleton3D",true,false) as Skeleton3D if is_instance_valid(elna) else null
	bell.global_position=mouth.global_position
	bell.rotation.x=-1.92
	var wrist:=rig.find_bone("hand_r") if is_instance_valid(rig) else -1
	if wrist>=0 and elna.is_visible_in_tree():
		var capture: Callable=func() -> void:
			if not is_instance_valid(bell) or not is_instance_valid(rig): return
			var hand:=rig.to_global(rig.get_bone_global_pose(wrist).origin)
			bell.global_position=hand-bell.global_basis*Vector3(.012,.186,.001)
			mouth.global_position=bell.to_global(Vector3(0,.012,0))
		capture.call()
		rig.skeleton_updated.connect(capture)
		root.tree_exiting.connect(_stop_bell_follow.bind(rig,capture),CONNECT_ONE_SHOT)

static func borrowed_bell() -> Node3D:
	var native := Woodwork.keepsake("elna_bell")
	if native == null: return null
	var bell := native.instantiate() as Node3D
	if bell == null: return null
	preload("res://scripts/views/novel/harl_bell_leather.gd").thread_through(bell)
	# Elna's wadding travels with the casting. Leave its empty clapper eye visible.
	var wadding := _linen(bell,false,Woodwork.LINEN)
	wadding.position = Vector3(.012,.024,.009)
	wadding.rotation = Vector3(.08,.16,-.27)
	wadding.scale = Vector3(.77,.65,.77)
	return bell

static func _stop_bell_follow(rig: Skeleton3D, follow: Callable) -> void:
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(follow):
		rig.skeleton_updated.disconnect(follow)

static func _returned_bell(layer: Node, root: Node3D, shot: int) -> void:
	var home := layer.get_node_or_null("WorkAftermath/bell_home") as Node3D
	if shot == 1:
		var board := Paper.desk(root)
		if home != null: board.global_position = home.to_global(Vector3(0.78, 0.68, 0.12))
		Paper.cemetery_rubbing(board)
		return
	var hanger := layer.get_node_or_null("WorkAftermath/bell_home/ReturnedBellHanger") as Node3D
	if hanger == null or _still(layer): return
	# The real keepsake settles on its peg. Keep it silent: Harl lost the clapper.
	hanger.rotation.z = -0.10
	var sway := root.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(hanger, "rotation:z", 0.055, 0.40)
	sway.tween_property(hanger, "rotation:z", -0.022, 0.36)
	sway.tween_property(hanger, "rotation:z", 0.0, 0.34)
	root.tree_exiting.connect(_rest_bell.bind(hanger), CONNECT_ONE_SHOT)

static func _rest_bell(hanger: Node3D) -> void:
	if is_instance_valid(hanger): hanger.rotation.z = 0.0

static func _still(layer: Node) -> bool:
	var router = layer.game.input_router
	return router != null and router.settings_manager != null and bool(router.settings_manager.settings.get("reduced_motion", false))

## Stage an anonymous worker in an existing role. Only the shot owns this
## transform. On skip, the same cast release path returns its clock and bones.
static func _worker(layer: Node, root: Node3D, id: String, role: String, feet: Vector3, facing: Vector3, pose: String, grip: Node3D = null) -> Artist:
	var point := ActorMark.new()
	point.name = id + "Mark"
	point.identity = id
	point.role = role
	point.pose = pose
	root.add_child(point)
	point.position = feet
	point.rotation.y = atan2(feet.x - facing.x, feet.z - facing.z)
	if grip != null:
		var hand := mark(point, "RightHand", Vector3.ZERO)
		hand.global_position = grip.global_position
		var contact := RemoteTransform3D.new()
		grip.add_child(contact)
		contact.update_rotation = false
		contact.update_scale = false
		contact.remote_path = contact.get_path_to(hand)
	var artist := Artist.new()
	if artist.take(layer.game, root, point, id, role):
		root.tree_exiting.connect(artist.release, CONNECT_ONE_SHOT)
		return artist
	return null

static func _ladle(layer: Node, root: Node3D) -> void:
	var table := mark(root, "ServingLadle", Vector3(0.55, 0.71, 0.31))
	Woodwork.box(table, Vector3(0, -0.20, 0), Vector3(0.95, 0.1, 0.53), Woodwork.WOOD)
	var pot := Woodwork.dress(table, "meal", -0.15)
	pot.scale = Vector3.ONE * 1.23
	var dip := mark(table, "Ladle", Vector3(-0.12, 0.16, 0))
	dip.rotation.z = -0.47
	var cup := SphereMesh.new()
	cup.radius = 0.065
	cup.height = 0.09
	Woodwork.part(dip, cup, Vector3.ZERO, Woodwork.IRON)
	Woodwork.box(dip, Vector3(0.028, 0.16, 0), Vector3(0.029, 0.33, 0.024), LIGHT_WOOD).rotation.z = -0.18
	var handle := mark(dip, "LadleHandle", Vector3(0.053, 0.29, 0))
	_worker(layer, root, "kitchen_server", "villager_female_human", Vector3(0.75, 0, -0.18), table.position, "work", handle)
	if _still(layer): return
	var lift := dip.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	lift.tween_property(dip, "position", Vector3(0.23, 0.29, 0), 1.05)
	lift.tween_property(dip, "rotation:z", -0.95, 0.32)
	lift.tween_property(dip, "position", Vector3(-0.12, 0.16, 0), 1.0)
	lift.tween_property(dip, "rotation:z", -0.47, 0.32)

static func _line(layer: Node, root: Node3D) -> void:
	var dip := mark(root, "LineGrip", Vector3(0.0, 1.10, 0.10))
	var line := CylinderMesh.new()
	line.top_radius = 0.021
	line.bottom_radius = 0.021
	line.height = 1.65
	line.radial_segments = 10
	var rope := Woodwork.part(dip, line, Vector3.ZERO, Color("#967b53"))
	rope.rotation.z = PI * 0.47
	for i in 4:
		var binding := CylinderMesh.new()
		binding.height = 0.017
		binding.top_radius = 0.024
		binding.bottom_radius = 0.024
		Woodwork.part(rope, binding, Vector3(0, -0.17 + i * 0.055, 0), CLOTH.darkened(0.25))
	# The slack comes tight where the second bearer takes the load.
	var first := mark(dip, "PayingHand", Vector3(0.31, 0.0, 0))
	var second := mark(dip, "TakingHand", Vector3(-0.30, 0.0, 0))
	var paying := _worker(layer, root, "culvert_line_first", "villager_human", Vector3(0.56,0,-0.14), dip.position, "brace_load", first)
	var taking := _worker(layer, root, "culvert_line_second", "villager_human", Vector3(-0.49,0,-0.16), dip.position, "brace_load", second)
	var still := _still(layer)
	_follow_rope(1.0 if still else 0.0, rope, dip, first, second, paying, taking)
	if still: return
	# Render the tightened line through the two fingers actually holding it.
	var track := _follow_rope.bind(rope, dip, first, second, paying, taking)
	rope.create_tween().tween_method(track, 0.0, 1.0, 2.6)

static func _follow_rope(amount: float, rope: Node3D, dip: Node3D, first: Node3D, second: Node3D, paying: Artist, taking: Artist) -> void:
	first.position.x = lerpf(0.31, 0.44, amount)
	second.position.y = lerpf(-0.05, 0.05, amount)
	var a := dip.to_local(_fingers(paying, first))
	var b := dip.to_local(_fingers(taking, second))
	var span: Vector3 = a - b
	if span.length() < 0.08: return
	rope.position = (a + b) * 0.5
	rope.basis = Basis(Quaternion(Vector3.UP, span.normalized())).scaled_local(Vector3(1, (span.length() + 0.70) / 1.65, 1))

static func _fingers(worker: Artist, fallback: Node3D) -> Vector3:
	if worker == null or not is_instance_valid(worker.driver) or not is_instance_valid(worker.driver.skeleton):
		return fallback.global_position
	var rig := worker.driver.skeleton
	var digit := rig.find_bone("middle_01_r")
	return rig.to_global(rig.get_bone_global_pose(digit).origin) if digit >= 0 else fallback.global_position

static func _hatch(root: Node3D) -> void:
	for i in 2:
		var frame := mark(root, "CorrectedSlip" if i == 0 else "HalfMeasure", Vector3(-0.63 + i * 1.13, 0.87, 0))
		Woodwork.box(frame, Vector3(0,-0.17,-0.1), Vector3(1.05,0.09,0.58), Woodwork.WOOD)
		for side in [-1, 1]:
			Woodwork.box(frame, Vector3(side * 0.48, 0.20,-0.30), Vector3(0.09,0.83,0.08), LIGHT_WOOD)
		Woodwork.box(frame, Vector3(0,0.57,-0.30), Vector3(1.04,0.10,0.08), LIGHT_WOOD)
		var paper := Paper.leaf(frame, Vector3(0,-0.11,0.10), 0.03)
		Paper.inscribe(paper, "Corrected" if i == 0 else "Half measure", INK)
		var measure := CylinderMesh.new()
		measure.top_radius = 0.13
		measure.bottom_radius = 0.105
		measure.height = 0.15
		Woodwork.part(frame, measure, Vector3(0.27, -0.048, -0.09), LIGHT_WOOD)
		var flour := SphereMesh.new()
		flour.radius = 0.114
		flour.height = 0.12 if i == 0 else 0.026
		Woodwork.part(frame, flour, Vector3(0.27, 0.036, -0.09), Color("#d9cbb2"))

static func _assembly(layer: Node, root: Node3D, beat: int, shot: int) -> void:
	var chair := mark(root, "WitnessChair", Vector3(-0.52, 0, -0.23))
	Places._build(chair, "rest_chair", "")
	if beat == 2:
		var book := mark(root, "HearingCopy", Vector3(0.85, 0.35, -0.10))
		Woodwork.dress(book, "copy", -0.32)
		return
	mark(root, "GrainLane", Vector3(0.03, 0.65, 0.8))
	var passer := layer.game.asset_helper.spawn_visual_role("villager_human", "characters") as Node3D
	if passer == null: return
	root.add_child(passer)
	passer.position = Vector3(-1.65 if shot == 0 else 0.52, 0.0, 0.72)
	passer.rotation.y = -PI / 2
	if not _still(layer) and layer.game._configure_npc_animation(passer, "grain_carrier"):
		var driver := passer.get_node_or_null("CharacterAnimationDriver")
		if driver != null:
			driver.process_mode = Node.PROCESS_MODE_PAUSABLE
			driver.set_distance_suspended(false)
			driver.set_locomotion_motion(Vector3(0.60, 0, 0), true)
	var sack := SphereMesh.new()
	sack.radius = 0.17
	sack.height = 0.37
	Woodwork.part(passer, sack, Vector3(0.14,0.95,-0.20), Woodwork.LINEN)
	if _still(layer): return
	var travel := passer.create_tween()
	travel.tween_property(passer, "position:x", 0.52 if shot == 0 else 2.00, 3.6 if shot == 0 else 2.9)

static func _spring(layer: Node, root: Node3D, scene: String) -> void:
	# Reframe the actual permanent work. All six result props exist after the
	# accepted final action has refreshed WorkingPlaces, including on Continue.
	var work := layer.get_node_or_null("WorkAftermath/" + scene) as Node3D
	if work == null: return
	var display := mark(root, "SpringWork", Vector3.ZERO)
	display.global_transform = work.global_transform
	match scene:
		"spring_witness":
			var corner := Paper.leaf(display, Vector3(-0.02,0.362,0.01), -0.12)
			Paper.inscribe(corner, "Public copy", INK)
			Woodwork.box(corner, Vector3(0.14,0.007,0.06), Vector3(0.055,0.009,0.047), Woodwork.PAPER.lightened(0.30)).rotation.y = -0.28
			mark(display, "ThumbWear", Vector3(0.12,0.38,0.10))
		"spring_mercy":
			var lid := work.find_child("Lid", true, false) as MeshInstance3D
			var surface := 0.0
			if lid != null and lid.mesh != null:
				# The two band rivets beneath the packet are 20 mm above the lid
				# hinge. The highest part of the mesh is the handle behind them.
				surface = display.to_local(lid.to_global(Vector3.UP * 0.020)).y
			# The level packet spans both raised bands of the closed strongbox.
			var fold := Paper.leaf(display, Vector3(0, surface, 0), 0.03) as MeshInstance3D
			fold.position.y -= fold.get_aabb().position.y
			Woodwork.box(fold, Vector3(0.08,0.009,0), Vector3(0.013,0.011,0.22), CLOTH)
			Paper.inscribe(fold, "Keeper’s terms", INK)
			mark(display, "PacketFold", fold.position + Vector3.UP * 0.015)
		"spring_duty":
			mark(display, "WatchBowl", Vector3(0,0.22,0))
		"spring_ash":
			var crop := mark(display, "CleanSeed", Vector3(0.29,0.11,0))
			for i in 9:
				var seed := SphereMesh.new()
				seed.radius = 0.015
				seed.height = 0.023
				Woodwork.part(crop, seed, Vector3(i % 3 * 0.033, 0.02, -0.16 + i * 0.03), LIGHT_WOOD.lightened(0.25))
		"spring_concord":
			var slip := mark(display, "ShiftSlip", Vector3(-0.01,0.57,0.108))
			Woodwork.box(slip, Vector3.ZERO, Vector3(0.25,0.17,0.014), Woodwork.PAPER)
			Woodwork.box(slip, Vector3(0,0.014,0.01), Vector3(0.14,0.008,0.012), INK).rotation.z = 0.11
		"spring_open_road":
			_worker(layer, display, "siv_father", "villager_human", Vector3(0,0.515,0.015), Vector3(0,0,-0.8), "seated")
			var joint := mark(display, "ChairJoint", Vector3(0.23,0.44,-0.20))
			var peg := CylinderMesh.new()
			peg.top_radius = 0.018
			peg.bottom_radius = 0.018
			peg.height = 0.018
			Woodwork.part(joint, peg, Vector3.ZERO, LIGHT_WOOD.lightened(0.18)).rotation.z = PI / 2

## Reuse Oren's painted face and Sella's actual knot; the spring light falls
## across those same marks. The two close-ups share one resting position.
static func _spring_graves(layer: Node, root: Node3D, beat: int, shot: int) -> void:
	if beat == 0:
		var cloth_scene := Woodwork.keepsake("oren_crow", "wrapped")
		if cloth_scene == null: return
		var cloth := cloth_scene.instantiate() as Node3D
		root.add_child(cloth)
		cloth.rotation.x = -PI / 2.0
		var wrapping := cloth.get_node("FoldedGreyCloth") as MeshInstance3D
		var folded := cloth.transform * wrapping.transform * wrapping.get_aabb()
		cloth.position.y = -folded.position.y + 0.008
		var crow_scene := load("res://assets/narrative_props/crow/OrenShrineCrow.tscn") as PackedScene
		if crow_scene == null: return
		var crow := crow_scene.instantiate() as Node3D
		root.add_child(crow)
		crow.rotation = Vector3(-1.05, 0.06, -0.13)
		var token := crow.get_node("Token") as MeshInstance3D
		var brass := crow.transform * token.transform * token.get_aabb()
		crow.position.y = cloth.position.y + folded.end.y - brass.position.y
		var faded := StandardMaterial3D.new()
		faded.albedo_color = Color("#a26859")
		faded.roughness = 0.94
		(crow.get_node("RedCord") as MeshInstance3D).material_override = faded
		mark(crow, "SpringCordKnot", (crow.get_node("CordAnchor") as Node3D).position)
		mark(crow, "SpringCrowLetters", Vector3(0, -0.015, 0.002))
		return
	var graves := layer.get_node_or_null("WorkAftermath/family_graves") as Node3D
	if graves == null: return
	var flowers := mark(root, "SpringGraveCourt", Vector3.ZERO)
	flowers.global_transform = graves.global_transform
	# WorkingPlaces planted these three stems at the family graves on burial.
	# The camera returns to the actual flowers. Only their light changes.
	mark(flowers, "SpringFamilyFlowers", Vector3(0.39, 0.13, 0.02))
	mark(flowers, "SpringLastFlower", Vector3(0.78, 0.12, 0.0))
	for index in 3:
		var sunlight := SpotLight3D.new()
		root.add_child(sunlight)
		var target := flowers.to_global(Vector3(index * 0.39, 0.04, 0.04 * (index % 2)))
		sunlight.global_position = target + Vector3(0.32, 0.70, 0.26)
		sunlight.look_at(target, Vector3.UP)
		sunlight.spot_range = 1.45
		sunlight.spot_angle = 19.0 + 2.0 * index
		sunlight.light_color = Color("#ffedc9")
		sunlight.light_energy = [0.65, 0.44, 0.57 if shot == 1 else 0.06][index]

extends RefCounted

## Each cut is tied to an existing act beat. A cut after a receipt can see its
## committed state; the scenes themselves never write it.
const Props = preload("res://scripts/builders/novel/cinematic_memory_props.gd")
const Field = preload("res://scripts/views/novel/field_performances.gd")
const BurialCoat = preload("res://scripts/builders/novel/oren_grave_coat.gd")
const Graveside = preload("res://scripts/views/novel/mira_beside_the_graves.gd")
const WILLOW_ART := "res://assets/narrative_props/field/willow.tscn"

static func resolve(scene_id: String, beat_index: int, phase: String, state: Node) -> Dictionary:
	var shots: Array[Dictionary] = []
	match scene_id:
		"tor_wrist":
			match [beat_index, phase]:
				[0, "before"]:
					shots = [_cut("MillFloor", "pair", 4.4, "The wheelkeeper is still under the gallery.", "wood_contact"),
						_cut("LoadedHand", "insert", 3.8, "Tor’s right hand still grips the wheelkeeper’s belt.")]
				[1, "before"]:
					shots = [_cut("LooseGrip", "insert", 4.8, "His left hand stays open."),
						_cut("Cratewood", "insert", 3.9, "Two strips of cratewood. Linen already unwound.", "wood_contact"),
						_cut("BindingHands", "pair", 4.0, "Mira brings the edges level.")]
				[2, "before"]:
					shots = [_cut("MeasureHand", "pair", 4.6, "Tor gives the width with his right hand."),
						_cut("Square", "insert", 4.1, "The square lies across the new sill.", "wood_contact"),
						_cut("ReceivingHands", "pair", 5.5, "Nera holds the timber to his mark.")]
		"willow_frame":
			match [beat_index, phase]:
				[0, "before"]:
					shots = [_cut("Coil", "insert", 3.6, "Loose rope lies at the willow stone.", "river_current")]
				[1, "before"]:
					shots = [_cut("Knot", "insert", 3.5, "The knot bears against the stone."),
						_cut("BranchShoe", "insert", 4.4, "A tied lace catches on the low branch.", "wychwood_drop"),
						_cut("FarShoe", "insert", 3.9, "The other shoe is just below it.")]
				[2, "before"]:
					shots = [_cut("Bearers", "pair", 5.0, "Kael takes one end. Mira has the other.", "cloth_wind"),
						_cut("Rest", "insert", 3.6, "Two lengths of timber keep the frame clear of the mud.")]
				[3, "after"]:
					shots = [_cut("ShrineDoor", "pair", 4.7, "The door opens the width of the frame.", "wood_contact")]
				[4, "after"]:
					if state.get_flag("novel_oren_buried", false) == true:
						var coat := _cut("CoatButton", "insert", 4.1, "The lowest button catches the light.", "cloth_wind")
						if state.get_flag("opening_coat_sheltered", false) == true:
							coat.subject = "node:RememberedCuff"
							coat.caption = "Three crooked red stitches. Kael knows this cuff from Anwen’s bench."
							coat.axis = Vector3(-0.17, 0, 0.53)
							coat.distance = 0.54
						shots = [_cut("ThreeGraves", "pair", 4.7, "Bram. Sella. Oren.")]
						if Graveside.available() and ResourceLoader.exists(WILLOW_ART, "PackedScene"):
							var touch := _cut("MirasFingersAtTheGraves", "insert", 4.2, "Mira’s fingers brush Kael’s uninjured right hand. He lets his hand stay.")
							touch.history_index = 2
							touch.axis = Vector3(.18,0,1)
							touch.distance = .82
							touch.elevation_degrees = 12.0
							shots.append(touch)
						coat.history_index = 1
						shots.append(coat)
		"omitted_return":
			match [beat_index, phase]:
				[0, "after"]:
					shots = [_cut("Stools", "pair", 5.1, "The stools sit at an angle."),
						_cut("OpenSide", "pair", 4.4, "From Nera’s seat the way to the road is clear.", "cloth_wind")]
				[1, "before"]:
					shots = [_cut("BlankBoard", "insert", 4.3, "Kael remembers writing, “We withdrew under orders.”", "record_page"),
						_cut("NeraTurns", "reaction", 5.3, "At the word “retreat,” Nera looks toward the road."),
						_cut("PenWaits", "insert", 4.1, "Vale waits with the pen clear of the paper." if ResourceLoader.exists("res://assets/characters/vale_waits_to_write.res", "ArrayMesh") else "The page stays blank.")]
				[2, "before"]:
					var correction := str(state.get_flag("novel_kael_correction", ""))
					match correction:
						"named":
							shots = [_cut("OwnAccount", "insert", 4.0, "Nera’s account stays on her side of the stone."),
								_cut("NamedPage", "insert", 4.3, "Kael’s name is on the correction.", "record_page"),
								_cut("TwoSheets", "pair", 4.3, "There is a hand’s breadth between the pages.")]
						"protected":
							shots = [_cut("OwnAccount", "insert", 4.0, "Nera’s account stays on her side of the stone."),
								_cut("CrewFold", "insert", 4.3, "The crew’s correction is folded inward.", "record_page"),
								_cut("TwoSheets", "pair", 4.3, "The private fold stays apart from Nera’s page.")]
						"declined":
							shots = [_cut("OwnAccount", "insert", 4.0, "Nera keeps her own page."),
								_cut("BlankSheet", "insert", 4.3, "The unused sheet has no mark on it.", "record_page"),
								_cut("ClearPlace", "pair", 4.3, "Vale leaves the space between the stools open.")]
		"old_gate_memory":
			match [beat_index, phase]:
				[0, "before"]:
					shots = [_cut("Wheel", "pair", 4.6, "A wheel has come loose on the old road.", "wood_contact"),
						_cut("Wool", "insert", 3.8, "Wool holds the split spoke together.")]
				[1, "after"]:
					shots = [_cut("PanRim", "insert", 4.8, "The saucepan taps the child’s knee."),
						_cut("CalledName", "pair", 5.4, "Someone calls “Avel.” Three people turn.", "cloth_wind")]
				[2, "after"]:
					if bool(state.get_flag("novel_saw_old_gate", false)):
						shots = [_cut("Crossbar", "insert", 3.6, "The keepers asked for concealment without bloodshed.", "wood_contact"),
							_cut("HalvernRefuses", "reaction", 3.4, "Halvern refuses the command."),
							_cut("RanksClose", "reaction", 4.1, "His own men take hold of him.", "cloth_wind")]
				[3, "before"]:
					shots = [_cut("LivingHart", "reaction", 5.1, "The Hart stands in the grass again.", "forest_breath"),
						_cut("Workpiece", "insert", 3.9, "The packet lies open. The next question is yours.")]
	return {} if shots.is_empty() else {"shots": shots}

static func _cut(subject: String, framing: String, seconds: float, caption: String, cue: String = "") -> Dictionary:
	var shot := {"subject": subject if subject == "site" else "node:" + subject,
		"framing": framing, "seconds": seconds, "caption": caption, "cue": cue}
	if subject == "site": return shot
	# Cut from the same side of each action. Mill and gate read left to right;
	# Nera keeps her open shoulder and the unobstructed lane within the two-shot.
	shot.include_player = subject == "Bearers"
	shot.axis = Vector3(.25,0,1)
	match subject:
		"Coil":
			shot.axis = Vector3.RIGHT
			shot.distance = .69
		"BranchShoe": shot.axis = Vector3(.5,0,.866)
		"FarShoe": shot.axis = Vector3(-.68,0,1)
		"Knot": shot.axis = Vector3(1,0,.52)
		"Stools", "OpenSide", "NeraTurns": shot.axis = Vector3(-.82,0,-.76)
		"BlankBoard": shot.axis = Vector3(1,0,.20)
		"PenWaits":
			shot.axis = Vector3(.54,0,.84)
			shot.elevation_degrees = 21.0
		"Workpiece":
			shot.distance = .69
			shot.target_height = .35
		"LivingHart":
			shot.axis = Vector3(.60,0,1)
			shot.target_height = .42
		"HalvernRefuses", "RanksClose": shot.axis = Vector3(.04,0,1)
		"LoadedHand": shot.axis = Vector3(1,0,.22)
		"LooseGrip": shot.axis = Vector3(-.72,0,.90)
		"MeasureHand", "Square":
			shot.axis = Vector3(-.28,0,1)
			shot.elevation_degrees = 31.
		"ReceivingHands":
			shot.axis = Vector3(.72,0,.60)
			shot.elevation_degrees = 34.
	# The Avel call and Halvern's refusal move in opposite directions:
	# show who turns, then bring the attention to the person refusing.
	match subject:
		"CalledName": shot.opening_fov_offset = -5.0
		"HalvernRefuses": shot.opening_fov_offset = 4.0
		"NeraTurns": shot.opening_fov_offset = 3.0
	match subject:
		"CoatButton": shot.distance = .35
		"BranchShoe", "FarShoe", "Cratewood", "Square", "Wool", "PanRim": shot.distance = .57
		"Knot": shot.distance = .86
		"LivingHart": shot.distance = 7.35
		"HalvernRefuses": shot.distance = 1.67
		"RanksClose": shot.distance = 1.58
		"LoadedHand", "LooseGrip": shot.distance = .82
		"BlankBoard", "PenWaits", "OwnAccount", "NamedPage", "CrewFold", "BlankSheet": shot.distance = .64
		"BindingHands": shot.distance = 1.78
		"MeasureHand": shot.distance = 1.15
		"ReceivingHands": shot.distance = 1.20
		"TwoSheets", "ClearPlace": shot.distance = 1.63
		"Crossbar": shot.distance = .97
		"CalledName", "ShrineDoor", "ThreeGraves": shot.distance = 2.70
	return shot

static func apply(layer: Node, scene_id: String, beat_index: int, phase: String, shot_index: int, root: Node3D) -> void:
	var entry := resolve(scene_id, beat_index, phase, layer.game.story_state)
	var shots: Array = entry.get("shots", [])
	if shot_index < 0 or shot_index >= shots.size(): return
	var subject := str(shots[shot_index].subject).trim_prefix("node:")
	if subject in ["site", "Workpiece"]: return
	var field := layer.get_node_or_null("FieldPerformances") as Field
	var stage: Node3D
	if field != null and field.ground_key == scene_id and field.ground_index == beat_index:
		stage = field.ground
	match scene_id:
		"tor_wrist":
			_mill(root, stage, subject)
			if subject in ["LooseGrip", "BindingHands"]:
				var hand := root.get_node(NodePath(subject)) as Node3D
				var cast := field.leases.get("blacksmith_tor") as Field.Artist if field != null else null
				var props := Props.new()
				props.name = "MemoryProps"
				root.add_child(props)
				props.mill_action(subject, hand, cast)
		"willow_frame":
			_willow(root, field, stage, subject, layer.game)
		"omitted_return", "old_gate_memory":
			var props := Props.new()
			props.name = "MemoryProps"
			root.add_child(props)
			props.dress(layer, subject, beat_index)
	set_progress(root, 0.0)

static func set_progress(root: Node3D, progress: float) -> void:
	var props := root.get_node_or_null("MemoryProps") as Props
	if props != null: props.pose(clampf(progress, 0.0, 1.0))
	Graveside.pose(root, progress)

static func _mark(root: Node3D, label: String, reference: Node3D, at: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = label
	root.add_child(marker)
	marker.global_position = reference.to_global(at) if reference != null else root.to_global(at)

static func _contact(root: Node3D, stage: Node3D, subject: String, path: String, fallback: Vector3) -> void:
	var actor := stage.get_node_or_null(NodePath(path)) as Node3D if stage != null else null
	_mark(root, subject, actor if actor != null else stage, Vector3.ZERO if actor != null else fallback)

static func _mill(root: Node3D, stage: Node3D, subject: String) -> void:
	match subject:
		"MillFloor": _mark(root, subject, stage, Vector3(.74,.71,-.92))
		"LoadedHand": _contact(root, stage, subject, "Actors/blacksmith_tor/RightHand", Vector3(.78,.765,-.85))
		"LooseGrip": _contact(root, stage, subject, "Actors/blacksmith_tor/LeftHand", Vector3(.20,.89,-.98))
		"Cratewood": _mark(root, subject, stage, Vector3(.65,.51,-1.24))
		"BindingHands": _contact(root, stage, subject, "Actors/mira/RightHand", Vector3(.18,.91,-.93))
		"MeasureHand", "Square", "ReceivingHands":
			# Both hands are available in the same stationary Reduced Motion frame.
			_contact(root, stage, "MeasureHand", "Actors/blacksmith_tor/RightHand", Vector3(.23,.914,-.94))
			_contact(root, stage, "Square", "Mill/Art/MarkingHorses/BladeAtStock", Vector3(.09,.896,-.958))
			_contact(root, stage, "ReceivingHands", "Mill/Art/MarkingHorses/HeldSill", Vector3(-.75,.875,-1.06))

static func _willow(root: Node3D, field: Field, stage: Node3D, subject: String, game: Node) -> void:
	match subject:
		"Coil": _mark(root, subject, stage, Vector3(-.29,.04,.35))
		"Knot": _mark(root, subject, stage, Vector3(-1.04,.34,1.79))
		"BranchShoe":
			_mark(root, subject, stage, Vector3(.02,.92,-.70))
			if field != null:
				var table := field.layer.game.zone_root.get_node_or_null("LivingWork_toma_after/SupportedWorkTable") as MeshInstance3D
				var lace := root.get_node("BranchShoe") as Node3D
				if table != null and table.is_visible_in_tree() and (table.global_transform * table.get_aabb()).grow(.12).has_point(lace.global_position):
					# Toma's optional worktable crosses this specific branch.
					table.hide()
					root.tree_exiting.connect(table.show, CONNECT_ONE_SHOT)
		"FarShoe":
			var cloth := stage.get_node_or_null("Bank/CoveredOren") as Node3D if stage != null else null
			if cloth != null: _mark(root, subject, cloth, Vector3(.007,-.069,1.69))
			else: _mark(root, subject, null, Vector3(.24,.10,.48))
		"Bearers":
			var frame := field.carry if field != null else null
			if is_instance_valid(frame): _mark(root, subject, frame, Vector3(0,.52,.98))
			else: _mark(root, subject, stage, Vector3(0,.74,-.36))
		"Rest": _mark(root, subject, stage, Vector3(.07,.14,.52))
		"ShrineDoor":
			var props := Props.new()
			props.name = "MemoryProps"
			root.add_child(props)
			props.shrine_door()
		"ThreeGraves", "CoatButton", "RememberedCuff", "MirasFingersAtTheGraves":
			# The source stage usually retires with the last receipt. Reuse the
			# actual graves and coat mesh for this cut without replaying burial.
			if stage == null and ResourceLoader.exists(WILLOW_ART):
				var art := load(WILLOW_ART) as PackedScene
				var graves := art.instantiate() as Node3D
				root.add_child(graves)
				graves.set_beat(4)
				stage = graves
			var graves_mesh := stage.get_node_or_null("Graves") as MeshInstance3D if is_instance_valid(stage) else null
			if subject == "MirasFingersAtTheGraves":
				Graveside.place(root, graves_mesh, game)
				_mark(root, "ThreeGraves", graves_mesh, Vector3(-.16,.23,-.70))
				for label: String in ["RememberedCuff", "CoatButton"]:
					var original := BurialCoat.feature(graves_mesh, label == "RememberedCuff")
					if original != null: _mark(root, label, original, Vector3.ZERO)
			elif subject == "ThreeGraves":
				_mark(root, subject, graves_mesh if graves_mesh != null else stage, Vector3(-.16,.23,-.70))
			else:
				var detail := BurialCoat.feature(graves_mesh, subject == "RememberedCuff")
				if detail != null: _mark(root, subject, detail, Vector3.ZERO)

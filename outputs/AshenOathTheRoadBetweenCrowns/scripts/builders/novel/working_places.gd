extends Node3D

const Workpiece = preload("res://scripts/builders/novel/tabletop.gd")
## Physical results of completed work remain after the corresponding Use target
## retires. Each arrangement is created once per resident sector.
const PLACES := {
	"greyfen":[["novel_bell_custody","returned","bell_home",[-4.6,7.5],"elna_bell","returned"],
		["novel_oren_buried",true,"family_graves",preload("res://scripts/cemetery_staging.gd").WILLOW_FAMILY_GRAVES,"grave_flowers",""]],
	"cemetery":[["novel_oren_buried",true,"family_graves",preload("res://scripts/cemetery_staging.gd").STANDALONE_FAMILY_GRAVES,"grave_flowers",""]],
	"old_mill":[["novel_tor_braced",true,"measuring_bench",[-2.4,8.6],"work_bench",""]],
	"lantern_reach":[["novel_done_hearth_cover",true,"relief_place",[-4.0,5.1],"rest_chair",""],["novel_load_limits_known",true,"load_board",[2.3,1.8],"load_board",""]],
	"hearthward":[["novel_first_beds",true,"guest_bed",[-5.5,4.2],"guest_bed",""],["novel_alarm_heard",true,"wall_pan",[2.7,5.7],"wall_pan",""]],
	"hart_glade":[["final_covenant","ash","burnt_bed",[-3.0,6.3],"burnt_bed",""]]
}

const COURT_DOORS := [[12.05,8.55],[13.17,8.55]]
const OLD_DOORS := [[-4.4,8.7],[-1.1,7.8]]

const SPRING_WORK := {
	"greyfen":[["witness",[-2.0,6.3],"public_copy"],["mercy",[-2.0,6.3],"closed_case"]],
	"hart_glade":[["duty",[1.9,5.8],"watch_meal"],["ash",[1.9,5.8],"seed_bed"]],
	"hearthward":[["concord",[-2.6,6.1],"shift_board"],["open_road",[2.8,6.8],"rest_chair"]]
}

static func project(owner: Node, zone: String, state: Node, testing_household_pan: bool = false) -> void:
	var rows: Array = PLACES.get(zone,[]).duplicate()
	if zone in ["greyfen", "cemetery"]:
		var layout: Array = COURT_DOORS if zone == "greyfen" else OLD_DOORS
		var steps := int(state.get_flag("novel_step_two_doors",0))
		for index in mini(steps,2):
			rows.append(["novel_oren_buried",false,"bram_door" if index == 0 else "second_door",layout[index],"laid_door",""])
	if zone == "assembly":
		if int(state.get_flag("novel_step_grain_lane",0)) > 0: rows.append(["novel_edition",1,"grain_by_scales",[-1.87,5.4],"cleared_sack",""])
		if state.get_flag("novel_assent_separated",false): rows.append(["novel_assent_separated",true,"food_register",[1.67,5.7],"food_register",""])
	for work: Array in SPRING_WORK.get(zone,[]):
		rows.append(["novel_done_spring_"+str(work[0]),true,"spring_"+str(work[0]),work[1],work[2],""])
	if rows.is_empty(): return
	var layer: Node3D = owner.get_node_or_null("WorkAftermath")
	for row: Array in rows:
		var present := _matches(state.get_flag(row[0],false), row[1])
		if row[2] == "wall_pan": present = present or testing_household_pan
		if row[2]=="burnt_bed": present = present and bool(state.get_flag("final_choice_completed",false))
		if layer == null:
			if not present: continue
			layer = Node3D.new()
			layer.name = "WorkAftermath"
			owner.add_child(layer)
		var object := layer.get_node_or_null(str(row[2])) as Node3D
		if object == null and present:
			object = Node3D.new()
			object.name = str(row[2])
			layer.add_child(object)
			object.position = Vector3(row[3][0],0,row[3][1])
			_build(object,str(row[4]),str(row[5]))
		if object != null: object.visible = present
		if present and row[2] == "family_graves":
			_project_covered_turf(object, _matches(state.get_flag("bog_core_fate", ""), "returned"))
		if present and row[2] == "guest_bed":
			preload("res://scripts/builders/novel/hearthward_bedside.gd").project(object, str(state.get_flag("novel_sailcloth", "")))

static func _project_covered_turf(graves: Node3D, returned: bool) -> void:
	var turf := graves.get_node_or_null("CoveredTurf") as Node3D
	if turf != null:
		turf.visible = returned
		return
	if not returned: return
	var flower := graves.get_node_or_null("OrenFlower") as MeshInstance3D
	if flower == null: return
	# The stalk leans; follow its planted end in either cemetery layout.
	var foot := flower.transform * Vector3(0, flower.get_aabb().position.y, 0)
	turf = Node3D.new()
	turf.name = "CoveredTurf"
	graves.add_child(turf)
	turf.position = Vector3(foot.x, 0, foot.z)
	turf.rotation.y = -0.16
	# Two low edges of sod meet over a continuous bed of earth. Only a
	# narrow line of darker soil shows between them.
	var sod := SphereMesh.new()
	sod.radius = 0.5
	sod.height = 1.0
	sod.radial_segments = 10
	sod.rings = 3
	var earth := Workpiece.part(turf, sod, Vector3(0, 0.016, 0), Color("#514737"))
	earth.scale = Vector3(0.32, 0.105, 0.19)
	var back := Workpiece.part(turf, sod, Vector3(-0.008, 0.031, -0.037), Color("#5e6047"))
	back.scale = Vector3(0.31, 0.088, 0.13)
	back.rotation.y = -0.045
	var front := Workpiece.part(turf, sod, Vector3(0.008, 0.029, 0.041), Color("#585b43"))
	front.scale = Vector3(0.30, 0.088, 0.13)
	front.rotation.y = 0.065

static func _matches(saved: Variant, expected: Variant) -> bool:
	if typeof(saved) == typeof(expected): return saved == expected
	# JSON reloads whole-number flags as floats. Other flag types are distinct.
	return (saved is int or saved is float) and (expected is int or expected is float) and saved == expected

static func _build(root: Node3D, kind: String, variant: String) -> void:
	match kind:
		"elna_bell":
			var bell := Workpiece.keepsake(kind, variant)
			if bell != null:
				Workpiece.box(root, Vector3(0, 0.45, 0), Vector3(0.12, 0.9, 0.11), Workpiece.WOOD)
				Workpiece.box(root, Vector3(0, 0.815, 0.112), Vector3(0.012, 0.013, 0.16), Workpiece.IRON)
				Workpiece.box(root, Vector3(0, 0.819, 0.19), Vector3(0.024, 0.029, 0.012), Workpiece.IRON)
				var hanger := Node3D.new()
				hanger.name = "ReturnedBellHanger"
				root.add_child(hanger)
				hanger.position = Vector3(0, 0.815, 0.145)
				var body := bell.instantiate() as Node3D
				hanger.add_child(body)
				# The model's Grip marker places the handle on the peg.
				var grip := body.get_node_or_null("Grip") as Marker3D
				if grip != null: body.position = -grip.position
		"oren_crow":
			var prop := Workpiece.keepsake(kind,variant)
			if prop != null:
				var instance := prop.instantiate() as Node3D
				var hook := Workpiece.box(root,Vector3(0,0.35,0),Vector3(0.12,0.70,0.11),Workpiece.WOOD)
				hook.rotation.z = -0.015
				instance.position = Vector3(0,0.68,0)
				root.add_child(instance)
		"laid_door": Workpiece.dress(root,"door")
		"cleared_sack": Workpiece.dress(root,"load")
		"food_register": Workpiece.dress(root,"ledger")
		"public_copy":
			Workpiece.dress(root,"ledger")
			Workpiece.dress(root,"copy").position.x = 0.79
		"closed_case":
			Workpiece.dress(root,"strongbox")
		"watch_meal":
			Workpiece.dress(root,"meal")
			Workpiece.dress(root,"post").position.x = 0.60
		"seed_bed":
			Workpiece.dress(root,"seed_bed")
		"shift_board":
			_build(root,"load_board","")
			for i in 3:
				var slip := Workpiece.box(root,Vector3(-0.15+0.13*i,0.52,0.09),Vector3(0.11,0.16,0.014),Workpiece.PAPER)
				slip.rotation.z = -0.08*i
		"grave_flowers":
			for i in 3:
				var stem := Workpiece.box(root,Vector3(i*0.39,0.12,0.04*(i%2)),Vector3(0.012,0.23,0.012),Color("#586141"))
				if i == 2: stem.name = "OrenFlower"
				stem.rotation.z = 0.2*i
				Workpiece.box(stem,Vector3(0,0.12,0),Vector3(0.051,0.034,0.044),Color("#dcce9e"))
		"guest_bed":
			Workpiece.dress(root,"frame",0.12)
			Workpiece.box(root,Vector3(0,0.36,0),Vector3(0.64,0.16,1.25),Workpiece.LINEN)
			Workpiece.box(root,Vector3(0,0.47,-0.42),Vector3(0.46,0.11,0.30),Workpiece.PAPER)
		"rest_chair","work_bench":
			var width := 0.55 if kind=="rest_chair" else 1.00
			for x in [-1,1]:
				for z in [-1,1]: Workpiece.box(root,Vector3(x*width*0.42,0.24,z*0.21),Vector3(0.07,0.48,0.07),Workpiece.WOOD)
			Workpiece.box(root,Vector3(0,0.48,0),Vector3(width,0.09,0.54),Workpiece.WOOD)
			if kind=="rest_chair":
				Workpiece.box(root,Vector3(0,0.69,0.22),Vector3(width,0.40,0.07),Workpiece.WOOD)
			else: Workpiece.dress(root,"order",0.52)
		"wall_pan":
			preload("res://scripts/builders/novel/household_alarm_pan.gd").mount(root)
		"load_board":
			Workpiece.dress(root,"post")
			Workpiece.box(root,Vector3(0,0.60,0.04),Vector3(0.54,0.30,0.06),Workpiece.WOOD)
			for i in 6:
				Workpiece.box(root,Vector3(-0.20+0.08*i,0.62,0.086),Vector3(0.023,0.12 if i<4 else 0.065,0.008),Workpiece.PAPER)
		"burnt_bed":
			Workpiece.box(root,Vector3(0,0.015,0),Vector3(1.6,0.03,0.85),Color("#39342e"))
			for i in 3:
				Workpiece.box(root,Vector3(-0.4+i*0.4,0.12,0.18*(i%2)),Vector3(0.033,0.23,0.033),Workpiece.PAINT).rotation.z = 0.13*i

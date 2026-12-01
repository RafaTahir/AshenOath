extends Node3D

const Workpiece = preload("res://scripts/builders/novel/tabletop.gd")
## Physical results of completed work remain after the corresponding Use target
## retires. Each arrangement is created once per resident sector.
const PLACES := {
	"greyfen":[["novel_bell_custody","returned","bell_home",[-4.6,7.5],"elna_bell","returned"],
		["novel_oren_buried",true,"family_graves",preload("res://scripts/cemetery_staging.gd").WILLOW_FAMILY_GRAVES,"grave_flowers",""]],
	"record_hall":[["novel_hinge_open",true,"opened_refusal_chest",[-4.7,1.7],"pried_case",""]],
	"cemetery":[["novel_oren_buried",true,"family_graves",[-2.2,7.4],"grave_flowers",""]],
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

static func project(owner: Node, zone: String, state: Node) -> void:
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

static func _matches(saved: Variant, expected: Variant) -> bool:
	if typeof(saved) == typeof(expected): return saved == expected
	# JSON reloads whole-number flags as floats. Other flag types are distinct.
	return (saved is int or saved is float) and (expected is int or expected is float) and saved == expected

static func _build(root: Node3D, kind: String, variant: String) -> void:
	match kind:
		"elna_bell","oren_crow":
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
		"pried_case":
			var box_prop := Workpiece.dress(root,"strongbox")
			Workpiece.loosen_chest(box_prop,1.0)
			var book := box_prop.find_child("WrappedVolume",true,false) as Node3D
			if book != null: book.visible = false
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
		"wall_pan","load_board":
			Workpiece.dress(root,"post")
			if kind=="wall_pan":
				var pan := CylinderMesh.new()
				pan.height = 0.045
				pan.top_radius = 0.16
				pan.bottom_radius = 0.13
				Workpiece.part(root,pan,Vector3(0,0.53,0.11),Workpiece.IRON).rotation.x = PI/2
			else:
				Workpiece.box(root,Vector3(0,0.60,0.04),Vector3(0.54,0.30,0.06),Workpiece.WOOD)
				for i in 6:
					Workpiece.box(root,Vector3(-0.20+0.08*i,0.62,0.086),Vector3(0.023,0.12 if i<4 else 0.065,0.008),Workpiece.PAPER)
		"burnt_bed":
			Workpiece.box(root,Vector3(0,0.015,0),Vector3(1.6,0.03,0.85),Color("#39342e"))
			for i in 3:
				Workpiece.box(root,Vector3(-0.4+i*0.4,0.12,0.18*(i%2)),Vector3(0.033,0.23,0.033),Workpiece.PAINT).rotation.z = 0.13*i

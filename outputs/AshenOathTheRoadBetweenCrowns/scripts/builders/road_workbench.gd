extends "res://scripts/interactable.gd"

const Orders = preload("res://scripts/models/road_work_orders.gd")
const SITING := {
	"wychwood": Vector3(-9.22,0,3.72), "old_mill": Vector3(-9.66,0,8.54),
	"marsh_crossing": Vector3(-4.3,0,11.65), "record_hall": Vector3(4.55,0,-5.8),
	"hearthward": Vector3(-2.45,0,-0.95)
}
const WOOD := Color("664630")
const CLOTH := Color("d9c8a0")
const STAIN := Color("804039")
var region: String
var marks: Array[MeshInstance3D] = []
var seal: MeshInstance3D
var revision := 0

static func build(context: ZoneBuildContext) -> bool:
	if not SITING.has(context.zone_id): return true
	var bench := new()
	bench.place(context)
	return true

func place(context: ZoneBuildContext) -> void:
	region = context.zone_id
	var host: Node = context.construction_host()
	setup(Orders.key(region),"village_place",str(Orders.SITES[region][2]))
	state_label = "Work"
	position = SITING[region]
	context.add_node(self)
	build_collision(1.65)
	host._connect_interactable(self)
	ZoneBuildContext.add_collision_box(self,"Worktop",Vector3(0,0.44,0),Vector3(1.58,0.88,0.68))
	host._add_visual_box_child(self,"Top",Vector3(0,0.82,0),Vector3(1.58,0.12,0.68),WOOD.lightened(0.14))
	for side in [-1,1]:
		host._add_visual_box_child(self,"Trestle",Vector3(0.62*side,0.38,0),Vector3(0.11,0.76,0.55),WOOD)
	host._add_visual_box_child(self,"Rail",Vector3(0,0.4,0),Vector3(1.3,0.1,0.08),WOOD)
	# Walk-in bay. The walls own their collision separately from the table so
	# the back of the shed can never count as a clear line to its contents.
	if region in ["wychwood","old_mill"]:
		context.dress_structure(self,"sawyer")
		for side in [-1,1]:
			var edge := position+Vector3(1.44*side,0,0)
			for depth in [-0.76,1.52]:
				context.make_collision_box("SawPost",edge+Vector3(0,1.39,depth),Vector3(.17,2.78,.19))
			context.make_collision_box("SawRailInfill",edge+Vector3(0,.44,.38),Vector3(.132,.88,2.26))
		context.make_collision_box("ShiftBack",position+Vector3(0,1.16,-.76),Vector3(2.85,2.32,.13))
		# The old thin visual plank was below the prop collision threshold.
		# Keep the external orbit out of the boards and the work bay accessible.
		context.make_collision_box("RainBoards",position+Vector3(0,2.811,.38),Vector3(3.41,.399,2.91))
		context.make_collision_box("ShiftLintel",position+Vector3(0,2.648,1.52),Vector3(3.15,.205,.17))
	# The number of objects follows the number of operations.
	match region:
		"wychwood":
			for x in [-0.42,0.05]:
				var vessel := MeshInstance3D.new()
				var bucket := CylinderMesh.new()
				bucket.radial_segments = 12
				bucket.rings = 1
				bucket.height = 0.36
				bucket.top_radius = 0.19
				bucket.bottom_radius = 0.14
				vessel.mesh = bucket
				vessel.position = Vector3(x,1.06,0)
				vessel.material_override = host._mat(WOOD)
				add_child(vessel)
				marks.append(host._add_visual_box_child(self,"BlueTie",Vector3(x,1.23,0.17),Vector3(0.08,0.16,0.05),Color("60899b")))
		"marsh_crossing":
			for i in 3:
				var x := -0.48+0.36*i
				var height := 0.68 if i == 1 else 0.34
				host._add_visual_box_child(self,"Shutter",Vector3(x,0.88+height/2,0),Vector3(0.29,height,0.09),WOOD)
				marks.append(host._add_visual_box_child(self,"Brass",Vector3(x,0.88+height/2,0.055),Vector3(0.2,height*0.8,0.03),Color("dba349")))
		_:
			for i in 2:
				var x := -0.43+i*0.52
				var h := 0.035 if region=="record_hall" else 0.16
				host._add_visual_box_child(self,"Fold",Vector3(x,0.88+h/2,0),Vector3(0.4,h,0.49),CLOTH)
				marks.append(host._add_visual_box_child(self,"Binding",Vector3(x,0.89+h,0),Vector3(0.08,0.022,0.5),STAIN))
	seal = host._add_visual_box_child(self,"ShiftSeal",Vector3(0.57,0.94,0),Vector3(0.18,0.12,0.2),Color("ba8b42"))
	project(context.story_state)

func project(state: Node) -> void:
	var saved: Variant = state.get_flag(Orders.key(region),{})
	var count := int(saved.get("count",0)) if saved is Dictionary else 0
	for i in marks.size(): marks[i].visible = i < count
	seal.visible = count == marks.size()
	state_label = "Read" if seal.visible else "Work"

func visit(game: Node, warning: String = "") -> void:
	var branch := Orders.route(game.story_state.flags,region)
	var steps := Orders.job(region,branch)
	var count := int(Orders.record(game.story_state.flags,region).get("count",0))
	var title := str(Orders.SITES[region][0])
	var words := Orders.invitation(region)
	var actions: Array = []
	revision += 1
	if not steps.is_empty():
		if count >= steps.size()-1: words = str(steps.back())
		else:
			var row: Array = steps[count]
			words = str(row[0])
			for choice in 2:
				actions.append({"type":"road_shift","site":get_instance_id(),"revision":revision,"count":count,"route":branch,"choice":choice,"record_in_history":false,"label":row[choice+1]})
	if not warning.is_empty(): words = warning+"\n"+words
	actions.append({"type":"close","label":"Leave it here","record_in_history":false})
	game.get_tree().paused = true
	game.audio.set_game_paused(true)
	game.hud.show_dialogue({"name":title,"pages":[{"speaker":title,"speaker_id":"narrator","text":words}],"actions":actions})

func choose(game: Node, action: Dictionary) -> void:
	var branch := Orders.route(game.story_state.flags,region)
	var steps := Orders.job(region,branch)
	var count := int(Orders.record(game.story_state.flags,region).get("count",0))
	if revision != int(action.revision) or not game.zone_root.is_ancestor_of(self) or game.player.global_position.distance_to(global_position)>3.5:
		game._resume_game()
		return
	if branch != action.route or count != int(action.count) or count >= steps.size()-1:
		visit(game)
		return
	var row: Array = steps[count]
	if int(action.choice) != int(row[3]):
		visit(game,str(row[4]))
		return
	game.story_state.set_flag(Orders.key(region),{"route":branch,"count":count+1})
	project(game.story_state)
	game.story_save_pending = true
	game.call_deferred("_persist_story_action")
	visit(game)

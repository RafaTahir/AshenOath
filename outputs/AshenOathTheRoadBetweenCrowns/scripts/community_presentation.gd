extends "res://scripts/builders/novel/community_work_geometry.gd"

## Retained craft materials and reusable joinery, projected from durable work.
## No process callbacks: the one activity director refreshes changed state.
const Rules = preload("res://scripts/community_campaign.gd")
const FirstCargo = preload("res://scripts/builders/lantern_first_cargo.gd")
const FirstTable = preload("res://scripts/builders/lantern_first_table.gd")
const Handovers = preload("res://scripts/builders/hearthward_practice_handovers.gd")
const WatchPost = preload("res://scripts/builders/hearthward_watch_post.gd")
const WelcomeRoom = preload("res://scripts/builders/hearthward_welcome_room.gd")
const Ending = preload("res://scripts/community_ending.gd")

static func build(context: ZoneBuildContext) -> void:
	var root := Node3D.new()
	root.name = "CommunityWork"
	context.add_node(root)
	var host = context.construction_host()
	for id: String in Rules.data().work:
		var task: Dictionary = Rules.data().work[id]
		if str(task.region) != context.zone_id: continue
		var assembly := Node3D.new()
		assembly.name = id
		assembly.position = Vector3(task.position[0],0,task.position[2]) + Vector3(0,0,-0.65)
		assembly.set_meta("community_work",id)
		root.add_child(assembly)
		match id:
			"promise_meal", "promise_records":
				Handovers.build(host, assembly, id)
			"kitchen_trestle", "kitchen_places":
				_table(host,assembly)
				var brace := _box(host,assembly,Vector3(0,0.38,0),Vector3(1.15,0.08,0.10),WOOD)
				brace.name = "WorkingPart"
				brace.set_meta("unfinished_rotation",Vector3(0,0,0.32))
			"kitchen_screen":
				for x in [-0.75,0.75]: _box(host,assembly,Vector3(x,1,0),Vector3(0.1,2,0.1),WOOD)
				var screen := _box(host,assembly,Vector3(0,1.2,0),Vector3(1.5,1.15,0.035),LINEN)
				screen.name = "WorkingPart"
				screen.set_meta("unfinished_rotation",Vector3(0,0,0.2))
			"crossing_beam", "crossing_rail":
				for x in [-0.6,0.6]: _box(host,assembly,Vector3(x,0.5,0),Vector3(0.15,1,0.15),WOOD)
				var beam := _box(host,assembly,Vector3(0,0.85,0),Vector3(1.65,0.14,0.18),WOOD)
				beam.name = "WorkingPart"
				beam.set_meta("unfinished_rotation",Vector3(0,0,0.18))
				for x in [-0.58,0.58]: _box(host,assembly,Vector3(x,0.85,0),Vector3(0.055,0.18,0.21),IRON)
			"crossing_load", "ferry_load":
				_table(host,assembly,0.3)
				var load := FirstCargo.make_workpiece(assembly)
				load.set_meta("unfinished_rotation",Vector3(0,0,0.16))
				_wheel(host,assembly,Vector3(0.65,0.32,0))
			"ferry_landing":
				for x in [-0.7,0.7]: _box(host,assembly,Vector3(x,0.12,0),Vector3(0.1,0.24,1.1),WOOD)
				var deck := _box(host,assembly,Vector3(0,0.25,0),Vector3(1.5,0.10,1.0),WOOD)
				deck.name = "WorkingPart"
				deck.set_meta("unfinished_rotation",Vector3(0,0,0.10))
			"ferry_rope":
				for x in [-0.7,0.7]: _box(host,assembly,Vector3(x,0.6,0),Vector3(0.12,1.2,0.12),WOOD)
				var line := _box(host,assembly,Vector3(0,0.85,0),Vector3(1.45,0.026,0.026),LINEN)
				line.name = "WorkingPart"
				line.set_meta("unfinished_rotation",Vector3(0,0,0.13))
				_wheel(host,assembly,Vector3(-0.7,0.84,0.1))
			"refuge_bunks", "refuge_places":
				for x in [-0.6,0.6]:
					for z in [-0.8,0.8]: _box(host,assembly,Vector3(x,0.3,z),Vector3(0.09,0.6,0.09),WOOD)
				_box(host,assembly,Vector3(0,0.48,0),Vector3(1.3,0.09,1.9),WOOD)
				var bed := _box(host,assembly,Vector3(0,0.57,0),Vector3(1.2,0.10,1.8),LINEN)
				bed.name = "WorkingPart"
				bed.set_meta("unfinished_rotation",Vector3(0,0,0.10))
				_box(host,assembly,Vector3(0,0.65,-0.6),Vector3(0.8,0.14,0.35),LINEN.lightened(0.1))
			"refuge_shelves":
				for x in [-0.6,0.6]: _box(host,assembly,Vector3(x,0.8,0),Vector3(0.09,1.6,0.4),WOOD)
				for y in [0.35,0.85,1.35]:
					_box(host,assembly,Vector3(0,y,0),Vector3(1.25,0.07,0.5),WOOD)
					for x in [-0.35,0.1]: _box(host,assembly,Vector3(x,y+0.065,0),Vector3(0.32,0.06,0.38),LINEN)
				var lining := _box(host,assembly,Vector3(0,1.1,0.21),Vector3(1.1,0.45,0.015),LINEN)
				lining.name = "WorkingPart"
				lining.set_meta("unfinished_rotation",Vector3(0,0,0.15))
			"promise_alarm":
				preload("res://scripts/builders/hearthward_warning_bell.gd").fit(host, assembly)
		# These are visible supports with explicit collision and a clear 0.65 m
		# work edge. Actor/player capsules never share the prop's centre.
		if id not in ["refuge_bunks","refuge_places","ferry_landing"]:
			ZoneBuildContext.add_collision_box(root,id+"Support",assembly.position+Vector3(0,0.5,-0.25),Vector3(1.4,1,0.45))
	_choice_arrangements(host,root,context.zone_id)
	refresh(context.zone_root,context.story_state)

static func ensure_stations(game, zone: String) -> void:
	# Called after publication, when the actual region floor and spatial owner
	# exist. Reuse the measured native-work geometry; no duplicate generic table
	# or guessed hand target is added over the player's construction assemblies.
	var stations = load("res://scripts/living_cast_stations.gd")
	var host = ZoneBuildContext.active_host(game)
	for id: String in Rules.data().station_assignments.get(zone,{}):
		var row: Dictionary = Rules.data().station_assignments[zone][id]
		if game.zone_root.find_child(str(row.node),true,false) != null: continue
		var stand := Vector3(row.stand[0],row.stand[1],row.stand[2])
		var station: Node3D
		if id in ["nessa","elna","toma","nera","vale","merrow","edric"]:
			var assembly: Node3D = stations._add_regional_work(game,id,row.stand,"_community")
			if assembly != null: station=assembly.get_node_or_null(str(row.node))
		elif id=="anwen":
			var table: Node3D = stations.add_care_table(game.zone_root)
			if table != null:
				table.position=stand-Vector3(0,0,.78)
				station=table.get_node_or_null("LifeWork_anwen")
		elif id in ["mira","rook"]:
			var assembly := Node3D.new()
			assembly.name="CommunityMeasured_"+id
			assembly.position=stand-(Vector3(-.35,0,-1.12) if id=="mira" else Vector3(-1.78,0,0))
			game.zone_root.add_child(assembly)
			if id=="mira":
				load("res://scripts/greyfen_social_presentation.gd").apply(assembly,"mira_apothecary")
				ZoneBuildContext.add_collision_box(assembly,"CounterSolid",Vector3(0,.38,0),Vector3(1.75,.76,1.25))
			else:
				var mesh: Mesh = stations._retained_timber_structure()
				if mesh != null:
					var table := MeshInstance3D.new()
					table.mesh=mesh
					table.scale=Vector3(2.8/2.2,1,1.8/1.5)
					assembly.add_child(table)
				ZoneBuildContext.add_collision_box(assembly,"TableSolid",Vector3(0,.465,0),Vector3(2.8,.93,1.8))
			stations.decorate_place(assembly,"mira_apothecary" if id=="mira" else "common_table")
			station=assembly.get_node_or_null("LifeWork_"+id)
			var prop: Node3D = assembly.get_node_or_null("MiraDryingLeaves" if id=="mira" else "RookStationSatchel")
			if station!=null and prop!=null: station.set_meta("task_prop",weakref(prop))
		elif id=="tor":
			var assembly := Node3D.new()
			assembly.name="CommunityMeasured_tor"
			assembly.position=stand-Vector3(-1.40,0,.45)
			game.zone_root.add_child(assembly)
			for x in [-1.60,-.84]: _box(host,assembly,Vector3(x,.46,.10),Vector3(.12,.92,.14),WOOD)
			var beam := _box(host,assembly,Vector3(-1.22,.86,.10),Vector3(1.1,.12,.14),WOOD)
			beam.name="SupportedRepairBeam"
			ZoneBuildContext.add_collision_box(assembly,"BeamSolid",Vector3(-1.22,.46,.10),Vector3(1.1,.92,.14))
			station=stations.add_work(assembly,"tor",Vector3(-1.22,.92,.10),Vector3(-1.40,0,.45),Vector3.ZERO,0.0)
			station.get_node("WorkRight").position=Vector3(-1.22,1.185,.10)
			station.set_meta("task_prop",weakref(beam))
		if station==null:
			push_error("Community station is missing verified geometry: "+zone+"/"+id)
			continue
		station.name=str(row.node)
		station.set_meta("work_identity",id)

static func _choice_arrangements(host, root: Node3D, zone: String) -> void:
	var table := Node3D.new()
	table.name = "CommunityPublicTable"
	var board_position: Array = Rules.BOARDS[zone].position
	table.position = Vector3(board_position[0], 0, board_position[2] - 0.7)
	root.add_child(table)
	_table(host,table)
	for x in [-0.35,0,0.35]: _box(host,table,Vector3(x,0.83,0),Vector3(0.28,0.025,0.35),LINEN)
	var groups := {"central":Vector3(-5,0,4.2),"households":Vector3(-5,0,4.2)} if zone=="lantern_reach" else {"distributed":Vector3(-7,0,4.2),"protected":Vector3(-7,0,4.2)}
	for choice: String in groups:
		var assembly := Node3D.new()
		assembly.name = "Arrangement_"+choice
		assembly.position = groups[choice]
		assembly.set_meta("community_choice",choice)
		assembly.set_meta("community_choice_flag","community_distribution" if zone=="lantern_reach" else "community_records")
		root.add_child(assembly)
		_table(host,assembly)
		if zone == "hearthward": WelcomeRoom.dress_public_table(assembly, choice)
	if zone == "lantern_reach":
		for choice in ["crossing","ferry"]:
			var route := Node3D.new()
			route.name = "PublicRoute_"+choice
			route.set_meta("community_choice",choice)
			route.set_meta("community_choice_flag","community_route")
			root.add_child(route)
			if choice=="crossing":
				for x in range(3,11):
					var board := _box(host,route,Vector3(x,0.12,0),Vector3(0.95,0.13,2),WOOD)
					if x == 3: board.name = "WestDeckBoard"
					elif x == 10: board.name = "EastDeckBoard"
					for z in [-1.1,1.1]: _box(host,route,Vector3(x,0.65,z),Vector3(0.07,1.3,0.07),WOOD)
				for z in [-1.1,1.1]: _box(host,route,Vector3(6.5,1.2,z),Vector3(8,0.08,0.08),WOOD)
				ZoneBuildContext.add_collision_box(route,"CrossingDeck",Vector3(6.5,0.12,0),Vector3(8,0.13,2))
				for z in [-1.1,1.1]: ZoneBuildContext.add_collision_box(route,"CrossingRail",Vector3(6.5,0.65,z),Vector3(8,1.3,0.08))
				for x in [2.6,10.5]:
					var barrier := Node3D.new()
					barrier.name="UnstaffedRouteBarrier"+str(int(x))
					barrier.set_meta("concord_barrier",true)
					route.add_child(barrier)
					_box(host,barrier,Vector3(x,.85,0),Vector3(.12,.16,2.15),LINEN)
					_box(host,barrier,Vector3(x,1.35,0),Vector3(.12,.16,2.15),WOOD)
					ZoneBuildContext.add_collision_box(barrier,"ClosedPassage",Vector3(x,.9,0),Vector3(.15,1.8,2.2))
			else:
				for x in [3.0,10.0]:
					_box(host,route,Vector3(x,0.8,-1),Vector3(0.15,1.6,0.15),WOOD)
				var guide := _box(host,route,Vector3(6.5,1.1,-1),Vector3(7,0.035,0.035),LINEN)
				guide.name="FerryGuide"
				var haul_rig := Node3D.new()
				haul_rig.name="HaulRig"
				route.add_child(haul_rig)
				for x in [3.0,10.0]: _box(host,haul_rig,Vector3(x,0.55,1),Vector3(0.13,1.1,0.13),WOOD)
				_box(host,haul_rig,Vector3(6.5,0.8,1),Vector3(7,0.045,0.045),LINEN.lightened(0.12))
				var ferry := Node3D.new()
				ferry.name="Ferry"
				ferry.position=Vector3(3.5,0,0)
				route.add_child(ferry)
				for z in [-0.5,0,0.5]: _box(host,ferry,Vector3(0,0.15,z),Vector3(2.2,0.18,0.45),WOOD)
				for x in [-1,1]:
					var side := _box(host,ferry,Vector3(x,0.45,0),Vector3(0.1,0.5,1.45),WOOD)
					if x == 1: side.name = "EastFerrySide"
				ZoneBuildContext.add_collision_box(ferry,"FerryDeck",Vector3(0,0.15,0),Vector3(2.2,0.18,1.45))

static func refresh(root: Node3D, state) -> void:
	var work := root.get_node_or_null("CommunityWork")
	if work == null: return
	var rescue := Ending.journey_open(state) and Ending.novel_departure(state)
	for assembly: Node3D in work.get_children():
		if assembly.has_meta("community_choice"):
			assembly.visible = str(state.get_flag(str(assembly.get_meta("community_choice_flag")),"")) == str(assembly.get_meta("community_choice"))
			if rescue and str(assembly.name).begins_with("PublicRoute_"):
				# The rescue uses the ferry without rewriting the earlier route choice.
				assembly.visible = str(assembly.name)=="PublicRoute_ferry"
			var usable: bool = assembly.visible and (not str(assembly.name).begins_with("PublicRoute_") or Rules._true(state,"community_route_ready"))
			for shape: CollisionShape3D in assembly.find_children("*","CollisionShape3D",true,false): shape.set_deferred("disabled",not usable)
			for barrier: Node3D in assembly.get_children():
				if not barrier.has_meta("concord_barrier"): continue
				barrier.visible=usable and Rules.Endings.concord_route_closed(state)
				for shape: CollisionShape3D in barrier.find_children("*","CollisionShape3D",true,false): shape.set_deferred("disabled",not barrier.visible)
			if str(assembly.name)=="PublicRoute_ferry":
				var guide := assembly.get_node_or_null("FerryGuide") as Node3D
				var haul := assembly.get_node_or_null("HaulRig") as Node3D
				var guide_lost := Ending.novel_departure(state) and Rules._true(state,"novel_departure_upstream_guide_lost")
				if guide != null: guide.visible=not guide_lost
				if haul != null: haul.visible=rescue or haul.is_in_group(&"first_load_haul_in_use") or (guide_lost and Rules._true(state,"novel_departure_hauling_line_retained"))
				var ferry := assembly.get_node_or_null("Ferry") as Node3D
				if ferry != null and not ferry.is_in_group("open_road_in_transit"):
					if rescue:
						var dock := Ending.departure_dock(state)
						if dock in ["west","east"]: ferry.position.x=3.5 if dock=="west" else 9.5
					else:
						var departing := str(state.get_flag("final_covenant",""))=="open_road"
						ferry.position.x=9.5 if Rules._true(state,"open_road_route_crossed" if departing else "community_route_load_crossed") else 3.5
		if not assembly.has_meta("community_work"): continue
		var work_id := str(assembly.get_meta("community_work"))
		if work_id in ["promise_meal", "promise_records"]:
			Handovers.project(assembly, work_id, state)
			continue
		var piece := assembly.get_node_or_null("WorkingPart") as Node3D
		if piece != null: piece.rotation = Vector3.ZERO if Rules._true(state,"community_work:"+str(assembly.get_meta("community_work"))) else piece.get_meta("unfinished_rotation",Vector3.ZERO)

	if work.has_node("kitchen_places"):
		FirstTable.project(work, state)
		FirstCargo.project(root, work, state)
	elif work.has_node("refuge_places"):
		WelcomeRoom.project_bedding(work, state)
		WatchPost.project(root, work, state)

static func animate_work(root: Node3D, id: String, fraction: float, reduced_motion: bool = false) -> void:
	if id in ["promise_meal", "promise_records"]:
		var assembly := root.get_node_or_null(NodePath("CommunityWork/" + id)) as Node3D
		if assembly != null: Handovers.animate(assembly, id, fraction, reduced_motion)
		return
	var piece := root.get_node_or_null("CommunityWork/"+id+"/WorkingPart") as Node3D
	if piece != null: piece.rotation = (piece.get_meta("unfinished_rotation",Vector3.ZERO) as Vector3).lerp(Vector3.ZERO,clampf(fraction,0,1))

static func apply_relocation_presence(game, root: Node3D, zone: String) -> void:
	var ending=load("res://scripts/community_ending.gd")
	var state=game.story_state
	if not ending.departing(state): return
	# Source roles remain available unless their own answer (or the authored
	# household request) was recorded. No completed quest implies relocation.
	if Rules._true(state,"open_road_relocation_started"):
		for actor: Node3D in root.find_children("*","Node3D",true,false):
			if actor.get_parent()!=null and str(actor.get_parent().name)=="OpenRoadHouseholds": continue
			var id := str(actor.get_meta("greyfen_routine_id",actor.name))
			if actor is Area3D and actor.get("interaction_id")!=null: id=str(actor.get("interaction_id"))
			if not ending.relocated(id,state): continue
			if zone=="hearthward" or actor.has_meta("community_actor_id"): continue
			actor.visible=false
			actor.process_mode=Node.PROCESS_MODE_DISABLED
			if actor.has_method("set_interaction_enabled"): actor.set_interaction_enabled(false)
			game._remove_interaction_candidate(actor)

static func project_ending(game, parent: Node3D, zone: String) -> void:
	var state=game.story_state
	var root: Node3D=parent.get_parent().get_parent()
	if not Rules._true(state,"open_road_protection_dismantled"): return
	for pattern: String in ["HartRitualRune*","HartWitnessRune*","HartMemoryRoot*","WhiteHartWitnessDisplay","HartWitnessLight","Shrine Beacon"]:
		for node: Node3D in root.find_children(pattern,"Node3D",true,false): node.visible=false
	if zone=="hart_glade":
		for x in [-7.0,7.0]:
			var spent := _box(game,parent,Vector3(x,.12,-7),Vector3(.7,.24,.5),IRON.darkened(.25))
			spent.name="DismantledTerritorialWard"
	elif zone=="greyfen":
		# The original household work stations are left empty; their relocation
		# belongs to the saved journey, not a temporary ambient schedule.
		for x in [-4.0,-3.4]: _box(game,parent,Vector3(x,.15,8.8),Vector3(.45,.3,.32),WOOD.darkened(.2))
	elif zone=="hearthward" and Rules._true(state,"open_road_route_delivered"):
		for x in [-8.0,-7.4]: _box(game,parent,Vector3(x,.2,3.8),Vector3(.45,.4,.35),LINEN)
	var notice := Label3D.new()
	notice.name="OpenRoadPermanentCost"
	notice.text="THE OLD WARD IS GONE\nHearthward shelters the willing households\nHuman copies survive; the Hart's complete account is lost"
	notice.position=Vector3(0,2.2,5.7) if zone=="hart_glade" else Vector3(-2,1.8,7)
	notice.font_size=22; notice.pixel_size=.003
	parent.add_child(notice)

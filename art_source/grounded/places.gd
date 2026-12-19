extends RefCounted

## Individual views use the live follow camera and its obstruction solver.
## Only runs from the isolated art viewer. Never writes a production save.
const SITES := {
	"greyfen":[["stock",-2.,2.,.87],["south",-.6,10.,1.45],["road",.0,-10.,0.],["board",2.0,14.95,-.43],["kitchen",-2.,10.06,.41]],
	"wychwood":[["bank",1.,5.4,-.13],["wood",7.,-5.,1.09],["clues",-.68,10.8,.32]],
	"deep_wood":[["altar",.0,-5.7,.08],["riders",-5,4,-.73]],
	"old_mill":[["mill",-6.,.37,.185],["hopper",-6.,-5.8,1.53],["chest",-4.4,-4.2,-1.54],["incline",-6.2,-1.,-.05],["race",-13.,-2.3,-1.3],["worker",-5.2,-1.04,.17],["arena",5.,-5.,2.1]],
	"burned_farmstead":[["yard",-6.,-8.6,-2.96],["orchard",-3.15,5.,1.92],["return",5.,-.84,-2.4]],
	"marsh_crossing":[["walk",-.22,5.,.02],["rushes",-3.7,-2.2,1.21]],
	"bandit_road":[["board",.54,5.4,.18],["west",9.21,5.9,-1.55]],
	"vargan_approach":[["gate",0.,2.,0.],["approach",-16.,.02,-PI*.5],["banner",.23,-9.,.14],["sally",-14.,7.27,-PI*.5],["towers",-10.,8.,-.31]],
	"vargan_court":[["court",.0,7.,.05],["stable",-6.,2.02,1.52],["well",3.5,.18,-1.82],["court_walk",.0,-1.,.75],["door",.124,-10.,.01]],
	"record_hall":[["stack",1.93,1.2,.87],["through",6.,-12.6,0.],["writing",-2.51,7.83,.16],["desk",-5.,4.,-.59]],
	"undercroft":[["crypt",0.,3.1,.14],["vault",-2.0,-8.,-1.13]],
	"hart_glade":[["glade",1.,4.,0.],["oath",.03,-4.85,.015],["water",-5.,-8.,-2.79]],
	"ruins":[["troth",-7.,5.,-1.26],["arches",0.,7.,.17],["crossing",.0,-2.,.00],["spire",8.,1.,.0]],
	"lantern_reach":[["landing",2.,4.,-.82],["tables",-6.,8.,.58],["bank",2.75,-3.,-1.57]],
	"hearthward":[["hall",1.,9.,.18],["far",-5.,0.,-1.5],["porch",4.,4.,-.14]]
}

func photograph(viewer:SceneTree,zone:String) -> void:
	if zone in ["greyfen","wychwood"]:
		for obj:Area3D in viewer.game.zone_root.find_children("*","Area3D",true,false):
			if obj.has_meta("everyday_action"):
				var spot:=obj.global_position
				viewer.note(["ACTIVITY",zone,obj.get_meta("everyday_action"),spot])
				if absf(spot.x)<.41 and absf(absf(spot.z)-12.5)<.23:
					push_error("Road overlaps "+str(obj.name))
	for site:Array in SITES.get(zone,[]):
		await viewer.stage(Vector3(site[1],.69,site[2]),site[3],-.176)
		await viewer.shot(zone+"_"+str(site[0]))
	if zone=="vargan_approach":
		for z:float in [0.,7.27]:
			_pass(viewer,Vector3(-17.,1.14,z),Vector3(-1.,1.14,z))
		_pass(viewer,Vector3(-17.,1.14,5.07),Vector3(-1.,1.14,5.07),true)
	elif zone=="vargan_court":
		var vestible:=viewer.game.zone_root.find_child("VarganRecordHallVestibule",true,false) as MeshInstance3D
		if not is_instance_valid(vestible) or not vestible.has_node("OpenDoorHinge"):
			push_error("Closed or missing vestibule")
		_pass(viewer,Vector3(0.,1.03,-10.4),Vector3(0.,1.03,-17.35))
		_pass(viewer,Vector3(-10.5,.93,13.38),Vector3(-10.5,.93,17.32))
	elif zone=="record_hall":
		_pass(viewer,Vector3(6.,.94,-11.34),Vector3(6.,.94,-18.14))
		_pass(viewer,Vector3(-6.,.94,12.),Vector3(-6.,.94,18.12))
		_pass(viewer,Vector3(-13.,1.,-14.),Vector3(-13.,1.,-18.4),true)
	elif zone=="ruins":
		_pass(viewer,Vector3(-20.,.98,5.),Vector3(-5.,.98,5.))
		_pass(viewer,Vector3(0.,.98,10.),Vector3(0.,.98,-10.))
		_pass(viewer,Vector3(2.9,.98,5.),Vector3(2.9,.98,10.),true)
		_pass(viewer,Vector3(-5.,.98,-8.),Vector3(-5.,.98,-12.),true)
	elif zone=="lantern_reach":
		_pass(viewer,Vector3(2.55,1.04,-3.),Vector3(10.,1.04,-3.))
	if zone=="old_mill":
		await _mill(viewer)
	if zone=="burned_farmstead":
		_pass(viewer,Vector3(-7.,.97,8.0),Vector3(-7.,.97,13.2))
		var marks:={}
		for spot in [Vector3(-6.,0,-5.8),Vector3(-8.,0,-5.),Vector3(7.,0,2.),Vector3(-7.2,0,7.8),Vector3(-8.48,0,8.42),Vector3(-3.65,0,8.)]:
			marks[str(spot)]=_surface(viewer,spot)
		viewer.note(["FARM",marks])

func sluice(viewer:SceneTree) -> void:
	# New lean-to opening, worktop, and both approach axes into the mill.
	var shed:=Vector3(-9.66,1.,8.54)
	_pass(viewer,shed+Vector3.BACK*2.35,shed+Vector3.BACK*.91)
	_pass(viewer,shed+Vector3.BACK*1.1,shed,true)
	_pass(viewer,Vector3(-7.,1.,7.9),Vector3(-7.,1.,15.))
	_pass(viewer,Vector3(-12.18,1.,9.),Vector3(-16.12,1.,9.))
	await viewer.stage(Vector3(-9.65,.35,10.97),.20,-.144)
	await viewer.shot("sluice_bay")
	await viewer.stage(Vector3(-6.35,.22,6.1),1.21,-.173)
	await viewer.shot("sluice_bank")

func _surface(viewer:SceneTree,position:Vector3) -> Variant:
	var player:CharacterBody3D=viewer.game.player
	var physics:=player.get_world_3d().direct_space_state
	var query:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*1.74,position-Vector3.UP*.44,player.collision_mask,[player.get_rid()])
	var hit:=physics.intersect_ray(query)
	if hit.is_empty():return "gap"
	var collider:=hit.collider as CollisionObject3D
	var info:=str(collider.name)
	var owner:=collider.shape_find_owner(int(hit.shape))
	if owner>=0:info+="/"+str(collider.shape_owner_get_owner(owner).name)
	return [snappedf(hit.position.y,.001),info]

func _mill(viewer:SceneTree) -> void:
	var marks:={}
	for spot in [Vector3(-5.2,0,-3.4),Vector3(-5.2,0,-6.4),Vector3(-6.2,0,-.71),Vector3(-6.2,0,-1.65),Vector3(-6.2,0,-2.59),Vector3(-6.2,0,-2.63),Vector3(-4.4,0,-2.1),Vector3(-2.8,0,-4.),Vector3(-3.2,0,1.6),Vector3(-10.07,0,-3.45)]:
		marks[str(spot)]=_surface(viewer,spot)
	viewer.note(["FLOOR",marks])
	var pivot:=viewer.game.zone_root.find_child("AshMillWaterwheel",true,false) as MeshInstance3D
	var race:=viewer.game.zone_root.find_child("MillRace",true,false) as MeshInstance3D
	if pivot==null or race==null:push_error("Missing gearing or race");return
	var shaft:=pivot.get_node_or_null("MillPinions") as Node3D
	if shaft==null:push_error("No axle");return
	await viewer.stage(Vector3(-12.7,.22,-2.3),-1.34,-.13)
	var state:Node=viewer.game.story_state
	var before:Basis=pivot.basis
	viewer.note(["STATE",state.get_flag("mill_operation",""),pivot.rotation,shaft.transform])
	for key in ["mill_ventilation_open","ashwing_defeated"]:
		state.set_flag(key,true)
	for rule in ["supervised","closed","restitution"]:
		state.set_flag("mill_operation",rule)
		await viewer.frames(4)
		before=pivot.basis
		await viewer.frames(18)
		var moved:=not before.is_equal_approx(pivot.basis)
		var wet:float=(race.material_override as ShaderMaterial).get_shader_parameter("sluice")
		viewer.note(["RACE",rule,moved,wet,shaft.global_position.distance_to(pivot.global_position)])
		if moved!=(rule!="closed") or (wet>0.9)!=moved or not shaft.transform.is_equal_approx(Transform3D.IDENTITY):
			push_error("Mill gearing state "+rule)
		if rule!="restitution":await viewer.shot("old_mill_"+rule)

func _pass(viewer:SceneTree,start:Vector3,end:Vector3,expect_wall:bool=false) -> void:
	var player:CharacterBody3D=viewer.game.player
	var physics:=player.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.height=1.74
	capsule.radius=.324
	query.shape=capsule
	query.transform=Transform3D(Basis.IDENTITY,start)
	query.motion=end-start
	query.collision_mask=1
	query.exclude=[player.get_rid()]
	var extent:=physics.cast_motion(query)
	var blocked:=extent.size()<2 or extent[0]<.999
	viewer.note(["HALL",start,end,extent,expect_wall])
	if blocked!=expect_wall:
		push_error("Mismatch on passage from "+str(start)+" toward "+str(end))

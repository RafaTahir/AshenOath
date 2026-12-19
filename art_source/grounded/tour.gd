extends RefCounted

## Isolated art viewer. Use the coordinator's normal builder and activation
## with the installed packs. This bypasses story gates and streaming delays
## for the artist, and never changes the game's live actors or saves.
const ORDER := ["greyfen", "wychwood", "deep_wood", "old_mill", "burned_farmstead",
	"marsh_crossing", "bandit_road", "vargan_approach", "vargan_court", "record_hall",
	"undercroft", "hart_glade", "ruins", "lantern_reach", "hearthward"]

var viewer
var atlas
var game
var outcome := {}
var edges := {}
var failures := []

func run(tree: SceneTree) -> void:
	viewer = tree
	game = viewer.game
	atlas = load("res://scripts/world_sector_manifest.gd")
	var chapters := []
	for part in viewer.options:
		if part in ORDER: chapters.append(part)
	if chapters.is_empty(): chapters = ORDER
	for zone: String in chapters:
		if viewer.paused or not await _enter(zone):
			failures.append(zone)
			break
		if "heights" in viewer.options or "survey" in viewer.options:
			var script:Script=load(get_script().resource_path.get_base_dir()+"/shelter_survey.gd")
			if script==null or not script.can_instantiate():
				push_error("Cannot survey "+zone)
				break
			script.new().write(game.zone_root,atlas,zone,viewer.base+"light/")
			if "heights" in viewer.options:
				outcome[zone]=true
				continue
		var cast := {}
		var marks := {}
		var count := 0
		for node in game.zone_root.find_children("*","Node3D",true,false):
			var name := str(node.name)
			if node.has_meta("prepared_actor_source"):
				cast[str(node.get_path())] = [str(node.get_meta("prepared_actor_source")), _where(node.global_position)]
			if node is StaticBody3D: count += 1
			if name.begins_with("@"): continue
			if node is StaticBody3D or node is Area3D or (node is MeshInstance3D and node.mesh != null and node.get_aabb().get_longest_axis_size() > 2.):
				marks[name] = _where(node.global_position)
		outcome[zone] = {"start":_where(game.player.global_position), "actors":cast, "static":count, "marks":marks}
		if "trace" in viewer.options:
			var record:=FileAccess.open(OS.get_environment("AO_STUDIO")+"/out/trace-"+zone+".json",FileAccess.WRITE)
			if record:
				record.store_string(JSON.stringify(_inventory(game.zone_root), "  "))
				record.close()
		if zone=="greyfen" and "shrine" in viewer.options:
			var arch:=game.zone_root.find_child("GreyfenShrineStoneArch",true,false) as MeshInstance3D
			if arch==null or arch.material_override==null:
				push_error("Missing Greyfen shrine")
			else:
				var save_dir:=OS.get_environment("AO_STUDIO")+"/patch/assets/grounded/"
				var copy:=arch.mesh.duplicate(false) as ArrayMesh
				var pose:Transform3D=game.zone_root.global_transform.affine_inverse()*arch.global_transform
				for i in copy.get_surface_count():
					copy.surface_set_material(i,null)
					assert(copy.surface_get_arrays(i)==arch.mesh.surface_get_arrays(i))
				var result:=ResourceSaver.save(copy,save_dir+"chapel_intrados.res",ResourceSaver.FLAG_COMPRESS)
				viewer.note(["SHRINE",result,pose,copy.get_aabb(),arch.material_override.resource_name])
		viewer.note([zone, count, cast.size(), game.player.global_position])
		game.day_night.set_time(765.)
		await viewer.frames(10)
		if "company" in viewer.options:
			var casting:Script=load(get_script().resource_path.get_base_dir()+"/company.gd")
			if casting==null or not casting.can_instantiate():
				push_error("Casting script cannot load.")
				break
			outcome[zone]["inspection"]=await casting.new().photograph(viewer,zone)
			if "alignment" in viewer.options and zone=="old_mill":
				var detail:=load(get_script().resource_path.get_base_dir()+"/places.gd") as Script
				await detail.new().sluice(viewer)
			if "alignment" in viewer.options and zone=="wychwood":
				await viewer.stage(Vector3(.32,.17,-5.84),.26,-.19)
				await viewer.shot("witness")
			_save()
			continue
		await viewer.shot(zone+"_day")
		await _thresholds(zone)
		if "shoulders" in viewer.options and zone in ["hart_glade","ruins","record_hall","vargan_court","lantern_reach","greyfen","wychwood","deep_wood"]:
			for gate:Dictionary in atlas.connections(zone,game.story_state):
				var n:Vector3=atlas.direction(gate.id)
				var pins:PackedVector3Array=atlas.connector_points(gate)
				await viewer.stage(pins[0]-n*4.52+Vector3.UP*.15,atan2(-n.x,-n.z),-.078)
				await viewer.shot(zone+"_"+gate.target+"_approach")
		if "sites" in viewer.options:
			var detail:=load(get_script().resource_path.get_base_dir()+"/places.gd") as Script
			await detail.new().photograph(viewer,zone)
		if viewer.paused:
			failures.append(zone+" interrupted")
			break
		var room: bool = not atlas.is_exterior(zone)
		if not "onlyroads" in viewer.options:
			if "plan" in viewer.options:
				await _overhead(zone)
			await _regional(zone,room)
		_save()
	print("Trip: ",outcome.keys()," faults ",failures)
	_save()
	if not failures.is_empty(): push_error("Incomplete destination list "+str(failures))

func _enter(zone: String) -> bool:
	if game.current_zone_id == zone: return true
	var links: Array = atlas.connections(zone)
	if links.is_empty(): return false
	var first: Dictionary = links[0]
	var point: Vector3 = atlas.connector_points(first)[0] - atlas.direction(first.id) * 1.25 + Vector3.UP * .52
	var serial: int = game.world_transition.request_travel(zone)
	if serial < 0:
		viewer.note(["Could not request",zone,game.zone_transition_pending])
		return false
	if game.runtime_packs != null:
		for pack: String in game.runtime_packs.required_zone_packs(zone,game.get_system("zone_lifecycle")._zone_encounter_packs(zone)):
			if game.runtime_packs.is_ready(pack):
				game.world_transition.pack_mounted(pack, serial)
	viewer.note(["travelling",zone,point,serial])
	game.zone_runtime_coordinator.load_zone(zone,point)
	var deadline := Time.get_ticks_msec()+90000
	await viewer.frames(2)
	while game.zone_transition_pending or game.current_zone_id!=zone or not is_instance_valid(game.player):
		await viewer.process_frame
		if Time.get_ticks_msec()>deadline or not game.zone_runtime_coordinator.last_failure.is_empty():
			viewer.note(["no arrival",zone,game.zone_runtime_coordinator.last_failure])
			return false
	await viewer.frames(8)
	game.hud.visible=false
	var toward: Vector3 = -atlas.direction(first.id)
	await viewer.stage(game.player.global_position,atan2(-toward.x,-toward.z),-.11)
	return true

func _where(p:Vector3) -> Array:
	return [snappedf(p.x,.01),snappedf(p.y,.01),snappedf(p.z,.01)]

func _save() -> void:
	var file := FileAccess.open(viewer.base+"out/"+viewer.label+"-trip.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"world":outcome, "roads":edges, "fail":failures},"\t"))
	file.close()

func _thresholds(zone: String) -> void:
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	for edge in atlas.connections(zone,game.story_state):
		var points: PackedVector3Array = atlas.connector_points(edge)
		var name: String = zone+"_"+str(edge.target)
		var pins := []
		var gaps := []
		var blocked := {}
		var query := PhysicsRayQueryParameters3D.new()
		query.exclude = [game.player.get_rid()]
		query.collision_mask = game.player.collision_mask
		for i in range(1,points.size()):
			var steps := ceili(points[i].distance_to(points[i-1])/.4)
			for j in range(steps):
				var p: Vector3 = points[i-1].lerp(points[i],float(j)/steps)
				query.from = p + Vector3.UP*1.0
				query.to = p + Vector3.DOWN*.94
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					gaps.append(_where(p))
				else:
					pins.append(snappedf(hit.position.y,.01))
				query.from = p + Vector3.UP*1.6
				query.to = p + Vector3.UP*.44
				hit = space.intersect_ray(query)
				if not hit.is_empty():
					blocked[str(hit.collider.get_path())]=_where(p)
		edges[name]={"supported":pins.size(),"gap":gaps,"obstacles":blocked, "min":pins.min(), "max":pins.max()}
		viewer.note([name,pins.size(),gaps.size(),blocked.keys()])
		if "roads" in viewer.options:
			var n: Vector3 = atlas.direction(edge.id)
			await viewer.stage(points[0] - n*1.7 + Vector3.UP*.27,atan2(-n.x,-n.z),-.09)
			await viewer.shot(name)

func _overhead(zone:String) -> void:
	viewer.paused=true
	var camera: Camera3D = viewer.root.get_camera_3d()
	var backup := camera.global_transform
	var original := camera.fov
	camera.global_position = Vector3(.0,44,.0)
	camera.look_at(Vector3.ZERO,Vector3.FORWARD)
	camera.fov = 56.
	await viewer.frames(3)
	await viewer.shot(zone+"_plan")
	camera.global_transform = backup
	camera.fov = original
	viewer.paused=false

func _regional(zone:String, room:bool) -> void:
	var centre := Vector3(-3,.28,5)
	for pins in atlas.connections(zone):
		if pins.target=="greyfen" or pins.id=="south":
			centre=atlas.connector_points(pins)[0]-atlas.direction(pins.id)*5.7+Vector3.UP*.25
			break
	await viewer.stage(centre,atan2(centre.x,centre.z),-.12)
	await viewer.shot(zone+"_in")
	game.day_night.set_time(1105.)
	await viewer.frames(23)
	await viewer.shot(zone+("_lamp" if room else "_dusk"))

func _inventory(root: Node3D) -> Dictionary:
	var table:={}
	for node in root.find_children("*","GeometryInstance3D",true,false):
		if not node.is_visible_in_tree():continue
		var mesh:Mesh
		if node is MeshInstance3D:mesh=node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:mesh=node.multimesh.mesh
		if mesh==null:continue
		var ref:String=mesh.resource_path.get_file()
		if ref!="":table[ref]=1+table.get(ref,0)
		for k in mesh.get_surface_count():
			var m:Material=node.material_override
			if m==null:m=node.get_active_material(k) if node is MeshInstance3D else mesh.surface_get_material(k)
			var images:=[]
			if m is BaseMaterial3D:
				images=[m.albedo_texture,m.normal_texture,m.roughness_texture,m.ao_texture,m.metallic_texture,m.orm_texture if m is ORMMaterial3D else null]
			elif m is ShaderMaterial and m.shader:
				for value in m.shader.get_shader_uniform_list():
					var x:Variant=m.get_shader_parameter(value.name)
					if x is Texture2D:images.append(x)
			for tex in images:
				if tex!=null and tex.resource_path!="":
					var key:String=tex.resource_path.get_file()
					if not table.has(key):table[key]=[]
					if table[key] is Array and table[key].size()<3:table[key].append(str(node.get_path()))
	return table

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
		if not await _enter(zone):
			failures.append(zone)
			break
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
		viewer.note([zone, count, cast.size(), game.player.global_position])
		game.day_night.set_time(765.)
		await viewer.frames(10)
		await viewer.shot(zone+"_day")
		await _thresholds(zone)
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

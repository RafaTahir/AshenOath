extends SceneTree

const World = preload("res://scripts/story_world_director.gd")
const Greyfen = preload("res://scripts/zones/greyfen_section.gd")
const APPROACH := Vector3(11.0, 1.4, -12.05)

class Host extends Node:
	var story_state := preload("res://scripts/story_state.gd").new()
	func _mat(color: Color) -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		return material

var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var host := Host.new()
	root.add_child(host)
	host.add_child(host.story_state)
	for plan: String in ["relocated", "supervised", "killed", "", "hidden", "spared", "legacy_killed", "explicit_spared"]:
		var saved_flags := {}
		if plan in ["relocated", "supervised", "killed"]:
			saved_flags = {"guardian_plan":plan, "black_dog_fate":"killed" if plan == "killed" else "spared"}
		elif plan == "legacy_killed":
			saved_flags["black_dog_fate"] = "killed"
		elif plan == "explicit_spared":
			saved_flags = {"guardian_plan":"supervised","black_dog_fate":"killed"}
		elif not plan.is_empty():
			saved_flags["black_dog_fate"] = plan
		host.story_state.load_state({"flags":saved_flags})
		var before := host.story_state.save_state()
		var display := Node3D.new()
		display.set_meta("village_plaques", true)
		root.add_child(display)
		World._guardian(host, display)
		var bowls := display.find_children("GuardianWaterBowl", "Node3D", true, false)
		_check(display.find_children("*","CollisionObject3D",true,false).is_empty(), "The scenery adds no collision or prompts for '%s'" % plan)
		_check(host.story_state.save_state() == before, "The display leaves the recorded outcome unchanged")
		if plan in ["relocated", "supervised", "explicit_spared"]:
			_check(bowls.size() == 1, "Exactly one feeding bowl is visible for " + plan)
			if bowls.size() == 1:
				_check_live(display, bowls[0], "supervised" if plan == "explicit_spared" else plan)
		elif plan in ["killed", "legacy_killed"]:
			var grave := display.get_node_or_null("GuardianGrave") as MeshInstance3D
			var marker := display.find_child("GuardianMarker", true, false) as Label3D
			_check(grave != null and _outside_house(grave.global_position) and bowls.is_empty(), "The stone sits outside the house and there is no feeding place")
			_check(marker != null and marker.text.contains("The fold must be watched") and marker.global_basis.z.dot(marker.global_position.direction_to(APPROACH)) > 0.86, "The memorial still carries the guardian’s account and faces the returning player")
			var board := display.find_child("GuardianMarkerBoard", true, false) as MeshInstance3D
			if board != null:
				var face := board.get_aabb()
				for edge: float in [face.position.x, face.end.x]:
					_check(_outside_house(board.to_global(Vector3(edge, 0, face.end.z))), "Both ends of the inscription clear the corner of the house")
			else:
				_check(false, "The memorial inscription has a mounted board")
		else:
			_check(display.get_child_count() == 0, "Greyfen does not announce an unrecorded plan")
		display.free()
	host.free()
	print("GUARDIAN FEEDING PLACE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func _check_live(display: Node3D, bowl: Node3D, plan: String) -> void:
	var relocated := plan == "relocated"
	var sign := display.find_child("GuardianBoundarySign" if relocated else "GuardianWatchSign", true, false) as Label3D
	_check(sign != null and sign.text.contains("STOP AT THE POSTS" if relocated else "SHEEPFOLD WATCH"), "The right warning faces the returning player")
	_check(_outside_house(bowl.global_position) and bowl.global_position.distance_to(APPROACH) < 5.0, "The bowl is outside the house within reading distance of the usual approach")
	if sign != null:
		var toward_path := sign.global_position.direction_to(APPROACH)
		_check(sign.global_basis.z.dot(toward_path) > 0.72 and sign.visibility_range_end > sign.global_position.distance_to(APPROACH), "The sign faces the farm lane within its draw range")
	_check(display.find_children("GuardianBoundaryPost*", "MeshInstance3D", true, false).size() == (2 if relocated else 0), "Only relocation marks both outer posts")
	if relocated:
		_check(bowl.global_position.z < -14.0 and absf(bowl.global_position.x - 11.0) < 0.45, "The relocated bowl can be seen through the gap between the northern rails")
	else:
		_check(bowl.global_position.z > -14.0 and bowl.global_position.distance_to(Vector3(15,0,-11)) < 2.0, "The supervised bowl is inside the original sheepfold")
	_check(display.find_child("GuardianGrave", true, false) == null, "Living plans show no grave")

func _outside_house(point: Vector3) -> bool:
	var house: Array = Greyfen.VILLAGE_HOUSES[3]
	var local := Basis(Vector3.UP, deg_to_rad(float(house[1]))).inverse() * (point - Vector3(house[0]))
	return absf(local.x) > 2.1 or absf(local.z) > 1.7

func _check(valid: bool, message: String) -> void:
	checks += 1
	if not valid:
		failures += 1
		push_error(message)

extends RefCounted

const Director = preload("res://scripts/views/novel/cinematic_direction.gd")

static func open(service: Node) -> void:
	var game: Node = service.host.coordinator if service.host is ZoneConstructionApi else service.host
	if game.current_zone_id != "marsh_crossing" or not is_instance_valid(game.zone_root): return
	var stone := game.zone_root.get_node_or_null("PaleMooringStone") as StaticBody3D
	if not is_instance_valid(stone) or not is_instance_valid(game.player): return
	if game.player.global_position.distance_to(stone.global_position) > 2.8: return
	var life: Node = service.life()
	if is_instance_valid(life) and not life.social_scene.is_empty():
		game.hud.toast("The pale middle is worn smooth underfoot.")
		return
	var heard: Variant = game.story_state.get_flag("world_scenes_heard", {})
	var words := "Two heel marks have dried on the pale face. The middle of the stone is worn smooth."
	if heard is Dictionary and heard.get("roa_crossing", false) == true:
		words = "“Because it is firm.” Between the keeper’s post and the mooring, a pale oval bears the wear of crossing feet."
	var shot := {"subject": "site", "framing": "insert", "seconds": 5.5, "distance": 1.75,
		"axis": Vector3(0.35, 0.0, 0.94), "target_height": 0.105, "caption": words, "opening_fov_offset": 1.2}
	Director.look_at_landmark(service, game, "mooring_stone", stone, shot, "The pale stone")

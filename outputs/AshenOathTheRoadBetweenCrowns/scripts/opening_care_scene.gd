extends Node3D

## An optional human moment. StoryState owns progress; these objects only
## present it, including after a cached Greyfen tree is reactivated.
const Interactable = preload("res://scripts/interactable.gd")
const CareGuidance = preload("res://scripts/models/opening_care_guidance.gd")
const LittleCoat = preload("res://scripts/views/novel/orens_little_coat.gd")
# Elna's one opening-owned body is borrowed from the regional cast registry.
# Parsing this coordinator must not load or duplicate it.
const LAYER := "OpeningCareScene"
const TIMBER := Color(0.26, 0.18, 0.12)
const LINEN := Color(0.67, 0.62, 0.48)
var host
var cup_area
var tray_area
var coat_area
var waiting_cup: Node3D
var delivered_cup: Node3D
var coat: Node3D
var coat_art: LittleCoat
var mended_cuff: Node3D
var coat_button: MeshInstance3D
var button_sewn := false
var carried_cup: Node3D
var carrier: Node3D
var hand_skeleton: Skeleton3D
var hand_bone := -1
var hinted := false
var injured_actor: Node3D
var injured_driver: Node
var care_bench: Node3D
var patient_owned := false

static func install(game, root: Node3D) -> void:
	var scene: Node = root.get_node_or_null(LAYER)
	if not bool(game.story_state.get_flag("opening_care_enabled", false)):
		if scene != null:
			root.remove_child(scene)
			scene.queue_free()
		return
	if scene == null:
		scene = load("res://scripts/opening_care_scene.gd").new()
		scene.name = LAYER
		scene.host = game
		root.add_child(scene)
		scene.build()
		game.story_state.state_changed.connect(scene._on_story_changed)
		game.quests.changed.connect(scene._on_quest_changed)
		if is_instance_valid(game.runtime_packs) and scene.coat_art == null:
			game.runtime_packs.pack_ready.connect(scene._on_pack_ready)
	scene.refresh()

func _on_story_changed(changes: Dictionary) -> void:
	if not is_inside_tree() or get_parent() != host.zone_root or not is_instance_valid(coat): return
	var flags: Dictionary = changes.get("flags", {})
	if changes.has("*") or flags.has("*") or flags.has("novel_oren_buried") or flags.has("novel_step_chain_wedge"):
		refresh()

func _on_quest_changed() -> void:
	if is_inside_tree() and get_parent() == host.zone_root and button_sewn != _anwen_sewed_button():
		refresh()

func _anwen_sewed_button() -> bool:
	# By the morning Tor sets the chain, the button Kael saw loose has been sewn on.
	var progress: Variant = host.story_state.get_flag("novel_step_chain_wedge",0)
	return ((progress is int or progress is float) and progress >= 1) or host.quests.is_objective_done("main_bell_beneath_greyfen","cemetery_ambush") or host.quests.is_completed("main_bell_beneath_greyfen")

func _on_pack_ready(id: String) -> void:
	if id == "opening" and is_instance_valid(coat) and not is_instance_valid(coat_art):
		_mount_coat()
		if get_parent() == host.zone_root: refresh()

func _mount_coat() -> void:
	if is_instance_valid(coat_art): return
	coat_art = LittleCoat.mount(coat)
	if coat_art != null:
		mended_cuff = coat_art.get_node("MendedCuff")
		coat_button = coat_art.get_node("ReplacementButton")

static func introduce(game, actor: Node3D) -> bool:
	if game.current_zone_id != "greyfen" or CareGuidance.chapter_closed(game.story_state, game.quests):
		return false
	if not bool(game.story_state.get_flag("opening_care_enabled", false)) or bool(game.story_state.get_flag("opening_care_introduced", false)):
		return false
	if game.quests.is_objective_done("main_road_of_crows", "speak_anwen"):
		return false
	if game.quests.is_objective_done("main_road_of_crows", "fight_ghoulkin"):
		return false
	var scene: Node = game.zone_root.get_node_or_null(LAYER)
	if scene == null:
		return false
	scene.commit({"opening_care_introduced": true})
	if bool(game.story_state.get_flag("opening_cup_delivered", false)) and bool(game.story_state.get_flag("opening_coat_sheltered", false)):
		return false
	scene.show_scene("opening_care_invitation", actor)
	return true

func build() -> void:
	var anchor: Node3D = host.zone_root.find_child("AnwenAnchor", true, false) as Node3D
	position = host.zone_root.to_local(anchor.global_position) if anchor != null else Vector3(2, 0, -5)
	# The body is opening-owned; the small care props require no additional pack.
	cup_area = point("opening_cup_pickup", "Take the waiting cup", Vector3(-0.85, 0, 1.4))
	box(cup_area, "StoneStep", Vector3(0, 0.10, 0), Vector3(0.60, 0.20, 0.48), Color(0.40, 0.39, 0.34))
	waiting_cup = make_cup(cup_area, Vector3(0, 0.205, 0))
	cup_area.set_meta("interaction_anchor", waiting_cup.position + Vector3.UP * 0.13)
	tray_area = point("opening_cup_deliver", "Set the water within reach", Vector3(-0.85, 0, -1.1))
	box(tray_area, "BedsideShelf", Vector3(0, 0.67, 0), Vector3(0.72, 0.065, 0.40), TIMBER)
	for x: float in [-0.27, 0.27]:
		box(tray_area, "ShelfLeg", Vector3(x, 0.33, 0), Vector3(0.065, 0.66, 0.065), TIMBER)
	box(tray_area, "CleanLinen", Vector3(0, 0.711, 0), Vector3(0.58, 0.015, 0.30), LINEN)
	delivered_cup = make_cup(tray_area, Vector3(-0.12, 0.72, 0))
	tray_area.set_meta("interaction_anchor", delivered_cup.position)
	# The screen and supported bench give Elna's care a clear location.
	for x: float in [-0.60, 0.60]:
		box(tray_area, "ScreenPost", Vector3(x, 0.91, -0.54), Vector3(0.055, 1.82, 0.055), TIMBER)
	box(tray_area, "ScreenCrossbar", Vector3(0, 1.79, -0.54), Vector3(1.28, 0.055, 0.055), TIMBER)
	var linen:=preload("res://scripts/builders/weathered_frame.gd").place(tray_area,host.world_materials,str(host.settings.settings.get("quality_preset","balanced")),"care_linen")
	if linen!=null: linen.name="PrivacyLinen"
	var screen_clearance := StaticBody3D.new()
	screen_clearance.collision_layer = 1 << 6
	screen_clearance.collision_mask = 0
	screen_clearance.position = Vector3(0, 1.02, -0.54)
	var screen_shape := CollisionShape3D.new()
	var screen_box := preload("res://scripts/immutable_collision_shapes.gd").box(Vector3(1.17, 1.42, 0.06))
	screen_shape.shape = screen_box
	screen_clearance.add_child(screen_shape)
	tray_area.add_child(screen_clearance)
	care_bench = Node3D.new()
	care_bench.name = "CareBenchAnchor"
	care_bench.position = tray_area.position + Vector3(0.84, 0, -0.88)
	add_child(care_bench)
	box(care_bench, "SupportedCareBench", Vector3(0, 0.44, 0.12), Vector3(0.78, 0.10, 0.46), TIMBER)
	for x: float in [-0.27, 0.27]:
		box(care_bench, "CareBenchLeg", Vector3(x, 0.21, 0.12), Vector3(0.075, 0.42, 0.40), TIMBER)
	coat_area = point("opening_coat_shelter", "Fold Oren's coat out of the weather", Vector3(1.3, 0, 0.6))
	box(coat_area, "CoatBench", Vector3(0, 0.54, 0), Vector3(1.26, 0.08, 0.55), TIMBER)
	for x: float in [-0.49, 0.49]:
		box(coat_area, "BenchLeg", Vector3(x, 0.26, 0), Vector3(0.085, 0.52, 0.37), TIMBER)
	box(coat_area, "ShelteredShelf", Vector3(0.34, 0.92, -0.18), Vector3(0.62, 0.055, 0.38), TIMBER)
	box(coat_area, "ShelfBack", Vector3(0.34, 0.74, -0.34), Vector3(0.62, 0.38, 0.045), TIMBER)
	coat = Node3D.new()
	coat.name = "OrensMendedCoat"
	coat_area.add_child(coat)
	_mount_coat()

func refresh() -> void:
	var early := not CareGuidance.chapter_closed(host.story_state, host.quests)
	var on_tray := flag("opening_cup_delivered") or flag("opening_cup_returned")
	var carrying := CareGuidance.carries_cup(host.story_state)
	_sync_patient(early and not on_tray)
	tray_area.prompt = "Set the water within reach" if early else "Set the cup back on the shrine tray"
	tray_area.display_name = tray_area.prompt
	set_available(cup_area, early and not carrying and not on_tray)
	set_available(tray_area, carrying)
	button_sewn = _anwen_sewed_button()
	var button_visit := button_sewn and not flag("novel_oren_buried") and is_instance_valid(coat_art)
	coat_area.prompt = "Look at the new button on Oren’s coat" if button_visit else "Fold Oren's coat out of the weather"
	coat_area.display_name = coat_area.prompt
	set_available(coat_area, button_visit or (early and not flag("opening_coat_sheltered")))
	waiting_cup.visible = early and not carrying and not on_tray
	delivered_cup.visible = on_tray
	coat.visible = not flag("novel_oren_buried")
	if not carrying:
		clear_carried_cup()
	var folded := flag("opening_coat_sheltered") or button_sewn
	coat.position = Vector3(.28,.5802,-.04) if folded else Vector3(-.24,.5802,.10)
	if is_instance_valid(coat_art):
		# The loose button stays at the same place on the bench when Kael
		# puts the sleeve under the shelf. Anwen is the one who sews it on.
		var loose_on_bench := Vector3(.035,.5804,.105)
		coat_art.show_pose(folded,button_sewn,loose_on_bench-coat.position)
	coat_area.set_meta("interaction_anchor", coat.position + Vector3.UP * 0.025)
	host.interaction_focus_dirty = true

func _sync_patient(needed: bool) -> void:
	if not needed:
		_release_patient()
		return
	if patient_owned:
		return
	injured_actor = preload("res://scripts/story_cast_profile.gd").registered_actor(host.zone_root, "elna")
	if not is_instance_valid(injured_actor) or not is_instance_valid(care_bench):
		return
	if str(injured_actor.get_meta("locomotion_owner", "")) not in ["", "greyfen_life"]:
		return
	injured_actor.global_transform = care_bench.global_transform
	injured_actor.set_meta("locomotion_owner", "opening_care")
	injured_actor.set_meta("story_actor_alias", "injured_traveler")
	injured_driver = injured_actor.find_child("CharacterAnimationDriver", true, false)
	patient_owned = true

func _release_patient() -> void:
	if not patient_owned:
		return
	patient_owned = false
	if is_instance_valid(injured_actor):
		# Keep the actual person at the bench; her routine walks home from here.
		injured_actor.remove_meta("locomotion_owner")
		injured_actor.remove_meta("story_actor_alias")
	if is_instance_valid(injured_driver):
		injured_driver.set_life_activity("")
	injured_driver = null

func activate(id: String) -> void:
	if host.current_zone_id != "greyfen" or get_parent() != host.zone_root or not flag("opening_care_enabled"):
		return
	var early := not CareGuidance.chapter_closed(host.story_state, host.quests)
	match id:
		"opening_cup_pickup":
			if not early or not cup_area.is_interaction_enabled(): return
			commit({"opening_cup_carried": true})
			if host.player.animation_driver != null:
				host.player.animation_driver.play_story_gesture("offer", 0.85)
			host.hud.set_guidance_hint("Leave the water on the linen-covered tray beside the privacy screen.", 9.0)
		"opening_cup_deliver":
			if not tray_area.is_interaction_enabled() or not CareGuidance.carries_cup(host.story_state): return
			if not early:
				commit({"opening_cup_carried": false, "opening_cup_returned": true})
				host.hud.set_guidance_hint("You set the cup back on the shrine tray.", 4.0)
				return
			commit({"opening_cup_carried": false, "opening_cup_delivered": true})
			show_scene("opening_care_water")
			var traveler_driver: Node = injured_actor.find_child("CharacterAnimationDriver", true, false) if is_instance_valid(injured_actor) else null
			if traveler_driver != null:
				# Receiving water must not replace the supported seated pose with
				# a standing, full-body offer animation during paused dialogue.
				traveler_driver.set_life_activity("sit")
		"opening_coat_shelter":
			if button_sewn and coat.visible and is_instance_valid(coat_button):
				if not LittleCoat.inspect_button(self,host,coat_button):
					host.hud.toast("Anwen has sewn the new button onto Oren’s coat.")
				return
			if not early or not coat_area.is_interaction_enabled(): return
			commit({"opening_coat_sheltered": true})
			show_scene("opening_care_coat")

func commit(flags: Dictionary) -> void:
	host.story_state.begin_change()
	for key: String in flags:
		host.story_state.set_flag(key, flags[key])
	host.story_state.end_change()
	refresh()
	host.story_save_pending = true
	host.call_deferred("_persist_story_action")

func show_scene(id: String, actor: Node3D = null) -> void:
	if actor == null:
		actor = host.zone_root.find_child("sister_anwen", true, false) as Node3D
	var content: Dictionary = host.dialogue.get_dialogue(id)
	if actor != null and actor.global_position.distance_to(global_position) < 5.0:
		host._stage_dialogue_moment(actor)
		if id == "opening_care_coat" and flag("opening_coat_sheltered"):
			preload("res://scripts/views/opening_coat_insert.gd").bind_pages(content, host, coat, mended_cuff, coat_button)
		preload("res://scripts/story_performance.gd").begin(actor, host.player, content, host.story_state)
	host.audio.set_dialogue_active(true)
	host.audio.set_game_paused(true)
	host.get_tree().paused = true
	var introduction_key := preload("res://scripts/story_cast_profile.gd").introduce(host, "anwen", content)
	host.hud.show_dialogue(host._prepare_dialogue_presence(content))
	preload("res://scripts/story_cast_profile.gd").remember_introduction(host, introduction_key)

func _process(_delta: float) -> void:
	if host == null or host.current_zone_id != "greyfen" or get_parent() != host.zone_root or host.player == null:
		return
	if is_instance_valid(injured_driver): injured_driver.set_life_activity("sit")
	if not hinted and cup_area.is_interaction_enabled() and not flag("opening_care_introduced") and not flag("opening_coat_sheltered") and str(host.story_state.get_flag("greyfen_guide", "")) != "active" and host.player.global_position.distance_to(global_position) < 4.0 and not CareGuidance.chapter_closed(host.story_state, host.quests):
		hinted = true
		host.hud.set_guidance_hint("Anwen keeps water by the step. A small coat lies on the bench beside her.", 7.0)
	if not CareGuidance.carries_cup(host.story_state):
		clear_carried_cup()
		return
	if not is_instance_valid(carried_cup) or carrier != host.player:
		clear_carried_cup()
		carrier = host.player
		carried_cup = make_cup(carrier, Vector3.ZERO)
		carried_cup.name = "OpeningWaterCup"
		carried_cup.top_level = true
		var driver: Node = carrier.get("animation_driver") as Node
		hand_skeleton = driver.call("get_skeleton") as Skeleton3D if driver != null else null
		hand_bone = -1
		if hand_skeleton != null:
			for alias: String in ["hand_l", "LeftHand", "hand.L", "mixamorig:LeftHand"]:
				hand_bone = hand_skeleton.find_bone(alias)
				if hand_bone >= 0: break
	var hand_position: Vector3 = carrier.global_transform * Vector3(-0.28, 0.90, -0.08)
	if is_instance_valid(hand_skeleton) and hand_bone >= 0:
		hand_position = (hand_skeleton.global_transform * hand_skeleton.get_bone_global_pose(hand_bone)).origin
	carried_cup.global_transform = Transform3D(Basis(Vector3.UP, carrier.global_rotation.y), hand_position + Vector3(0, -0.025, 0))

func _exit_tree() -> void:
	_release_patient()
	clear_carried_cup()

func clear_carried_cup() -> void:
	if is_instance_valid(carried_cup):
		carried_cup.queue_free()
	carried_cup = null
	carrier = null
	hand_skeleton = null
	hand_bone = -1

func flag(id: String) -> bool:
	return bool(host.story_state.get_flag(id, false))

func point(id: String, prompt: String, pos: Vector3) -> Area3D:
	var area := Interactable.new()
	area.setup(id, "story_activity", prompt)
	area.position = pos
	area.display_name = prompt
	area.build_collision(0.80)
	add_child(area)
	host._connect_interactable(area)
	return area

func set_available(area: Area3D, enabled: bool) -> void:
	area.call("set_interaction_enabled", enabled)
	if not enabled:
		host._remove_interaction_candidate(area)

func box(parent: Node3D, id: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = id
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = pos
	if color==TIMBER or id=="StoneStep":
		var kind:="timber" if color==TIMBER else "medieval_brick"
		mesh.material_override=host.world_materials.get_material(kind,str(host.settings.settings.get("quality_preset","balanced")),Color("a99478") if color==TIMBER else Color("89867e"),0.,false)
	else:
		mesh.material_override = host._mat(color)
	parent.add_child(mesh)
	return mesh

func make_cup(parent: Node3D, pos: Vector3) -> Node3D:
	var cup := Node3D.new()
	cup.position = pos
	parent.add_child(cup)
	var shell := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.071
	cylinder.bottom_radius = 0.052
	cylinder.height = 0.13
	cylinder.radial_segments = 16
	shell.mesh = cylinder
	shell.position.y = 0.065
	shell.material_override = host._mat(Color(0.47, 0.30, 0.19))
	cup.add_child(shell)
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.061
	disc.bottom_radius = 0.061
	disc.height = 0.002
	disc.radial_segments = 16
	water.mesh = disc
	water.position.y = 0.131
	water.material_override = host._mat(Color(0.14, 0.22, 0.23))
	cup.add_child(water)
	var handle := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.025
	ring.outer_radius = 0.040
	ring.rings = 12
	ring.ring_segments = 8
	handle.mesh = ring
	handle.position = Vector3(0.073, 0.065, 0)
	handle.rotation.x = PI / 2.0
	handle.material_override = shell.material_override
	cup.add_child(handle)
	return cup

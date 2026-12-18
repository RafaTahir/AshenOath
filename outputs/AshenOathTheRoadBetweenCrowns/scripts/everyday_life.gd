extends Node

## Optional presentation owned by StoryActivities. StoryState retains durable facts.
const EcologyResponse = preload("res://scripts/models/ecology_response.gd")
const WeaverSilk = preload("res://scripts/views/gallows_weaver_working_strand.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
const RestMeal = preload("res://scripts/core/rest_meal.gd")
const Scenes = preload("res://scripts/story_world_scenes.gd")
const Shelf = preload("res://scripts/models/keepsake_shelf.gd")
var host
var content: Dictionary = {}
var social_cooldowns: Dictionary = {}
var joinable: Dictionary = {}
var personal_offer_generation := 0
var personal_offers: Dictionary = {}
var ecology: Array[Dictionary] = []
var decision_elapsed := 0.0
var pending_assets: Dictionary = {}
var work: Dictionary = {}
var meal: Dictionary = {}
var presentation: Node
var keepsake_shelf: Node3D
var shelf_menu := preload("res://scripts/views/keepsake_shelf_menu.gd").new()
var surrender_targets: Array[Dictionary]=[]
const FRESH_FISH_LIMIT := 6
const FISHING := {
	"greyfen":{"bank":Vector3(-8,0,8),"water":Vector3(-8,0.08,5.1)},
	"wychwood":{"bank":Vector3(-7,0,3.6),"water":Vector3(-7,0.08,0.8)},
	"marsh_crossing":{"bank":Vector3(-5.8,0,7.3),"water":Vector3(-8,0.05,8.4)}
}
const MEALS := ["grilled_fish", "fish_broth", "bread_supper"]

static func current(game) -> Node:
	return game.zone_root.get_node_or_null("StoryActivities/EverydayLife") if is_instance_valid(game.zone_root) else null

static func install(game, parent: Node) -> void:
	if parent.get_node_or_null("EverydayLife") != null: return
	var owner = load("res://scripts/everyday_life.gd").new()
	owner.name = "EverydayLife"
	owner.host = game
	parent.add_child(owner)
	owner.configure()

func configure() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/everyday_life.json"))
	if parsed is Dictionary: content = parsed
	host.vendor_service.clock = host.day_night
	if host.runtime_packs != null:
		host.runtime_packs.pack_ready.connect(_assets_ready)
		host.runtime_packs.pack_failed.connect(_assets_failed)
	for scene: Dictionary in Scenes.data().get("scenes", []):
		if str(scene.zone) != str(host.current_zone_id) or not scene.has("activity_point"): continue
		var point: Array = scene.activity_point
		point_action("work:" + str(scene.id), str(scene.activity_prompt), Vector3(point[0], point[1], point[2]))
	if str(host.current_zone_id) in ["greyfen", "wychwood", "old_mill", "bandit_road", "vargan_approach", "ruins"]:
		point_action("stone", "Take a loose stone", Vector3(-3.8, 0, 10.4), true)
	if str(host.current_zone_id) in ["greyfen", "old_mill"]:
		point_action("kitchen", "Prepare a meal at the kitchen", Vector3(-1,0,7.6) if str(host.current_zone_id) == "greyfen" else Vector3(-5.6,0,10.2))
	if host.current_zone_id == "marsh_crossing":
		point_action("pale_stone", "Look at the pale stone", preload("res://scripts/builders/marsh_footing.gd").ORIGIN)
	if FISHING.has(str(host.current_zone_id)):
		point_action("fish","Borrow the bank rod",FISHING[str(host.current_zone_id)].bank)
	if str(host.current_zone_id) == "greyfen":
		keepsake_shelf = point_action("keepsakes","Arrange keepsakes",Vector3(-2.2,0,11.8))
		counter(keepsake_shelf,"trinkets",Vector3(1.65,.10,.48),.76)
		for index: int in Shelf.ORDER:
			var slot := point_action("keepsake_slot:" + str(index), "Arrange keepsakes · " + Shelf.position_name(index), keepsake_shelf.position + Shelf.offset(index, 0.78))
			slot.set_meta("slot",index)
			box(slot,Vector3(0.4,0.015,0.18),Vector3.ZERO,Color(0.24,0.29,0.25))
	presentation = load("res://scripts/everyday_world_presentation.gd").new()
	add_child(presentation)
	presentation.configure(self)
	if is_instance_valid(keepsake_shelf) and not Shelf.placements(host.story_state).is_empty():
		if OS.has_feature("web") and not host.runtime_packs.is_ready("leisure"):
			host.runtime_packs.request_pack("leisure",30)
	preload("res://scripts/regional_meet.gd").install(self)
	preload("res://scripts/views/wychwood_pack_encounter.gd").install_targets(self)
	for area: Node in host.zone_root.get_children():
		if area is Area3D and area.has_meta("design_ecology") and area.is_visible_in_tree():
			register_ecology(area)

func register_ecology(area: Area3D) -> void:
	var driver = area.find_child("CharacterAnimationDriver", true, false)
	if driver == null or not is_instance_valid(driver.character_root): return
	var sighting: Dictionary = area.get_meta("design_ecology")
	var motion := EcologyResponse.new(sighting, driver.character_root.transform)
	if sighting.get("role", "") == "reed_choir" and sighting.get("zone", "") == "greyfen":
		preload("res://scripts/views/reed_choir_bank_attention.gd").install(area, driver, motion, host)
	elif area.interaction_id == "design_ecology:cairn_mother":
		preload("res://scripts/views/cairn_mother_foot.gd").install(area, driver, motion, host)
	elif area.interaction_id == WeaverSilk.STATION:
		WeaverSilk.install(area, driver, motion, host)
	elif area.interaction_id == "design_ecology:silt_maw":
		preload("res://scripts/views/silt_maw_sluice_sortings.gd").install(area, driver, host)
	ecology.append({"actor":weakref(area), "driver":weakref(driver), "motion":motion,
		"phase":-1, "visible_time":0.0, "event_clip":"", "event_phase":-1.0})
	var ambient: Node = area.find_child("NpcAmbient", true, false)
	if ambient != null: ambient.process_mode = Node.PROCESS_MODE_DISABLED

func life() -> Node:
	var zone: Variant = host.zone_root if is_instance_valid(host) else null
	if not is_instance_valid(zone): return null
	var controller: Node = zone.get_node_or_null("GreyfenLifeController")
	return controller if controller != null else zone.get_node_or_null("RegionalLifeController")

func append_topics(actor: Node3D, dialogue: Dictionary) -> void:
	var identity := Cast.canonical_identity(str(actor.get("interaction_id")))
	if identity == "" or not content.get("voices", {}).has(identity): return
	var actions: Array = dialogue.get_or_add("actions", [])
	var controller := life()
	if controller != null:
		var scene: Dictionary = controller.joinable_world_conversation(actor)
		if not scene.is_empty(): joinable[actor.get_instance_id()] = scene
	actions.append({"type":"everyday_action", "operation":"social_menu", "actor":actor.get_instance_id(), "label":"A moment, apart from business.", "record_in_history":false})

func choose(action: Dictionary) -> void:
	if str(action.get("operation", "")) == "keepsake":
		shelf_menu.choose(self, action)
		return
	host._resume_game()
	if action.get("operation", "") == WeaverSilk.ACTION:
		WeaverSilk.watch.call_deferred(host, action)
		return
	if str(action.get("operation", "")) == "cancel_assets":
		pending_assets.clear()
		return
	if str(action.get("operation","")) in ["meet","meet_rematch"]:
		if str(action.operation)=="meet":preload("res://scripts/regional_meet.gd").start(self,str(action.get("region","")))
		else:preload("res://scripts/regional_meet.gd").rematch(self,str(action.get("region","")))
		return
	if str(action.get("operation", "")) in ["cook", "eat", "reflect", "reflection_choice"]:
		choose_rest_activity(action)
		return
	if str(action.get("operation","")) == "fishing":
		var area := instance_from_id(int(action.get("station",0))) as Node3D
		if not safe_station(area) or not FISHING.has(str(host.current_zone_id)): return
		if host.inventory.fresh_fish_count() >= FRESH_FISH_LIMIT:
			host.hud.toast("Your pack holds six fresh fish. Cook a meal or see whether Nessa is buying.")
			return
		if not ensure_assets(action): return
		var fishing = load("res://scripts/fishing_activity.gd").new()
		add_child(fishing)
		if not fishing.begin(self,area,FISHING[str(host.current_zone_id)].water):
			fishing.queue_free()
			host.hud.toast("Finish what you are doing before borrowing the rod.")
		return
	var actor := instance_from_id(int(action.get("actor", 0))) as Node3D
	if not valid_actor(actor): return
	var identity := Cast.canonical_identity(str(actor.get("interaction_id")))
	var operation := str(action.get("operation", ""))
	if operation == "favour":
		for favour: Dictionary in content.get("favours",[]):
			if str(favour.id)!=str(action.get("favour","")) or not favour_available(favour,identity):continue
			var supplies: Dictionary = host.inventory.get(str(favour.kind))
			if int(supplies.get(str(favour.item),0))<1:
				host.hud.toast("You do not have that supply to spare.")
				return
			host.story_state.begin_change()
			host.story_state.set_flag("everyday_favour:"+str(favour.id),true)
			supplies[str(favour.item)]=int(supplies[str(favour.item)])-1
			host.story_state.record_evidence("everyday_keepsake:"+str(favour.id),{"title":favour.title,"kind":"observed","source":identity,"zone":host.current_zone_id,"text":favour.reply})
			host.hud.text_history.record("Kael · " + Cast.display_name(identity), str(favour.request), "choice", "everyday:favour:" + str(favour.id))
			host.story_state.end_change()
			host.inventory.changed.emit()
			var opening := str(favour.get("opening", "I can spare this for the work."))
			if speak(actor, opening, str(favour.reply), "favour:" + str(favour.id)):
				host.hud.toast(str(favour.title) + " · Kept for your shelf in Greyfen.")
			else:
				var speaker := Cast.display_name(identity)
				host.audio.set_game_paused(true)
				host.hud.show_dialogue({"name": speaker, "pages": [
					{"speaker": "Kael", "speaker_id": "player", "text": opening},
					{"speaker": speaker, "speaker_id": str(actor.get("interaction_id")), "text": favour.reply}],
					"actions": [{"type": "close", "label": "Return to the road", "record_in_history": false}]})
			persist()
		return
	if operation == "request_scene":
		var scene_id := str(action.get("scene", ""))
		if int(action.get("scene_generation", -1)) != personal_offer_generation or int(personal_offers.get(scene_id, 0)) != actor.get_instance_id(): return
		# Recheck the current actor, conditions and bound props after menu closure.
		# A stale menu cannot claim another actor or a now-unavailable scene.
		var offered: Dictionary = {}
		for scene: Dictionary in Scenes.data().get("scenes", []):
			if str(scene.id) == scene_id and Scenes.requestable_for(scene, host, actor):
				offered = scene
				break
		personal_offers.clear()
		personal_offer_generation += 1
		if offered.is_empty(): return
		var controller := life()
		if controller != null and not controller.request_world_scene(scene_id):
			host.hud.toast("Their work or the road needs attention first. Ask again when they are free.")
		return
	if operation == "social_menu":
		open_social(actor, identity)
		return
	if operation == "inspect":
		if not ensure_assets(action): return
		for object: Dictionary in content.get("objects", []):
			if str(object.id) != str(action.get("object", "")) or str(object.zone) != str(host.current_zone_id) or str(object.actor) != identity: continue
			var viewer = load("res://scripts/object_inspection.gd").new()
			add_child(viewer)
			viewer.finished.connect(func(): host._resume_game())
			if not viewer.open(host, object):
				viewer.queue_free()
				host.hud.toast("This object could not be prepared. Its owner's possessions are unchanged.")
				return
			host.story_state.set_flag("everyday_inspected:" + str(object.id), true)
			persist()
		return
	if operation == "join":
		var controller := life()
		if controller != null: controller.join_world_conversation(actor, joinable.get(actor.get_instance_id(), {}))
		return
	if operation == "rumour":
		for rumour: Dictionary in content.get("rumours", []):
			if str(rumour.zone) == str(host.current_zone_id) and str(rumour.actor) == identity:
				host.story_state.record_evidence("everyday_rumour:" + str(rumour.id), {"title":"An unconfirmed account", "kind":"testimony", "source":identity, "zone":host.current_zone_id, "text":rumour.claim})
				speak(actor, "What have you heard?", str(rumour.claim), "rumour:" + str(rumour.id))
				persist()
		return
	var voices: Dictionary = content.get("voices", {}).get(identity, {})
	if not voices.has(operation): return
	if operation == "apology":
		var controller := life()
		if controller == null or not controller.repair_minor_friction(actor):
			host.hud.toast("Give them room and lower the weapon first.")
			return
	var openings := {"greet":"Good to see you.", "reassure":"Could you use some company?", "joke":"Is there any good news?", "work":"What are you working on?", "apology":"I was in your way. I'm sorry."}
	speak(actor, str(openings.get(operation, "")), str(voices[operation]), operation)

func valid_actor(actor: Node3D) -> bool:
	return is_instance_valid(actor) and host.zone_root.is_ancestor_of(actor) and actor.is_visible_in_tree() and actor.global_position.distance_to(host.player.global_position) <= 4.0 and Presence.can_see(host.player, actor, 4.0) and not host._story_has_active_combat() and not host.zone_transition_pending

func open_social(actor: Node3D, identity: String) -> void:
	if not valid_actor(actor): return
	personal_offer_generation += 1
	personal_offers.clear()
	var actions: Array = []
	var labels := {"greet":"Greet", "reassure":"Offer company", "joke":"Share a lighter moment", "work":"Ask about work", "apology":"Apologize for crowding them"}
	var controller := life()
	for favour: Dictionary in content.get("favours",[]):
		if favour_available(favour,identity):
			actions.append(_favour_offer(actor, favour))
	for kind: String in labels:
		if not content.voices[identity].has(kind): continue
		if kind == "apology" and (controller == null or not controller.has_minor_friction(actor)): continue
		if kind in ["joke", "reassure"] and bool(host.story_state.honor_view(identity).get("grievance", false)): continue
		actions.append({"type":"everyday_action", "operation":kind, "actor":actor.get_instance_id(), "label":labels[kind]})
	if controller != null and joinable.has(actor.get_instance_id()):
		actions.append({"type":"everyday_action", "operation":"join", "actor":actor.get_instance_id(), "label":"Join their conversation"})
	for rumour: Dictionary in content.get("rumours", []):
		if str(rumour.zone) == str(host.current_zone_id) and str(rumour.actor) == identity:
			actions.append({"type":"everyday_action", "operation":"rumour", "actor":actor.get_instance_id(), "label":"Ask what has been heard locally"})
	for object: Dictionary in content.get("objects", []):
		if str(object.zone) == str(host.current_zone_id) and str(object.actor) == identity:
			actions.append({"type":"everyday_action", "operation":"inspect", "actor":actor.get_instance_id(), "object":object.id, "label":"May I look at " + str(object.title) + "?"})
	for scene: Dictionary in Scenes.data().get("scenes", []):
		if not Scenes.requestable_for(scene, host, actor): continue
		var scene_labels := {"everyday_mira_outing":"Walk the gathering bank together", "everyday_rook_outing":"Inspect the supplies together", "everyday_nera_outing":"Check the crossing together", "everyday_performance_rook":"Hear a short story", "everyday_performance_tor":"Watch the pin demonstration", "everyday_performance_table":"Share the table's tune"}
		personal_offers[str(scene.id)] = actor.get_instance_id()
		actions.append({"type":"everyday_action", "operation":"request_scene", "scene":scene.id, "scene_generation":personal_offer_generation, "actor":actor.get_instance_id(), "label":str(scene.get("offer_label", scene_labels.get(str(scene.id), "Spend a moment together")))})
	actions.append({"type":"close", "label":"Leave them to their work", "record_in_history":false})
	host.get_tree().paused = true
	host.audio.set_game_paused(true)
	host.hud.show_dialogue({"name":Cast.display_name(identity), "pages":[{"speaker":Cast.display_name(identity), "speaker_id":str(actor.get("interaction_id")), "text":"A moment between jobs.", "record_in_history":false}], "actions":actions})

func speak(actor: Node3D, opening: String, reply: String, key: String) -> bool:
	var controller := life()
	if controller == null: return false
	var identity := Cast.canonical_identity(str(actor.get("interaction_id")))
	var cooldown_key := identity + ":" + key
	if Time.get_ticks_msec() < int(social_cooldowns.get(cooldown_key, 0)): return false
	var turns: Array = [["player", "Kael", opening], [str(actor.get("interaction_id")), Cast.display_name(identity), reply]]
	if controller.play_optional_exchange(actor, turns, "everyday:" + cooldown_key):
		social_cooldowns[cooldown_key] = Time.get_ticks_msec() + 30000
		if identity == "mira" and key == "favour:stems":
			preload("res://scripts/views/mira_seed_case.gd").on_exchange(self, controller)
		elif identity == "nessa" and key == "favour:parcel":
			preload("res://scripts/views/nessa_delivery_sleeve.gd").on_exchange(self, controller)
		return true
	return false

func persist() -> void:
	host.story_save_pending = true
	host.call_deferred("_persist_story_action")

func point_action(id: String, prompt: String, position: Vector3, stone: bool = false) -> Node3D:
	var area = preload("res://scripts/interactable.gd").new()
	area.setup("everyday:" + id, "story_activity", prompt)
	area.position = preload("res://scripts/builders/activity_sites.gd").anchor(str(host.current_zone_id),id,host.river_safe_position(position,.6))
	area.build_collision(0.65)
	host.zone_root.add_child(area)
	area.set_meta("everyday_action", id)
	host._connect_interactable(area)
	if stone:
		var visual := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.11
		mesh.height = 0.15
		mesh.radial_segments = 10
		mesh.rings = 5
		visual.mesh = mesh
		visual.position.y = 0.06
		visual.material_override = host._mat(Color(0.32,0.34,0.30))
		area.add_child(visual)
	return area

func favour_available(favour: Dictionary, identity: String) -> bool:
	if str(favour.actor)!=identity or str(favour.zone)!=str(host.current_zone_id) or bool(host.story_state.get_flag("everyday_favour:"+str(favour.id),false)):return false
	return not favour.has("requires_scene") or bool(host.story_state.get_flag("world_scenes_heard",{}).get(str(favour.requires_scene),false))

func _favour_offer(actor: Node3D, favour: Dictionary) -> Dictionary:
	var id := str(favour.item)
	var is_ingredient := str(favour.kind) == "ingredients"
	var name := id.replace("_", " ").capitalize() if is_ingredient else str(host.inventory.get_item_name(id))
	var supplies: Dictionary = host.inventory.get(str(favour.kind))
	var count := int(supplies.get(id, 0))
	var reason := "You need one %s to share." % name.to_lower() if count <= 0 else ""
	var cost := "%s in your pack · %d → %d." % [name, count, count - 1] if count > 0 else ""
	var pinned := str(host.inventory.field_recipe_id)
	if is_ingredient and count > 0 and pinned != "":
		var recipe: Dictionary = host.inventory.recipe_status(pinned)
		var required := int(recipe.required.get(id, 0))
		if required > count - 1:
			cost += " Your pinned %s recipe needs %d %s." % [host.inventory.get_item_name(pinned), required, name.to_lower()]
	var model := {"title": "Sharing a supply", "label": str(favour.request), "commitment": str(favour.request),
		"option_key": "everyday:favour:" + str(favour.id), "cost": cost, "available": count > 0, "reason": reason}
	return {"type": "everyday_action", "operation": "favour", "actor": actor.get_instance_id(), "favour": favour.id,
		"label": favour.request, "decision_model": model, "available": count > 0, "unavailable_reason": reason}

func counter(parent:Node3D,art:String,size:Vector3,height:float) -> void:
	preload("res://scripts/builders/weathered_frame.gd").fixture(host,parent,art)
	_table_solid(parent,size,Vector3.UP*height)

func _table_solid(parent:Node3D,size:Vector3,point:Vector3) -> void:
	var body:=StaticBody3D.new()
	body.collision_layer=1
	body.set_meta("walkable_support",false)
	parent.add_child(body)
	body.position=point
	var collision:=CollisionShape3D.new()
	collision.shape=preload("res://scripts/immutable_collision_shapes.gd").box(size)
	body.add_child(collision)

func box(parent: Node3D, size: Vector3, point: Vector3, color: Color = Color(0.28,0.20,0.13), solid: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = preload("res://scripts/prop_craft_geometry.gd").box(size)
	mesh.material_override = preload("res://scripts/prop_craft_geometry.gd").material(color)
	mesh.position=point
	parent.add_child(mesh)
	if solid:_table_solid(parent,size,point)
	return mesh

func activate(area: Node3D) -> void:
	if not host.zone_root.is_ancestor_of(area) or area.global_position.distance_to(host.player.global_position) > 2.8: return
	var id := str(area.get_meta("everyday_action", ""))
	if id == "road_call":
		preload("res://scripts/views/wychwood_pack_encounter.gd").answer(self, area)
	elif id == "pale_stone":
		preload("res://scripts/views/marsh_stone_inspection.gd").open(self)
	elif id == "surrender":
		host.accept_ordinary_surrender(area.get_parent())
		area.set_interaction_enabled(false)
	elif id == "meet":
		preload("res://scripts/regional_meet.gd").open(self)
	elif id == "fish":
		choose({"operation":"fishing","station":area.get_instance_id()})
	elif id == "keepsakes" or id.begins_with("keepsake_slot:"):
		shelf_menu.open(self, area)
	elif id == "clean":
		presentation.clean_wear()
		host.audio.play_event("cloth")
	elif id.begins_with("trail:"):
		presentation.inspect_trail(area)
	elif id.begins_with("stock:"):
		presentation.browse_stock(area)
	elif id == "kitchen":
		if not safe_station(area): return
		var kitchen := RestMeal.kitchen(host.inventory, area, MEALS)
		show_actions("The kitchen", kitchen.words, kitchen.actions)
	elif id == "stone":
		if host.inventory.owned_count("loose_stone") >= 1:
			host.hud.toast("One loose stone is enough to carry.")
			return
		host.inventory.add_item("loose_stone", 1)
		host.hud.toast("Loose stone packed. Select it in the field-tool slot to throw.")
		persist()
	elif id.begins_with("work:"):
		var controller := life()
		var scene_id := id.trim_prefix("work:")
		if controller == null or controller.social_scene.is_empty() or str(controller.social_scene.get("world", {}).get("id", "")) != scene_id or int(controller.social_scene.get("index", 0)) != 2: return
		if bool(host.story_state.get_flag("everyday_work:" + scene_id, false)): return
		cancel_meal()
		if not Presence.claim(host.player,"work",get_instance_id()):return
		host.player.set_meta("cast_work_cancel",cancel_work)
		work = {"scene":scene_id, "area":weakref(area), "start":host.player.global_position, "elapsed":0.0}
		host.player._request_equipment(host.player.weapon_mode, host.player.get_selected_blade_id(), false)
		host.hud.toast(str(area.prompt))

func tick_work(delta: float) -> void:
	if work.is_empty(): return
	var area := work.area.get_ref() as Node3D
	var controller := life()
	if not is_instance_valid(area) or host.player.global_position.distance_to(work.start) > 0.35 or host._story_has_active_combat() or controller == null or controller.social_scene.is_empty():
		cancel_work()
		return
	if host.player.equipment_loadout.is_transitioning() or host.player.equipment_loadout.is_drawn(): return
	var activity:="sort_herbs" if str(work.scene).contains("mira") else "check_rope"
	var binding:=area.get_node_or_null("WorkBinding") as Node3D
	host.player.animation_driver.set_life_activity(activity)
	host.player.animation_driver.set_life_workstation({"activity":activity,"surface_prop":"work_binding" if binding!=null else "","point":area.global_position+Vector3.UP*0.38,"left":area.global_position+Vector3(-0.12,0.38,0),"right":area.global_position+Vector3(0.12,0.38,0),"lift":0.04})
	work.elapsed = float(work.elapsed) + delta
	if float(work.elapsed) < 3.0: return
	host.story_state.set_flag("everyday_work:" + str(work.scene), true)
	if host.world_vfx != null: host.world_vfx.pulse_interaction(area.global_position)
	host.audio.play_event("wood_contact")
	if binding!=null:binding.rotation.y=0.0
	cancel_work()
	persist()

func cancel_work() -> void:
	work.clear()
	if is_instance_valid(host) and is_instance_valid(host.player) and host.player.get_meta("cast_work_owner",0)==get_instance_id():
		host.player.animation_driver.clear_life_activity()
		Presence.release(host.player,"work",get_instance_id())

func show_actions(title: String, words: String, actions: Array) -> void:
	host.get_tree().paused = true
	host.audio.set_game_paused(true)
	host.hud.show_dialogue({"name":title, "pages":[{"speaker":"", "speaker_id":"narrator", "text":words}], "actions":actions})

func safe_station(area: Node3D) -> bool:
	return is_instance_valid(area) and host.zone_root.is_ancestor_of(area) and area.global_position.distance_to(host.player.global_position) <= 2.8 and get_parent()._rest_unavailable(area) == ""

func append_rest_actions(area: Node3D, actions: Array) -> String:
	var words := RestMeal.add_meals(host, area, actions, MEALS)
	actions.insert(actions.size()-1, {"type":"everyday_action", "operation":"reflect", "station":area.get_instance_id(), "label":"Put a thought in the journal", "record_in_history":false})
	return words

func choose_rest_activity(action: Dictionary) -> void:
	var area := instance_from_id(int(action.get("station", 0))) as Node3D
	if not safe_station(area):
		host.hud.toast("Come back to a safe resting or cooking place.")
		return
	var operation := str(action.get("operation", ""))
	if operation in ["reflect", "reflection_choice"]:
		reflect(action, area)
		return
	var item := str(action.get("item", ""))
	if item not in MEALS: return
	if operation == "cook" and str(area.get_meta("everyday_action", "")) != "kitchen": return
	if operation == "eat" and not get_parent().is_rest_place(area): return
	var quote: Dictionary = RestMeal.recovery(host, area, item) if operation == "eat" else RestMeal.recipe(host.inventory, item)
	if not quote.ok:
		host.hud.toast(str(quote.reason))
		return
	if not ensure_assets(action): return
	cancel_work()
	if not Presence.claim(host.player, "work", get_instance_id()): return
	host.player.set_meta("cast_work_cancel", cancel_meal)
	host.player._request_equipment(host.player.weapon_mode, host.player.get_selected_blade_id(), false)
	meal = {"operation":operation, "item":item, "area":weakref(area), "start":host.player.global_position, "elapsed":0.0, "posed":false}

func tick_meal(delta: float) -> void:
	if meal.is_empty(): return
	var area := meal.area.get_ref() as Node3D
	if not safe_station(area) or host.player.global_position.distance_to(meal.start) > 0.25:
		cancel_meal()
		return
	if host.player.equipment_loadout.is_transitioning(): return
	if host.player.equipment_loadout.is_drawn():
		cancel_meal()
		return
	if not bool(meal.posed):
		meal.posed = true
		if str(meal.operation) == "eat":
			host.player.animation_driver.set_life_activity("seated_eat")
			host.player.animation_driver.set_activity_prop("bread" if str(meal.item) == "bread_supper" else "bowl")
		else:
			host.player.animation_driver.set_life_activity("bake")
			var packed := load("res://assets/everyday/cooking_pot.glb") as PackedScene
			if packed != null:
				var pot := packed.instantiate() as Node3D
				area.add_child(pot)
				pot.position = Vector3(0.5,0.2,0.3)
				meal["pot"] = weakref(pot)
	meal.elapsed = float(meal.elapsed) + delta
	if float(meal.elapsed) < 4.0: return
	var item := str(meal.item)
	var result: Dictionary
	if str(meal.operation) == "cook":
		var quote := RestMeal.recipe(host.inventory, item)
		result = host.crafting.cook_result(item, func(): return safe_station(area)) if quote.ok else {"ok":false, "message":quote.reason}
	else:
		result = RestMeal.eat(host, area, item)
		if result.ok and area.get("interaction_id") != preload("res://scripts/models/flour_store_lodging.gd").STATION:
			var controller := life()
			if controller != null:
				for entry: Dictionary in controller.actors:
					if valid_actor(entry.node):
						speak(entry.node, "A little company with supper?", "For a moment. The work will still be there afterward.", "meal")
						break
	cancel_meal()
	host.hud.toast(str(result.message))
	if bool(result.get("ok",false)): persist()

func cancel_meal() -> void:
	if not meal.is_empty() and meal.has("pot"):
		var pot: Node = meal.pot.get_ref()
		if is_instance_valid(pot): pot.queue_free()
	meal.clear()
	if is_instance_valid(host.player):
		if host.player.get_meta("cast_work_owner",0)==get_instance_id() and is_instance_valid(host.player.animation_driver): host.player.animation_driver.clear_life_activity()
		Presence.release(host.player, "work", get_instance_id())

func reflect(action: Dictionary, area: Node3D) -> void:
	preload("res://scripts/views/rest_journal.gd").open(self, area, action)

func ensure_assets(action: Dictionary) -> bool:
	if not OS.has_feature("web") or host.runtime_packs.is_ready("leisure"): return true
	pending_assets = action.duplicate(true)
	if host.runtime_packs.get_state("leisure") == "failed": host.runtime_packs.retry_pack("leisure")
	else: host.runtime_packs.request_pack("leisure", 0)
	if action.get("operation") == "keepsake":
		shelf_menu.loading_page(self)
		return false
	host.get_tree().paused = true
	host.audio.set_game_paused(true)
	host.hud.show_dialogue({"name":"Preparing the activity", "pages":[{"speaker":"", "text":"The optional activity's objects are being prepared. Your journey is kept."}], "actions":[{"type":"everyday_action", "operation":"cancel_assets", "label":"Return to the road"}]})
	return false

func _assets_ready(id: String) -> void:
	if id != "leisure" or get_parent().get_parent() != host.zone_root: return
	if is_instance_valid(presentation): presentation.refresh_keepsakes()
	if pending_assets.is_empty(): return
	var action := pending_assets.duplicate(true)
	pending_assets.clear()
	if action.get("operation") == "keepsake":
		shelf_menu.assets_ready(self, action)
	else:
		choose(action)

func _assets_failed(id: String, reason: String) -> void:
	if id != "leisure" or pending_assets.is_empty() or get_parent().get_parent() != host.zone_root: return
	if pending_assets.get("operation") == "keepsake":
		if shelf_menu.owns_loading_page(self, pending_assets): shelf_menu.loading_page(self, reason)
		return
	var retry := pending_assets.duplicate(true)
	retry["type"] = "everyday_action"
	retry["label"] = "Retry activity"
	host.hud.show_dialogue({"name":"Activity unavailable", "pages":[{"speaker":"", "text":reason}], "actions":[retry, {"type":"everyday_action", "operation":"cancel_assets", "label":"Return to the road"}]})

func _physics_process(delta: float) -> void:
	if not is_instance_valid(host.player) or get_parent().get_parent() != host.zone_root or not host.game_started or host.zone_transition_pending or not host.player.can_control: return
	if host.day_night != null: host.day_night.active_play_seconds += delta
	tick_work(delta)
	tick_meal(delta)
	var combat: bool = host._story_has_active_combat()
	var ground_speed := 0.0
	if host.player.is_on_floor():
		ground_speed = Vector2(host.player.velocity.x, host.player.velocity.z).length()
	decision_elapsed += delta
	var sample_due := decision_elapsed >= 0.25
	var step := decision_elapsed
	if sample_due:
		decision_elapsed = 0.0
		preload("res://scripts/views/wychwood_pack_encounter.gd").tick_targets(self)
	for entry: Dictionary in ecology:
		var actor := entry.actor.get_ref() as Node3D
		var driver = entry.driver.get_ref()
		if not is_instance_valid(actor) or not is_instance_valid(driver): continue
		var distant: bool = actor.global_position.distance_squared_to(host.player.global_position) > 225.0 or not actor.is_visible_in_tree()
		if driver.distance_suspended != distant: driver.set_distance_suspended(distant)
		var motion: EcologyResponse = entry.motion
		if distant or combat or driver.dead or driver.action_active or driver.story_dialogue_active:
			if int(entry.phase) != -2:
				driver.clear_observation_clip()
				driver.set_creature_presence("", "", 0.0)
				motion.reset()
				driver.character_root.transform = motion.pose
				entry.phase = -2
				entry.event_phase = -1.0
				entry.visible_time = 0.0
			continue
		var sighting: Dictionary = actor.get_meta("design_ecology")
		motion.update(delta, actor.to_local(host.player.global_position), ground_speed)
		if driver.character_root.transform != motion.pose: driver.character_root.transform = motion.pose
		if int(entry.phase) != motion.state:
			var selected := motion.selected_clip()
			if not driver.set_observation_clip(selected): continue
			entry.phase = motion.state
			entry.event_phase = -1.0
			driver.set_creature_presence(str(sighting.role), "feeding" if selected == "Feed" else "attentive", 0.65)
		if not sample_due: continue
		var near := actor.global_position.distance_to(host.player.global_position) < 3.0
		var camera: Camera3D = host.get_viewport().get_camera_3d()
		var visible: bool = camera != null and actor.is_visible_in_tree() and not camera.is_position_behind(actor.global_position) and host.get_viewport().get_visible_rect().has_point(camera.unproject_position(actor.global_position)) and Presence.can_see(host.player, actor, 12.0)
		_tick_ecology_contact(entry, sighting, actor, driver, visible and motion.state < EcologyResponse.State.ALERT)
		entry.visible_time = float(entry.visible_time) + step if visible and not near else 0.0
		if float(entry.visible_time) >= 4.0 and not host.story_state.evidence.has(str(actor.interaction_id)):
			host.story_state.record_evidence(str(actor.interaction_id), {"zone":host.current_zone_id, "kind":"observed", "title":sighting.title, "text":sighting.observation})
			host.hud.toast("Observed: " + str(sighting.name))
			persist()

func _tick_ecology_contact(entry: Dictionary, sighting: Dictionary, actor: Node3D, driver: Node, visible: bool) -> void:
	var sample: Dictionary = driver.observation_motion_sample()
	if not visible or sample.is_empty():
		entry.event_phase = -1.0
		return
	var clip := str(sample.clip).get_file().to_lower()
	var phase := float(sample.phase)
	var previous := float(entry.event_phase)
	if str(entry.event_clip) != clip: previous = -1.0
	entry.event_clip = clip
	entry.event_phase = phase
	if previous < 0.0: return
	if str(sighting.role) == "shroud_swimmer" and clip in ["idle", "feed"] \
			and (phase_crossed(previous, phase, 0.25) or phase_crossed(previous, phase, 0.75)):
		_ecology_water_contact(entry, driver)
	for event: Dictionary in sighting.get("contact_events", []):
		if clip != str(event.clip).to_lower(): continue
		if phase_crossed(previous, phase, float(event.fraction)):
			host.audio.play_spatial_event(str(event.cue), actor.global_position, host.player.global_position, 12.0, float(event.get("cooldown", 6.0)), 0.015)

static func phase_crossed(previous: float, current: float, contact: float) -> bool:
	if not is_finite(previous) or not is_finite(current) or not is_finite(contact): return false
	if previous < 0.0 or previous >= 1.0 or current < 0.0 or current >= 1.0 or contact <= 0.0 or contact >= 1.0: return false
	# No catch-up events after a hitch, suspension or seek. A normal wrap is
	# supported and the same sampled phase can never emit twice.
	var advanced := fposmod(current - previous, 1.0)
	if advanced <= 0.0 or advanced > 0.45: return false
	var to_contact := fposmod(contact - previous, 1.0)
	return to_contact > 0.0 and to_contact <= advanced

func _ecology_water_contact(entry: Dictionary, driver: Node) -> void:
	if not is_instance_valid(host.world_vfx): return
	var skeleton: Skeleton3D = driver.get_skeleton()
	if skeleton == null: return
	if not entry.has("water_probes"):
		entry.water_probes = []
		var source: Node = skeleton
		while source != null:
			if source.has_meta("authored_creature_water_probes"):
				for raw: Dictionary in source.get_meta("authored_creature_water_probes", []):
					var offset: Array = raw.get("offset", [])
					var bone := skeleton.find_bone(str(raw.get("bone_name", "")))
					if bone < 0 or offset.size() != 3: continue
					var local := Vector3(float(offset[0]), float(offset[1]), float(offset[2]))
					if local.is_finite(): entry.water_probes.append({"bone":bone, "offset":local})
				break
			if source == driver.character_root: break
			source = source.get_parent()
	if entry.water_probes.is_empty(): return
	var water := host.zone_root.get_node_or_null("CampaignAuthoredLandscape") as MeshInstance3D
	if water == null or water.mesh == null: return
	if not entry.has("water_transform") or entry.water_transform != water.global_transform:
		entry.water_transform = water.global_transform
		entry.water_triangles = PackedVector3Array()
		for surface in water.mesh.get_surface_count():
			if water.mesh.surface_get_name(surface) != "water": continue
			var arrays := water.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if indices.is_empty():
				for vertex: Vector3 in vertices: entry.water_triangles.append(water.global_transform * vertex)
			else:
				for index: int in indices: entry.water_triangles.append(water.global_transform * vertices[index])
	for probe: Dictionary in entry.water_probes:
		var point: Vector3 = skeleton.global_transform * (skeleton.get_bone_global_pose(int(probe.bone)) * probe.offset)
		var triangles: PackedVector3Array = entry.water_triangles
		for index in range(0, triangles.size() - 2, 3):
			var contact := water_contact_on_triangle(point, triangles[index], triangles[index+1], triangles[index+2])
			if contact.is_finite():
				host.world_vfx.pulse_water_contact(contact, host.player.global_position)
				return

static func water_contact_on_triangle(point: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	if not point.is_finite() or not a.is_finite() or not b.is_finite() or not c.is_finite(): return Vector3.INF
	var denominator := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(denominator) < 0.000001: return Vector3.INF
	var u := ((b.z - c.z) * (point.x - c.x) + (c.x - b.x) * (point.z - c.z)) / denominator
	var v := ((c.z - a.z) * (point.x - c.x) + (a.x - c.x) * (point.z - c.z)) / denominator
	var w := 1.0 - u - v
	if minf(u, minf(v, w)) < -0.0001: return Vector3.INF
	var level := u * a.y + v * b.y + w * c.y
	return Vector3(point.x, level, point.z) if absf(point.y - level) <= 0.065 else Vector3.INF

func _notification(what:int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_EXIT_TREE]:
		cancel_work()
		if not meal.is_empty():cancel_meal()

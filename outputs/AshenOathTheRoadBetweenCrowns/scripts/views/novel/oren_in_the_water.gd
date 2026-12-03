extends "res://scripts/interactable.gd"

const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")
const ART := "res://assets/landscape/oren_at_the_crossing.png"
const STATION := "oren_in_the_water"
const LABEL := "Look into the water beside the bridge"
const CENTRE := Vector2(4.82, -.68)
const SPAN := Vector2(.83, .96)

var state: Node
var water: MeshInstance3D
var material: ShaderMaterial
var high_light := false
var lit := -1.0

static func install(context: ZoneBuildContext) -> void:
	var river := context.zone_root.get_node_or_null("LivingRiverSection") as Node3D
	if river == null or river.has_node(STATION): return
	var surface := river.get_node_or_null("FlowingRiverWater") as MeshInstance3D
	if surface == null or not surface.material_override is ShaderMaterial: return
	var site := new()
	site.name = STATION
	site.setup(STATION, "field_observation", LABEL)
	site.display_name = Text.localize("Light on the water")
	site.state = context.story_state
	site.water = surface
	site.material = surface.material_override as ShaderMaterial
	# The collision belongs on walkable earth, behind the north bank barrier.
	site.position = Vector3(CENTRE.x, 0.0, -2.46)
	site.set_meta("interaction_anchor", Vector3(0.0, .48, .08))
	site.set_meta("interaction_reach", 1.76)
	site.build_collision(.72)
	river.add_child(site)
	site._attach_camera_marks()
	site.state.changed.connect(site._refresh)
	var settings: Node = context.settings
	if is_instance_valid(settings):
		settings.changed.connect(site._settings_changed)
		site._settings_changed(settings.settings)
	var packs: Node = context.construction_host().coordinator.runtime_packs
	if is_instance_valid(packs): packs.pack_ready.connect(site._when_ready)
	site._refresh()
	context.construction_host()._connect_interactable(site)

func _attach_camera_marks() -> void:
	var shape := Marker3D.new()
	shape.name = &"LightBetweenRipples"
	add_child(shape)
	shape.global_position = water.to_global(Vector3(CENTRE.x, .018, CENTRE.y))
	var eye := Marker3D.new()
	eye.name = &"AboveTheBank"
	add_child(eye)
	# Both eye and subject lie on the water side of the invisible safety rail.
	eye.global_position = water.to_global(Vector3(CENTRE.x-.04, 1.44, CENTRE.y-.96))
	material.set_shader_parameter("memory_centre", CENTRE)
	material.set_shader_parameter("memory_size", SPAN)

func _when_ready(_pack: String) -> void:
	if material.get_shader_parameter("boy_in_water") == null: _refresh()

func _available() -> bool:
	return state.get_flag("novel_edition", 0) == 1 and (state.get_flag("oren_name_spoken", false) == true or state.has_evidence("ritual_stones"))

func _refresh() -> void:
	var available := _available()
	if available and material.get_shader_parameter("boy_in_water") == null:
		if ResourceLoader.exists(ART, "Texture2D"):
			var plate := load(ART) as Texture2D
			if plate != null: material.set_shader_parameter("boy_in_water", plate)
	available = available and material.get_shader_parameter("boy_in_water") != null
	set_interaction_enabled(available)
	var strength := (.95 if high_light else .53) if available else 0.0
	if strength != lit:
		material.set_shader_parameter("memory_light", strength)
		lit = strength

func _settings_changed(options: Dictionary) -> void:
	material.set_shader_parameter("quiet_water", bool(options.get("reduced_motion", false)))

func get_context_prompt() -> String:
	return Text.localize(LABEL)

func look(host: Node) -> void:
	if host.current_zone_id != "wychwood" or not host.zone_root.is_ancestor_of(self) or not is_interaction_enabled() or not _available(): return
	if not is_instance_valid(host.player) or host.player.global_position.distance_squared_to(global_position) > 2.4 * 2.4: return
	var layer := host.zone_root.get_node_or_null("StoryActivities/NovelScenes") as Node
	if layer == null or not layer.pending.is_empty(): return
	var shot := {"subject":"part:LightBetweenRipples", "interior_eye":^"AboveTheBank",
		"target_height":0.0, "include_player":false, "framing":"insert", "seconds":4.5,
		"caption":Text.localize("A bent head. A hand tucked close under a shawl. Kael never saw Oren alive.")}
	if not Director.look_at_landmark(layer, host, STATION, self, shot, Text.localize("Light on the water")): return
	var scene := layer.get_node_or_null("CinematicDirection")
	if scene == null: return
	high_light = true
	_refresh()
	scene.tree_exiting.connect(_leave_bank, CONNECT_ONE_SHOT)

func _leave_bank() -> void:
	high_light = false
	if is_instance_valid(material): _refresh()

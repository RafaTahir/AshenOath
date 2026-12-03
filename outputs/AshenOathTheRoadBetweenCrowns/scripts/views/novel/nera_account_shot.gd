extends RefCounted

const Woodwork = preload("res://scripts/builders/novel/tabletop.gd")
const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Grip = preload("res://scripts/views/novel/nera_holds_the_closed_account.gd")
const WRAP := Color("#ab8966")
const CORD := Color("#5d4637")

var account := ""
var speaker: Node3D
var hand: Grip
var still := false
var surface := Transform3D.IDENTITY

static func resolve(state: Node) -> Dictionary:
	if state.get_flag("novel_done_omitted_return", false) != true or state.get_flag("novel_kael_correction", "") == "declined": return {}
	if state.get_flag("novel_done_twenty_nine", false) != true: return {}
	var choice := str(state.get_flag("novel_nera_private_account", ""))
	if choice not in ["closed", "oral"]: return {}
	var arrangement := new()
	arrangement.account = choice
	var closed := choice == "closed"
	return {"shots":[{"site_arrangement":arrangement, "subject":"node:NerasClosedSleeve" if closed else "node:BlankLeaf",
		"framing":"insert", "seconds":4.8, "distance":0.95 if closed else 0.68, "target_height":0.10 if closed else 0.0,
		"caption":"Nera holds the sleeve by its folded edge. It stays closed." if closed else "The pen lies beside the blank leaf."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "hearthward" or str(site.get("interaction_id")) not in ["saga_nera", "saga_maren"] or not site.is_visible_in_tree(): return false
	if account == "oral":
		# The station builder fits this solid to the retained timber tabletop.
		# The rope fixture occupies the near edge; use the far right corner.
		var table := game.zone_root.get_node_or_null("LivingWork_nera_community/SupportedWorkTable") as MeshInstance3D
		if table == null or table.mesh == null or not table.is_visible_in_tree(): return false
		var solid := table.get_node_or_null("../TableSolid") as StaticBody3D
		if solid == null or solid.get_child_count() == 0: return false
		var collision := solid.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D: return false
		var size := (collision.shape as BoxShape3D).size
		surface = collision.global_transform.translated_local(size * Vector3(0.22, 0.5, -0.19))
		shot.axis = surface.basis * Vector3(0.46, 0.0, -1.0)
		return true

	# A saga conversation may have an interaction alias. Follow only its
	# own registered body, never a nearby resident or a replacement performer.
	speaker = site
	var body_id := int(game.player.read_presentation_tag(site, &"saga_actor_instance", 0))
	if body_id != 0:
		speaker = instance_from_id(body_id) as Node3D if is_instance_id_valid(body_id) else null
	if not is_instance_valid(speaker) or not game.zone_root.is_ancestor_of(speaker) or not speaker.is_visible_in_tree() or Presence.has_protected_owner(speaker): return false
	var driver := speaker.find_child("CharacterAnimationDriver", true, false)
	if driver == null or not driver.is_valid() or driver.dead or driver.story_dialogue_active or driver.has_active_action(): return false
	if driver.distance_suspended or not game.zone_root.is_ancestor_of(speaker): return false
	hand = Grip.fit(speaker,driver,get_instance_id())
	if hand == null: return false
	if not Presence.claim(speaker,"work",get_instance_id()):
		hand.retire()
		hand = null
		return false
	var settings: Node = game.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	shot.axis = hand.lens_axis()
	return true

func dress(root: Node3D) -> void:
	if account == "oral":
		var wood := Node3D.new()
		root.add_child(wood)
		wood.global_transform = surface
		var page := Paper.leaf(wood, Vector3(-0.025, 0.005, 0.0), -0.09)
		page.name = "BlankLeaf"
		var pen := Node3D.new()
		wood.add_child(pen)
		pen.position = Vector3(0.182, 0.005, 0.004)
		pen.rotation.y = 0.20
		var reed := CylinderMesh.new()
		reed.top_radius = 0.0045
		reed.bottom_radius = 0.003
		reed.height = 0.174
		reed.radial_segments = 8
		Woodwork.part(pen, reed, Vector3.ZERO, Color("#855e3e")).rotation.x = PI / 2.0
		var nib := CylinderMesh.new()
		nib.top_radius = 0.003
		nib.bottom_radius = 0.0005
		nib.height = 0.021
		nib.radial_segments = 6
		Woodwork.part(pen, nib, Vector3(0, -0.001, -0.097), Color("#383333")).rotation.x = PI / 2.0
		return

	root.tree_exiting.connect(_release, CONNECT_ONE_SHOT)
	var packet := Marker3D.new()
	packet.name = "NerasClosedSleeve"
	root.add_child(packet)
	hand.show_packet(root,packet,still)
	Woodwork.box(packet, Vector3.ZERO, Vector3(0.182, 0.218, 0.019), WRAP)
	Woodwork.box(packet, Vector3(0.0, 0.073, 0.011), Vector3(0.184, 0.065, 0.005), WRAP.lightened(0.13))
	Woodwork.box(packet, Vector3(0.016, 0.0, 0.0), Vector3(0.009, 0.220, 0.031), CORD)
	Woodwork.box(packet, Vector3(0.0, 0.043, 0.0), Vector3(0.186, 0.007, 0.030), CORD)

func _release() -> void:
	if is_instance_valid(hand): hand.retire()
	if is_instance_valid(speaker): Presence.release(speaker,"work",get_instance_id())

extends RefCounted

const CastProfile = preload("res://scripts/story_cast_profile.gd")
const ForgeHair = preload("res://scripts/views/tor_forge_hair.gd")
const HunterGear = preload("res://scripts/views/kael_hunter_cuff.gd")

static func attach(owner: Node3D, role: String, seed: String = "") -> void:
	var profile := CastProfile.get_profile(role, seed)
	# The optional visits retain older quest IDs. Their dialogue introduces the
	# same named people Kael met in Greyfen, including Mira at the Wychwood shelter.
	var wardrobe_role := role
	if role.begins_with("saga_") or role in ["vargan_patrol", "vargan_gate_guard", "vargan_servant", "witness_-7", "witness_-3", "witness_3"]:
		wardrobe_role = CastProfile.canonical_identity(role)
	match wardrobe_role:
		"player_kael":
			HunterGear.attach(owner)
			HunterGear.attach(owner, "res://assets/characters/kaels_road_sheath.res", &"KaelsRoadSheath")
			preload("res://scripts/views/kael_hunter_hair.gd").attach(owner)
			preload("res://scripts/views/kael_travel_cloak.gd").attach(owner)
			preload("res://scripts/views/kael_travel_pack.gd").attach(owner)
		"anwen", "anwen_campaign", "sister_anwen", "sister_anwen_human":
			preload("res://scripts/views/anwen_shawl_mend.gd").attach(owner)
			preload("res://scripts/views/anwen_keeper_groom.gd").attach(owner)
			preload("res://scripts/views/anwen_working_hands.gd").attach(owner)
		"tor", "blacksmith_tor", "blacksmith_tor_human", "tor_campaign":
			preload("res://scripts/views/tor_forge_apron.gd").attach(owner)
			preload("res://scripts/views/tor_silver_beard.gd").attach(owner)
			ForgeHair.attach(owner)
			ForgeHair.set_filings_visible(owner, role in ["blacksmith_tor", "blacksmith_tor_human"])
		"toma", "farmer_toma":
			preload("res://scripts/views/toma_field_complexion.gd").attach(owner)
			preload("res://scripts/views/toma_field_forelock.gd").attach(owner)
			preload("res://scripts/views/toma_field_forelock.gd").attach(owner, "res://assets/characters/tomas_field_trousers.res", &"TomasFieldTrousers")
		"senn", "captain_senn":
			preload("res://scripts/views/senn_cut_oath_ribbon.gd").attach(owner)
			preload("res://scripts/views/senn_mail_under_coat.gd").attach(owner)
			preload("res://scripts/views/senn_tower_eyes.gd").attach(owner)
			preload("res://scripts/views/senn_shaving_nick.gd").attach(owner)
		"edric", "lord_edric", "lord_edric_vargan", "edric_vargan", "edric_castle", "edric_campaign":
			preload("res://scripts/edric_court_coat.gd").attach(owner)
		"merrow", "steward_merrow", "vargan_steward":
			preload("res://scripts/views/merrow_counting_cuffs.gd").attach(owner)
			preload("res://scripts/views/merrows_worn_key.gd").attach(owner)
			preload("res://scripts/views/merrow_flour_boots.gd").attach(owner)
		"vale", "record_keeper_vale", "vargan_record_keeper":
			preload("res://scripts/views/vale_close_coils.gd").attach(owner)
			preload("res://scripts/views/vale_archive_ink.gd").attach(owner)
			preload("res://scripts/views/vale_torn_cuff.gd").attach(owner)
			preload("res://scripts/views/vales_reading_brow.gd").attach(owner)
			preload("res://scripts/views/vales_three_pens.gd").attach(owner)
		"elna", "widow_elna":
			preload("res://scripts/views/elna_linen_band.gd").attach(owner)
			preload("res://scripts/views/elna_worked_hands.gd").attach(owner)
			preload("res://scripts/views/elna_mended_sleeve.gd").attach(owner)
			preload("res://scripts/views/elna_dress_pockets.gd").attach(owner)
		"nera":
			preload("res://scripts/nera_crossing_scarf.gd").attach(owner)
			preload("res://scripts/views/neras_spare_line.gd").wear_mended_coat(owner)
			preload("res://scripts/views/nera_blue_belt_strip.gd").attach(owner)
			preload("res://scripts/views/nera_drawn_back_hair.gd").attach(owner)
			preload("res://scripts/views/nera_lower_lip_scar.gd").attach(owner)
		"nessa":
			preload("res://scripts/views/nessas_bakery_complexion.gd").attach(owner)
			preload("res://scripts/nessa_flour_canvas.gd").attach(owner)
			preload("res://scripts/views/nessa_oven_cuffs.gd").attach(owner)
			preload("res://scripts/views/nessas_baking_kerchief.gd").attach(owner)
		"rook", "rook_campaign", "rook_human", "rook_smuggler":
			preload("res://scripts/rook_cart_coat.gd").attach(owner)
			preload("res://scripts/views/rook_boot_repairs.gd").attach(owner)
		"mira", "mira_fen", "mira_campaign", "mira_human", "mira_herbalist":
			preload("res://scripts/mira_stillroom_apron.gd").attach(owner)
	if bool(owner.get_meta("character_authored_silhouette", false)):
		if not profile.is_empty():
			owner.set_meta("story_cast_identity", str(profile.id))
		return
	if profile.is_empty() or owner.find_child("StoryKeepsake", true, false) != null:
		return
	var skeleton: Skeleton3D
	for candidate in owner.find_children("*", "Skeleton3D", true, false):
		skeleton = candidate as Skeleton3D
		break
	if skeleton == null:
		return
	var index := -1
	for alias in ["pelvis", "Hips", "hips", "DEF-hips"]:
		index = skeleton.find_bone(alias)
		if index >= 0:
			break
	if index < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "StoryKeepsake"
	attachment.bone_idx = index
	attachment.bone_name = skeleton.get_bone_name(index)
	skeleton.add_child(attachment)
	var pivot := Node3D.new()
	pivot.position = Vector3(0.19, -0.06, 0.085)
	attachment.add_child(pivot)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(str(profile.accent))
	material.roughness = 0.91
	var token := str(profile.token)
	# Small, deliberate story objects follow the actual pelvis socket. They do
	# not alter anatomical silhouettes or require another skinned mesh/material.
	if token in ["broken_oath", "road_knot", "root"]:
		var ribbon := BoxMesh.new()
		ribbon.size = Vector3(0.044, 0.23 if token == "broken_oath" else 0.15, 0.018)
		_piece(pivot, ribbon, material, Vector3(0, -0.09, 0), Vector3(0, 0, 0.15))
		if token == "road_knot":
			_piece(pivot, ribbon, material, Vector3(0.026, -0.07, 0.02), Vector3(0, 0, -0.3))
	elif token in ["seal", "bell", "iron"]:
		var medal := CylinderMesh.new()
		medal.top_radius = 0.047
		medal.bottom_radius = 0.055 if token == "bell" else 0.047
		medal.height = 0.07 if token == "bell" else 0.018
		medal.radial_segments = 8
		_piece(pivot, medal, material, Vector3(0, -0.03, 0), Vector3(PI * 0.5, 0, 0))
	else:
		var packet := BoxMesh.new()
		packet.size = Vector3(0.11, 0.14, 0.033)
		_piece(pivot, packet, material, Vector3(0, -0.04, 0), Vector3(0, 0, -0.12))
	attachment.set_meta("story_owner", str(profile.id))
	attachment.set_meta("story_object", token)
	owner.set_meta("story_cast_identity", str(profile.id))

static func _piece(parent: Node3D, mesh: Mesh, material: Material, position: Vector3, rotation: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 14.0
	parent.add_child(instance)

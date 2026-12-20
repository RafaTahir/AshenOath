extends RefCounted
## Role-specific fitted garments. The calling wardrobe owns role remapping.
const ForgeHair = preload("res://scripts/views/tor_forge_hair.gd")
const HunterGear = preload("res://scripts/views/kael_hunter_cuff.gd")

static func dress(owner: Node3D, wardrobe_role: String, role: String) -> void:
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
		# Fit late-road and court pieces only when their wearers are dressed.
		"senn", "captain_senn":
			preload("res://scripts/views/senn_cut_oath_ribbon.gd").attach(owner)
			load("res://scripts/views/senn_mail_under_coat.gd").attach(owner)
			preload("res://scripts/views/senn_tower_eyes.gd").attach(owner)
			preload("res://scripts/views/senn_shaving_nick.gd").attach(owner)
		"edric", "lord_edric", "lord_edric_vargan", "edric_vargan", "edric_castle", "edric_campaign":
			load("res://scripts/edric_court_coat.gd").attach(owner)
		"merrow", "steward_merrow", "vargan_steward":
			load("res://scripts/views/merrow_counting_cuffs.gd").attach(owner)
			preload("res://scripts/views/merrows_worn_key.gd").attach(owner)
			load("res://scripts/views/merrow_flour_boots.gd").attach(owner)
		"vale", "record_keeper_vale", "vargan_record_keeper":
			load("res://scripts/views/vale_close_coils.gd").attach(owner)
			preload("res://scripts/views/vale_archive_ink.gd").attach(owner)
			preload("res://scripts/views/vale_torn_cuff.gd").attach(owner)
			load("res://scripts/views/vales_reading_brow.gd").attach(owner)
			load("res://scripts/views/vales_three_pens.gd").attach(owner)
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

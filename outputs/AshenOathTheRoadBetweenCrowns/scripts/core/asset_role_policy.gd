extends RefCounted

static func describe(acceptance: Dictionary, category: String) -> Dictionary:
	var required := category in ["characters", "enemies"]
	if acceptance.is_empty():
		return {
			"required": required,
			"known": false,
			"approved": false,
			"status": "unregistered" if required else "optional",
			"release_blocked": required,
			"fallback_mode": "diagnostic_only" if required else "none",
			"reason": "Required visual role has no runtime acceptance record." if required else "",
		}
	var inclusion_authorized := _has_spectral_inclusion(acceptance) or _has_design_pack_inclusion(acceptance)
	# Runtime inclusion and visual review are separate. The user explicitly
	# requested these registered derivatives in the game before visual sign-off.
	var approved := _explicit_true(acceptance.get("export_eligible", false)) and (_explicit_true(acceptance.get("approved", false)) or inclusion_authorized)
	return {
		"required": required,
		"known": true,
		"approved": approved,
		"inclusion_authorized": inclusion_authorized,
		"visual_reviewed": _explicit_true(acceptance.get("visual_reviewed", false)),
		"status": str(acceptance.get("status", "unknown")),
		"release_blocked": required and not approved,
		"fallback_mode": "none" if approved or not required else "diagnostic_only",
		"reason": str(acceptance.get("blocked_reason", "")),
	}

static func _has_spectral_inclusion(acceptance: Dictionary) -> bool:
	var model := str(acceptance.get("model", ""))
	return str(acceptance.get("source_pack", "")) == "ashenoath_spectral_bestiary" \
		and bool(acceptance.get("inclusion_authorized", false)) \
		and str(acceptance.get("authorization_kind", "")) == "user_requested_creation_and_in_game_application" \
		and model.begins_with("res://assets_external/") and model.contains("/spectral/") and model.ends_with(".gltf")

static func _has_design_pack_inclusion(acceptance: Dictionary) -> bool:
	var model := str(acceptance.get("model", ""))
	return str(acceptance.get("source_pack", "")) == "AshenOath_32_Asset_Design_Pack_v1" \
		and _explicit_true(acceptance.get("inclusion_authorized", false)) \
		and _explicit_true(acceptance.get("export_eligible", false)) \
		and typeof(acceptance.get("approved")) == TYPE_BOOL and typeof(acceptance.get("visual_reviewed")) == TYPE_BOOL \
		and str(acceptance.get("authorization_kind", "")) in ["user_requested_blender_cast_replacement", "user_requested_live_roster_release"] \
		and model.begins_with("res://assets_external/design_pack_v1/") and model.ends_with(".glb") \
		and not ".." in model.trim_prefix("res://").split("/") and not "." in model.trim_prefix("res://").split("/") \
		and not "" in model.trim_prefix("res://").split("/") and not model.contains("\\") and not model.trim_prefix("res://").contains(":")

static func _explicit_true(value: Variant) -> bool:
	return typeof(value) == TYPE_BOOL and value == true

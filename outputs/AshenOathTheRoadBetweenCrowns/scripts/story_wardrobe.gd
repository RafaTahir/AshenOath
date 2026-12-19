extends RefCounted

const CastProfile = preload("res://scripts/story_cast_profile.gd")
const Outfit = preload("res://scripts/views/story_outfit.gd")
const Keepsake = preload("res://scripts/views/story_keepsake.gd")

static func attach(owner: Node3D, role: String, seed: String = "") -> void:
	var profile := CastProfile.get_profile(role, seed)
	# The optional visits retain older quest IDs. Their dialogue introduces the
	# same named people Kael met in Greyfen, including Mira at the Wychwood shelter.
	var wardrobe_role := role
	if role.begins_with("saga_") or role in ["vargan_patrol", "vargan_gate_guard", "vargan_servant", "witness_-7", "witness_-3", "witness_3"]:
		wardrobe_role = CastProfile.canonical_identity(role)
	Outfit.dress(owner, wardrobe_role, role)
	if bool(owner.get_meta("character_authored_silhouette", false)):
		if not profile.is_empty():
			owner.set_meta("story_cast_identity", str(profile.id))
		return
	if profile.is_empty() or owner.find_child("StoryKeepsake", true, false) != null:
		return
	var attachment := Keepsake.mount(owner, profile)
	if attachment == null:
		return
	attachment.set_meta("story_owner", str(profile.id))
	attachment.set_meta("story_object", str(profile.token))
	owner.set_meta("story_cast_identity", str(profile.id))

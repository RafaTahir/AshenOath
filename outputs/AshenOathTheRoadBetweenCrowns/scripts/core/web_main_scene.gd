extends RefCounted
## Loaded after the Web entry has returned to the event loop.
## These scripts are already required by Game's preload tree. Resolve its
## most frequently shared types in one parser lifetime so unrelated branches
## don't each have to read and analyze their token streams again.
## Keep the group bounded. Staging every dependency raises peak memory.
const _SHARED := [
	preload("res://scripts/story_activity_director.gd"),
	preload("res://scripts/views/novel/novel_scenes.gd"),
	preload("res://scripts/story_route_catalog.gd"),
	preload("res://scripts/companion_controller.gd"),
	preload("res://scripts/greyfen_village_details.gd"),
	preload("res://scripts/views/novel/cinematic_direction.gd"),
	preload("res://scripts/views/novel/field_cast.gd"),
	preload("res://scripts/camera_controller.gd"),
	preload("res://scripts/character_animation_driver.gd"),
	preload("res://scripts/character_presentation.gd"),
	preload("res://scripts/saga_work_presentation.gd"),
	preload("res://scripts/greyfen_archery_range.gd"),
	preload("res://scripts/story_performance.gd"),
	preload("res://scripts/story_cast_profile.gd"),
	preload("res://scripts/combat_feedback.gd"),
	preload("res://scripts/builders/weathered_frame.gd"),
	preload("res://scripts/core/novel/novel_campaign.gd"),
	preload("res://scripts/builders/novel/tabletop.gd"),
	preload("res://scripts/saga_catalog.gd"),
	preload("res://scripts/world_sector_manifest.gd"),
	preload("res://scripts/campaign_story_overlay.gd"),
	preload("res://scripts/campaign_revision.gd"),
	preload("res://scripts/views/forest_finishes.gd"),
	preload("res://scripts/views/character_arm_ik.gd"),
	preload("res://scripts/held_prop_geometry.gd"),
	preload("res://scripts/hud_layout_policy.gd"),
	preload("res://scripts/prop_craft_geometry.gd"),
	preload("res://scripts/character_presence.gd"),
	preload("res://scripts/character_role_spec.gd"),
	preload("res://scripts/views/novel_rook_performance.gd"),
	preload("res://scripts/preparation_view_model.gd"),
	preload("res://scripts/core/novel/road_account.gd"),
]
const Entry = preload("res://scripts/game.gd")

static func enter(tree: SceneTree) -> Error:
	# The packed scene and its node lifecycle remain the only way into play.
	var root_script: Script = Entry
	if not root_script.can_instantiate():
		return ERR_CANT_CREATE
	return tree.change_scene_to_file("res://scenes/main.tscn")

extends MeshInstance3D

const ART := "res://assets/characters/wychwood_raider_shadowed_cheek.res"
var wearer: CharacterBody3D
var preferences: Node
var clock := 0.
var held := -1.

static func install(gear: MeshInstance3D, rig: Skeleton3D, enemy: CharacterBody3D, settings: Node) -> void:
	if not ResourceLoader.exists(ART,"ArrayMesh"): return
	var flesh := load(ART) as ArrayMesh
	if flesh == null or flesh.get_blend_shape_count() != 1: return
	var fold := new()
	fold.name = "UnderTheBrokenBoard"
	fold.mesh = flesh
	fold.skin = gear.skin
	fold.layers = gear.layers
	fold.lod_bias = gear.lod_bias
	fold.cast_shadow = gear.cast_shadow
	fold.visibility_range_end = 12.
	fold.custom_aabb = gear.custom_aabb
	fold.wearer = enemy
	fold.preferences = settings
	gear.add_child(fold)
	fold.skeleton = fold.get_path_to(rig)

func _process(delta: float) -> void:
	if not is_instance_valid(wearer) or wearer.dead:
		set_process(false)
		return
	if not wearer.encounter_active or not is_visible_in_tree() or not is_instance_valid(wearer.player): return
	if wearer.player.global_position.distance_squared_to(wearer.global_position) > 144.: return
	# Only this strip of skin catches the light when something shifts behind
	# the wood. Leave the shield, head, teeth and existing eye motion alone.
	var still: bool = is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))
	var amount := .51
	if not still:
		clock = fmod(clock + maxf(0.,delta),3.55)
		amount = smoothstep(.28,1.36,clock) * (1.-smoothstep(1.58,2.97,clock))
	if absf(held-amount) < .002: return
	held = amount
	set_blend_shape_value(0, amount)

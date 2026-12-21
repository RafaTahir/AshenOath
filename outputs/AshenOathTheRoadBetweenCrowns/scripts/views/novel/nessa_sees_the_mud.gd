extends RefCounted

const Boot = preload("res://scripts/views/kaels_bakery_boot.gd")
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const Presence = preload("res://scripts/character_presence.gd")
const ACTION := preload("res://scripts/models/novel_dialogue_page.gd").MUDDY_BOOT_ACTION
const LABEL := "Look down at your boots"

var baker: Node3D
var boot: Node
var heel: Marker3D
var impression: Marker3D
var still := false
var face: Node
var attention := {}
var watched := Vector3.ZERO

static func at_kitchen(game: Node, nessa: Node3D) -> bool:
	return Boot.kitchen_for(game, nessa) != null

static func look(layer: Node, game: Node, nessa: Node3D) -> void:
	if not is_instance_valid(layer) or not layer.pending.is_empty() or not at_kitchen(game, nessa): return
	var visit := new()
	var first := {"site_arrangement":visit, "subject":"node:MudAtTheHeel", "framing":"insert",
		"include_player":true, "target_height":0.0, "distance":.66, "elevation_degrees":25.0, "seconds":2.6,
		"caption":"A ridge of road mud clings to Kael’s heel."}
	if not Direction.play_arrangement(layer, game, ACTION, nessa, first, "At Nessa’s kitchen"):
		visit.finish()
		game.hud.toast("Nessa glances at your boots. “Wipe them on the way out as well.”")

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if not at_kitchen(game, site): return false
	baker = site
	boot = Boot.begin(game, site)
	if not is_instance_valid(boot): return false
	heel = boot.marker(&"Heel")
	impression = boot.marker(&"Print")
	if not is_instance_valid(heel): return false
	var preferences: Node = game.input_router.settings_manager
	still = is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion",false))
	var outward := heel.global_basis.z.slide(Vector3.UP).normalized()
	if not outward.is_zero_approx(): shot.axis = outward
	if is_instance_valid(impression):
		var separation := heel.global_position.distance_to(impression.global_position)
		shot.distance = maxf(.66, .45 + 2.25 * separation)
		shot.caption = "A little mud has scraped off Kael’s heel. A dark streak runs back from the boot."
	if still:
		shot.caption += " Nessa looks down. “Wipe them on the way out as well.”"
	return true

func followup_shots() -> Array:
	if still: return []
	var driver := baker.find_child("CharacterAnimationDriver",true,false)
	if not is_instance_valid(driver) or not driver.is_valid(): return []
	var forward: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var reaction := NessaLooksDown.new()
	reaction.baker = baker
	return [{"site_arrangement":reaction, "subject":"node:NessaAtThePot", "framing":"reaction", "include_player":false,
		"target_height":0.0, "distance":1.25, "axis":forward + forward.cross(Vector3.UP)*.30, "seconds":2.7,
		"caption":"“Wipe them on the way out as well.”"}]

func dress(stage: Node3D) -> void:
	stage.get_parent().tree_exiting.connect(finish, CONNECT_ONE_SHOT)
	var aim := Marker3D.new()
	aim.name = "MudAtTheHeel"
	stage.add_child(aim)
	aim.global_position = heel.global_position
	if is_instance_valid(impression): aim.global_position = aim.global_position.lerp(impression.global_position,.44)
	if still or Presence.has_protected_owner(baker): return
	face = baker.find_child("CharacterFaceDriver",true,false)
	if not is_instance_valid(face) or not face.valid or face.terminal_dead or face.attention_mode not in ["auto","neutral"]: return
	attention = face.capture_attention()
	watched = impression.global_position if is_instance_valid(impression) else heel.global_position
	face.set_focus_point(watched)

func finish() -> void:
	if is_instance_valid(face) and not attention.is_empty() and face.attention_mode == "point" and face.focus_point.is_equal_approx(watched):
		face.restore_attention(attention)
	attention.clear()
	if is_instance_valid(boot): boot.retire()
	boot = null

class NessaLooksDown extends RefCounted:
	var baker: Node3D

	func dress(stage: Node3D) -> void:
		if not is_instance_valid(baker): return
		var aim := Marker3D.new()
		aim.name = "NessaAtThePot"
		stage.add_child(aim)
		aim.global_position = baker.global_position + Vector3.UP*(Presence.eye_height(baker) - .10)

extends Node3D

const SCENE := "res://assets/narrative_props/greyfen/elna_beside_harls_grave.tscn"
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")

@onready var widow: MeshInstance3D = $Elna
@onready var leaf: MeshInstance3D = $FallenLeaf
var lift := -1
var set_aside := -1
var resting: Vector3
var lifted: Vector3
var aside: Vector3

static func remember(layer: Node, game: Node, memorial: MeshInstance3D) -> bool:
	if not ResourceLoader.exists(SCENE,"PackedScene"): return false
	var cast := load(SCENE) as PackedScene
	if cast == null: return false
	var visit := GraveVisit.new()
	visit.scene = cast
	var shot := {"site_arrangement":visit, "subject":"node:ElnaBesideTheLaces", "framing":"reaction",
		"target_height":0., "axis":Vector3(.51,0.,1.), "elevation_degrees":14.,
		"distance":1.65, "seconds":3.8, "include_player":false,
		"caption":"The laces are pale where they rubbed through the eyelets. Kael remembers Elna here, telling him how Harl used to warm her shoes."}
	return Direction.play_arrangement(layer,game,"elna_beside_harls_grave",memorial,shot,"Harl’s boot laces")

class GraveVisit extends RefCounted:
	var scene: PackedScene
	var reduced := false
	var close := false

	func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
		var plot := site as MeshInstance3D
		if plot == null or plot.mesh == null or not plot.mesh.has_meta("herbs") or game.current_zone_id != "greyfen": return false
		reduced = is_instance_valid(game.settings) and bool(game.settings.settings.get("reduced_motion", false))
		if reduced:
			shot.caption = "Kael remembers Elna kneeling by Harl’s laces. She moves a fallen leaf from the herbs as she tells him how Harl used to warm her shoes."
		return true

	func followup_shots() -> Array:
		if reduced: return []
		var hand := GraveVisit.new()
		hand.scene = scene
		hand.close = true
		return [{"site_arrangement":hand, "subject":"node:LeafAmongTheHerbs", "framing":"insert", "target_height":0.,
			"axis":Vector3(.23,0.,1.), "elevation_degrees":32., "distance":.55, "include_player":false,
			"seconds":4.2, "caption":"She lifts a fallen leaf out of the winter herbs. “That’s what I remember first.”"}]

	func dress(stage: Node3D) -> void:
		var figure := scene.instantiate() as Node3D
		stage.add_child(figure)
		figure.call("at_the_stone", close, reduced)

func at_the_stone(close: bool, reduced: bool) -> void:
	lift = widow.find_blend_shape_by_name("LiftLeaf")
	set_aside = widow.find_blend_shape_by_name("SetAside")
	resting = widow.mesh.get_meta("stem_rest")
	lifted = widow.mesh.get_meta("stem_lifted")
	aside = widow.mesh.get_meta("stem_set")
	var eyes: Vector3 = widow.mesh.get_meta("eyes_rest")
	$ElnaBesideTheLaces.position = eyes.lerp(Vector3(.018,.075,.416), .50)
	$LeafAmongTheHerbs.position = resting.lerp(aside,.40).lerp(lifted,.27) + Vector3(.034,0.,0.)
	_pose(1. if reduced else 0., 0.)
	if reduced or not close: return
	var move := create_tween()
	move.tween_interval(.32)
	move.tween_method(_pick_up,0.,1.,.87).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_interval(.31)
	move.tween_method(_set_down,0.,1.,1.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _pick_up(t: float) -> void:
	_pose(t,0.)

func _set_down(t: float) -> void:
	_pose(1.-t,t)

func _pose(raised: float, lowered: float) -> void:
	if lift >= 0: widow.set_blend_shape_value(lift,raised)
	if set_aside >= 0: widow.set_blend_shape_value(set_aside,lowered)
	leaf.position = resting + raised*(lifted-resting) + lowered*(aside-resting)

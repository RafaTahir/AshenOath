extends RefCounted

const Steward = preload("res://scripts/core/novel/vargan_steward_visit.gd")
const Ink = preload("res://scripts/builders/novel/inspection_warrant_copy.gd")
const ReadingHand = preload("res://scripts/views/novel/held_reading_hand.gd")
const RECORD := "novel:warrant_counterpart"

var pose: ReadingHand

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_done_counterpart", false) != true or not state.has_evidence(RECORD): return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:ExpectedPersons", "framing":"insert",
		"include_player":true, "target_height":0.0, "elevation_degrees":46.0, "seconds":4.6,
		"caption":"Time and place are entered on Merrow’s folded copy. The space for expected persons is blank."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id not in [Steward.APPROACH, Steward.COURT] or Steward.local_speaker(game.zone_root) != site: return false
	pose = ReadingHand.new()
	if not pose.fit_player(game.player):
		pose.free()
		return false
	shot.axis = pose.lens
	var viewport := game.get_viewport().get_visible_rect().size
	var aspect := maxf(0.1, viewport.x / maxf(1.0, viewport.y))
	shot.distance = maxf(0.47, 0.18 / (tan(deg_to_rad(18.5)) * aspect * clampf(1.0 / aspect, 1.0, 1.7)))
	return true

func dress(stage: Node3D) -> void:
	var sheet := Node3D.new()
	sheet.name = "MerrowsRetainedCopy"
	stage.add_child(sheet)
	sheet.global_transform = pose.sheet_frame
	Ink.dress(sheet)
	var target := Marker3D.new()
	target.name = "ExpectedPersons"
	sheet.add_child(target)
	target.position = Vector3(0.0, 0.003, 0.008)
	pose.name = "KaelsWarrantHand"
	pose.mount(stage)

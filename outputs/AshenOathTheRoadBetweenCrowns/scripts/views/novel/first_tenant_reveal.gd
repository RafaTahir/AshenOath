extends RefCounted

const Box = preload("res://scripts/builders/novel/first_tenant_box.gd")
const Tenant = preload("res://scripts/views/novel/first_tenant_resident.gd")

var resident: Tenant


static func passage(state: Node) -> Dictionary:
	if not Tenant.earned(state): return {}
	return {"shots":[{
		"site_arrangement":new(), "framing":"insert", "subject":"part:" + Tenant.FOCUS_PATH,
		"seconds":4.3, "distance":1.24, "target_height":0.0, "include_player":false,
		"caption":"The creature keeps the corner."
	}]}


func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "hearthward" or site.get("interaction_id") != Tenant.STATION: return false
	resident = site.get_node_or_null(Tenant.RESIDENT_PATH) as Tenant
	if resident == null or not is_instance_valid(resident.body) or not resident.body.is_visible_in_tree(): return false
	shot.axis = resident.get_parent_node_3d().global_basis * Tenant.CAMERA_SIDE
	return true


func dress(stage: Node3D) -> void:
	# Borrow the resident's pose and the actual wool for the first reveal.
	# Skip, a completed shot and a sector interruption all give them back.
	resident.reveal()
	stage.tree_exiting.connect(resident.settle, CONNECT_ONE_SHOT)
	if resident.reduced: return
	var moment := Reveal.new()
	moment.resident = resident
	stage.add_child(moment)


class Reveal extends Node:
	var resident: Tenant
	var elapsed := 0.0
	var stirring := false

	func _process(delta: float) -> void:
		if not is_instance_valid(resident) or not resident.revealing or resident.reduced or not is_instance_valid(resident.body):
			set_process(false)
			return
		var step := minf(delta, maxf(0.0, 2.5 - elapsed))
		elapsed += step
		Box.draw_clear(resident.wool, smoothstep(0.0, 1.45, elapsed))
		if not stirring and elapsed >= 0.60:
			stirring = true
			resident.animator.play(resident.investigate_clip, 0.48)
		resident.animator.advance(step * (0.45 if stirring else 0.8))
		if elapsed >= 2.5: set_process(false)

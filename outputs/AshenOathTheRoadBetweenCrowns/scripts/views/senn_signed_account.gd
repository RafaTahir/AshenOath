extends Node3D

const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const QUEST := "main_soldier_without_banner"
const CHOICE := "senn_choice"
const TABLE := ^"BatchedPropCollisions/CampTableCollision"
const OUTCOMES := ["testimony", "exile", "punished"]

static func _recorded_fate(state: Node, quests: Node) -> String:
	var recovered: Variant = state.get_flag("senn_account_recovered", false)
	if recovered is not bool or not recovered or not quests.is_objective_done(QUEST, CHOICE):
		return ""
	var fate := str(state.get_flag("senn_fate", ""))
	return fate if fate in OUTCOMES else ""

## The fitted Table_Large shares its extents with the command table's box.
## Keep the single leaf on that table, independent of the captain's residency.
static func project(zone: Node3D, state: Node, quests: Node) -> Node3D:
	var table := zone.get_node_or_null(TABLE) as CollisionShape3D
	if not is_instance_valid(table) or table.shape is not BoxShape3D: return null
	var fate := _recorded_fate(state, quests)
	var account := table.get_node_or_null("SennSignedAccount") as Node3D
	if fate.is_empty():
		if account != null:
			table.remove_child(account)
			account.queue_free()
		return null
	if account != null: return account
	var extent := (table.shape as BoxShape3D).size * 0.5
	account = new()
	account.name = "SennSignedAccount"
	table.add_child(account)
	account.position = Vector3(-0.08 * extent.x, extent.y + 0.006, 0.45 * extent.z)
	var sheet := Paper.leaf(account, Vector3.ZERO, -0.06)
	sheet.name = "Confession"
	sheet.scale = Vector3.ONE * 1.24
	var admission := Paper.inscribe(sheet, "Halvern refused to\nclose the retreat.", Paper.IRON_GALL)
	admission.pixel_size = 0.00053
	admission.position.z = -0.054
	var last_line := Paper.inscribe(sheet, "I closed it after him.", Paper.IRON_GALL)
	last_line.name = "Admission"
	last_line.pixel_size = 0.00063
	last_line.position.z = 0.011
	var signature := Paper.inscribe(sheet, "Senn", Paper.IRON_GALL)
	signature.name = "Signature"
	signature.position += Vector3(0.075, 0.0003, 0.079)
	signature.rotation.y = -0.07
	# The camera can include the empty end of the table without placing an actor there.
	var edge := Marker3D.new()
	edge.name = "VacatedEdge"
	account.add_child(edge)
	edge.position = Vector3(-0.19, 0.01, 0.08)
	return account

## Called once from the accepted local dialogue. Restoring the zone only calls project().
static func present(game: Node, speaker: Node3D, action: Dictionary) -> void:
	if action.get("type") != "story_choice" or action.get("quest") != QUEST or action.get("objective") != CHOICE: return
	if not is_instance_valid(game.zone_root) or str(game.current_zone_id) != "bandit_road": return
	if not game.zone_root.is_ancestor_of(speaker) or speaker.get("interaction_id") != "captain_senn": return
	var fate := _recorded_fate(game.story_state, game.quests)
	if fate.is_empty() or action.get("sets_flags", {}).get("senn_fate") != fate: return
	var account := project(game.zone_root, game.story_state, game.quests)
	if account != null and account.global_position.distance_squared_to(speaker.global_position) < 16.0:
		# Let the ordinary transaction publish its decision receipt before taking the view.
		_frame.call_deferred(game, account, fate)

static func _frame(game: Node, account: Node3D, fate: String) -> void:
	if not is_instance_valid(account) or not account.is_inside_tree() or not is_instance_valid(game) or not game.game_started or game.resource_shutdown_prepared: return
	if not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(account): return
	if _recorded_fate(game.story_state, game.quests) != fate or game.hud._gameplay_surface_blocked(): return
	if not is_instance_valid(game.player) or account.global_position.distance_squared_to(game.player.global_position) > 36.0: return
	var target: Node3D
	var shot := {"subject":"site", "framing":"insert", "target_height":0.0, "seconds":3.5}
	match fate:
		"testimony":
			target = account.get_node("Confession/Signature")
			shot.axis = Vector3(0.18, 0, 1)
			shot.distance = 0.69
			shot.opening_fov_offset = 2.5
			shot.caption = "Senn signs his own account. He agrees to speak while he remains in custody."
		"exile":
			target = account.get_node("VacatedEdge")
			shot.axis = Vector3(0.37, 0, 1)
			shot.distance = 1.10
			shot.caption = "Senn leaves the signed confession on the table. He goes without offering an oath."
		"punished":
			target = account.get_node("Confession/Admission")
			shot.axis = Vector3(0.05, 0, 1)
			shot.distance = 0.63
			shot.caption = "“I closed it after him.” Senn’s name is still legible beneath the words."
		_:
			return
	Director.look_at_landmark(account, game, "senn_account_" + fate, target, shot, "Senn’s signed account")

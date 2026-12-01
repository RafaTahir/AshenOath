extends Node
## The scene owner revalidates the station before every commit.
const Contact = preload("res://scripts/core/novel/field_contact.gd")
const Controls = preload("res://scripts/views/novel/field_work_controls.gd")
const Shot = preload("res://scripts/views/novel/cinematic_shot.gd")
var layer: Node
var site: Node3D
var piece: Node3D
var rest := Transform3D.IDENTITY
var model: Contact
var controls: Controls
var closing := false
var frame_owner: Node
var mode := ""

func begin(owner_layer: Node, area: Node3D, beat: Dictionary) -> void:
	layer = owner_layer
	site = area
	mode = str(beat.get("object",""))
	model = Contact.new(beat.work_steps)
	piece = area.get_node_or_null("Workpiece")
	if piece != null: rest = piece.transform
	controls = Controls.new()
	add_child(controls)
	controls.command.connect(_command)
	controls.open(layer.game)
	frame_owner = layer.game.camera_rig
	if is_instance_valid(frame_owner):
		frame_owner.begin_story_frame("field_work")
		Shot.new().compose(layer.game, site, site, {"subject":"site","framing":"pair","include_player":true},true)
	_describe()

func _describe(extra: String = "") -> void:
	var row: Dictionary = model.steps[model.step]
	var cue: String = row.cue
	if model.contact != 0: cue = row.ready if model.supported() else row.warning
	controls.show_step(cue if extra.is_empty() else extra + "  " + cue, row.left, row.right, row.use)

func _command(action: String) -> void:
	if closing: return
	if action == "cancel" or not layer.work_is_current(site):
		layer.cancel()
		return
	var manager: Node = layer.game.input_router.settings_manager
	var assist := manager != null and bool(manager.settings.get("assisted_work", false))
	if action == "use":
		if not model.confirm(assist):
			_pose()
			_describe("Find your grip." if model.contact == 0 else "")
			return
	else:
		model.choose(-1 if action == "left" else 1)
	_pose()
	if model.complete:
		layer._finish()
	else:
		_describe()

func _pose() -> void:
	var progress := model.progress()
	var beat: Dictionary = layer.turns[layer.pending.key].beat
	layer.elapsed = progress * float(beat.get("seconds",1.0))
	if is_instance_valid(piece) and piece.is_visible_in_tree():
		piece.transform = rest
		var side := float(model.contact)
		match mode:
			"door":
				piece.rotation.y += side * 0.32
				piece.rotation.z += (1.0 - progress) * 0.11
			"load", "ledger":
				piece.position.x += side * 0.63
			_:
				piece.rotation.z += side * 0.12
	var field := layer.get_node_or_null("FieldPerformances")
	if field != null and is_instance_valid(field.ground):
		field.ground.set_work(progress)
		if layer.pending.key == "tor_wrist" and layer.pending.index == 0 and model.step >= 1:
			var grip := field.ground.get_node_or_null("Actors/saga_nera/RightHand") as Marker3D
			if grip != null:
				grip.global_position = layer.game.player.to_global(Vector3(0.10,1.20,0.18))
	var player: Node = layer.game.player
	var aim := site.global_position + Vector3(float(model.contact) * 0.65,0,0) - Vector3(player.global_position)
	if Vector2(aim.x,aim.z).length_squared() > 0.01: player.rotation.y = atan2(-aim.x,-aim.z)
	if player.animation_driver != null: player.animation_driver.trigger_action("story_offer",1.0,0.12,false,0.65)

func close() -> void:
	if closing: return
	closing = true
	if is_instance_valid(piece): piece.transform = rest
	if is_instance_valid(controls): controls.close()
	if is_instance_valid(frame_owner) and frame_owner._dialogue_frame_key == "field_work": frame_owner.release_dialogue_frame()
	queue_free()

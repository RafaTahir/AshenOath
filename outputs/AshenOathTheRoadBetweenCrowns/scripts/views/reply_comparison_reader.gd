extends "res://scripts/views/conversation_readback.gd"

static func row(action: Dictionary, model: Dictionary, disabled: bool) -> Dictionary:
	var label := str(action.get("label", model.get("label", "This reply"))).strip_edges()
	var commitment := str(model.get("commitment", "")).strip_edges()
	var preview := str(action.get("preview", action.get("consequence_preview", ""))).strip_edges()
	if commitment.is_empty() or commitment == label:
		commitment = preview
	var reason := str(model.get("reason", "")).strip_edges()
	if not bool(action.get("available", true)):
		var action_reason := str(action.get("unavailable_reason", "")).strip_edges()
		if not action_reason.is_empty(): reason = action_reason
	return {"label": label, "commitment": commitment, "cost": str(model.get("cost", action.get("cost", ""))).strip_edges(),
		"unavailable": disabled, "reason": reason}

func configure(rows: Array[Dictionary], scroll: ScrollContainer, back: Button, speaker: String = "", question: String = "") -> void:
	name = "ReplyComparisonReader"
	bind_reader(scroll, back, "reply_comparison_text", "Compare replies")
	var has_text := not question.strip_edges().is_empty()
	if has_text:
		if not speaker.is_empty():
			_bold(speaker)
			add_text("\n")
		add_text(question)
	for unavailable: bool in [false, true]:
		var group_started := false
		for reply in rows:
			if bool(reply.unavailable) != unavailable: continue
			if not group_started:
				if has_text: add_text("\n\n")
				_bold("Unavailable replies" if unavailable else "Available replies")
				group_started = true
				has_text = true
			add_text("\n\n")
			_bold(reply.label)
			var commitment := str(reply.commitment)
			var cost := str(reply.cost)
			if not commitment.is_empty() and commitment != str(reply.label):
				add_text("\n" + commitment)
			if not cost.is_empty() and not commitment.ends_with(cost):
				add_text("\nCost · " + cost)
			if unavailable:
				add_text("\n" + (str(reply.reason) if not str(reply.reason).is_empty() else "This reply is unavailable here."))

extends RefCounted

static func incoming_strike(player: CharacterBody3D, router: Node, learned_block: bool) -> String:
	if not is_instance_valid(player) or not player.can_control or player.transition_locked or player.dodge_time > 0.0: return ""
	var stamina: float = player.stamina_component.stamina
	if player.is_blade_ready() and not player.field_tool_aiming:
		var guard := _bound_control(router, "block")
		# Ask the same damage rule used at contact whether this defense can be paid for.
		var parry: bool = learned_block and not bool(guard.get("active", false))
		var response: Dictionary = player.combat_model.damage_resolution(0.0, 0.0, player.get_parry_window_duration() if parry else 0.0, true, stamina, player.difficulty_profile, player._entitlement_value("saga_guard_multiplier", 1.0))
		if not guard.is_empty() and response.kind in ["blocked", "parried"]:
			if guard.active:
				return "Keep this strike blocked. Lower your guard between strikes, then raise it as the next one lands to parry." if learned_block else "Keep your guard up through the strike."
			if response.kind == "parried": return "%s as the strike lands to parry." % guard.instruction
			return "%s through the strike." % guard.instruction
	if not player.beam_charging and stamina >= player.get_dodge_stamina_cost():
		var dodge := _bound_control(router, "dodge")
		if not dodge.is_empty(): return "Move sideways. %s as it lunges." % dodge.instruction
	if player.beam_cast_state != "" or player.attack_anim_time > 0.0: return ""
	return "Step sideways out of its path."

static func _bound_control(router: Node, action: String) -> Dictionary:
	if router == null: return {}
	if router.active_device == "touch" or router.get_action_bindings(action).any(router._event_matches_active_device):
		return router.describe_action(action)
	return {}

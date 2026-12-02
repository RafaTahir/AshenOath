extends RefCounted

const LEDGER := "greyfen_relief_board"
const WEST := "relief_house_west"
const EAST := "relief_house_east"

static func describe(state) -> Dictionary:
	var complete: bool = state != null and bool(state.get_flag("relief_deliveries_completed", false))
	var west: bool = complete or (state != null and bool(state.get_flag("relief_west_delivered", false)))
	var east: bool = complete or (state != null and bool(state.get_flag("relief_east_delivered", false)))
	var delivered := int(west) + int(east)
	var carried := 0
	if state != null and bool(state.get_flag("relief_shares_carried", false)):
		carried = 2 - delivered
	var supplied: bool = state != null and (bool(state.get_flag("cart_helped", false)) or str(state.get_flag("mill_operation", "")) != "")
	var can_collect := supplied and delivered < 2 and carried == 0
	var report_pending: bool = complete and bool(state.get_flag("relief_kitchen_report_pending", false)) and not bool(state.get_flag("relief_kitchen_reported", false))
	var targets: Array[String] = []
	var title := "Greyfen household shares"
	var next_action := "Help Rook bring in the flour or settle the mill’s food supply."
	var summary := "The kitchen needs flour. " + next_action
	var ledger_prompt := "Read the kitchen and relief ledger"
	if delivered == 2:
		title = "Both shares delivered"
		next_action = "Read the completed ledger at Greyfen’s common kitchen."
		summary = "The west and east households have their shares."
		ledger_prompt = "Read the completed relief ledger"
		if report_pending:
			title = "Return the empty baskets to the kitchen"
			next_action = "Bring the empty baskets back to the common kitchen by the well when you wish."
			summary += " " + next_action
			ledger_prompt = "Return the empty baskets to the common kitchen"
	elif carried > 0:
		if not west:
			targets.append(WEST)
		if not east:
			targets.append(EAST)
		if carried == 2:
			title = "2 shares in hand · west and east doors"
			next_action = "Leave one share at each linen basket. The west door is by the well and the east door is near Tor’s forge."
			summary = "Two shares in hand. " + next_action
			ledger_prompt = "Check the route for your two household shares"
		elif west:
			title = "1 share in hand · east door by the forge"
			next_action = "Take the remaining share to the east doorstep near Tor’s forge."
			summary = "West share delivered. " + next_action
			ledger_prompt = "Check the route to the east doorstep"
		else:
			title = "1 share in hand · west door by the well"
			next_action = "Take the remaining share to the west doorstep by the well."
			summary = "East share delivered. " + next_action
			ledger_prompt = "Check the route to the west doorstep"
	elif can_collect:
		var share := "the east share" if west else ("the west share" if east else "both household shares")
		next_action = "Collect %s from the common kitchen by the well." % share
		summary = ("West share delivered. " if west else ("East share delivered. " if east else "")) + next_action
		ledger_prompt = "Take %s from the kitchen ledger" % share
	return {"known": delivered > 0 or carried > 0, "carried": carried, "delivered": delivered,
		"west_delivered": west, "east_delivered": east, "completed": complete, "report_pending": report_pending,
		"can_collect": can_collect, "target_ids": targets, "title": title, "next_action": next_action,
		"summary": summary, "ledger_prompt": ledger_prompt}

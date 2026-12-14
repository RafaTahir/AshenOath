extends RefCounted

# Voluntary work uses its own record. It cannot set quest evidence, name a
# witness or substitute for a campaign decision.
const SITES := {
	"wychwood": ["The second bucket", "At the open shed west of the cart tracks", "Test the water gauge"],
	"old_mill": ["A sack for the next shift", "Under the lean-to south of the mill, west of the ramp", "Balance the shift tally"],
	"marsh_crossing": ["Before the fog comes in", "At the south end of the crossing, on the west bank", "Set the signal shutters"],
	"record_hall": ["The space for a name", "At the east writing slope, near the sealed ledger", "Sort the witness slips"],
	"hearthward": ["A bed by the door", "Under the refuge roof, east of the bunks", "Set out the night linen"]
}

static func key(zone: String) -> String:
	return "road_shift_" + zone

static func record(flags: Dictionary, zone: String) -> Dictionary:
	var saved: Variant = flags.get(key(zone), {})
	return saved if saved is Dictionary else {}

static func route(flags: Dictionary, zone: String) -> String:
	var started := str(record(flags, zone).get("route",""))
	if not started.is_empty(): return started
	match zone:
		"wychwood":
			var water := str(flags.get("saga_wyc_q05_outcome",""))
			return water if water in ["natural_run","side_channel"] else ""
		"old_mill":
			var fate := str(flags.get("mill_fate",""))
			return fate if fate in ["burned","exposed","preserved"] else ""
		"record_hall":
			for flag: String in ["taken_openly","hidden","left_copied"]:
				if flags.get("vargan_ledger_"+flag,false): return flag
			if flags.get("command_proof_recovered",false): return "proof"
			return ""
	return zone

static func invitation(zone: String) -> String:
	match zone:
		"wychwood": return "The gauge has two scales. Follow Where the Water Runs at the woodworkers’ camp first. Their choice decides which scale to use."
		"old_mill": return "An empty tally waits for the miller’s account. Settle the fate of the mill before dividing the grain."
		"record_hall": return "A stack of blank slips. Return once you have evidence of the command or have settled the ledger. You owe the clerk no names."
	return ""

# The alternatives are operations on the objects at the station. Each wrong
# move explains its cost and leaves the last valid arrangement in place.
static func job(zone: String, path: String) -> Array:
	if path.is_empty(): return []
	match zone:
		"wychwood":
			if path == "side_channel":
				return [
					["The side cut feeds a settling pot. The first bucket carries bark. The second runs clear. Which goes to the sawyers?", "The first", "The second", 1, "The bark would clog the cloth. Let that bucket settle."],
					["One peg holds the screen. Lift it and both buckets fill at once. The sawyers need the next one clear too.", "Leave the peg in", "Pull the peg", 0, "Without a screen the cut fills faster than it clears."],
					"The second bucket goes to the sawyers. A strip of blue cloth marks the screen peg for the next shift."]
			return [
				["The stream runs free again. A line on the gauge marks the last flood. The new pot stand sits above it. Where should the spare bucket go?", "On the high stand", "On the gravel bar", 0, "The bar is under water at the flood mark."],
				["The rope reaches the bank but trails across the open run. A fork in the alder is just within reach.", "Stretch it across", "Coil it in the fork", 1, "A line across the run catches branches and dams it again."],
				"Both buckets stand dry above the flood mark. The alder holds the rope clear of the run."]
		"old_mill":
			var account: String = {"preserved":"The stones will turn again. Keep seed for the next grinding.","burned":"The mill is lost. The next shift has to eat on the road.","exposed":"The false measure is on record. Use the common weight."}[path]
			return [
				[account+" Nine scoops remain. Two crews need three each. How much can you tie back?", "Two scoops", "Three scoops", 1, "Two would leave a loose scoop with no mark against it."],
				["Two loads weigh three scoops each. The first carrier has an empty pannier weighing one. The second has a heavier pannier weighing three. Move one scoop to balance them.", "Heavy to light", "Light to heavy", 0, "Count the baskets too. The loads began at four and six."],
				account+" Both carriers leave with five measures on their backs. Three scoops stay under the seal."]
		"marsh_crossing":
			return [
				["The keeper’s marks read short, long, short for safe footing. Fog hides the far post. Set the first shutter.", "A long flash", "A short flash", 1, "A long opening warns the ferryman to hold."],
				["One short flash is showing. The ferryman waits for the middle of the call.", "Hold it open", "Flick it shut", 0, "Two short flashes ask for a rope."],
				["Finish the safe-footing call. The first and last lights must match.", "One short flash", "One long flash", 0, "A long last light sends the boat back."],
				"Short, long, short. Three shutters stand ready to pass the call down the causeway."]
		"record_hall":
			var proof: String = {"hidden":"The ledger is hidden. Its hiding place stays off the slip.","left_copied":"The original stayed behind. Your copy bears no seal.","taken_openly":"The ledger left in plain sight. Its seal says nothing about the witnesses.","proof":"You have proof of the order. The witness has given no leave to publish a name."}[path]
			return [
				[proof+" Which heading fits the public slip?", "The order", "The person who spoke", 0, "A person can attest an order without becoming part of the public list."],
				["A folded account has no mark of consent. Where will it wait?", "In the public copy", "In the closed sleeve", 1, "Silence grants no permission. Leave the slip folded."],
				"The index describes the order alone. A folded sleeve waits for its owner to decide. No testimony has been given on their behalf."]
		"hearthward":
			return [
				["Someone comes in from the rain at midnight. The inner bed is occupied. Where can they lie without waking the sleeper?", "Nearest the door", "Behind the inner bed", 0, "The path to the inner wall crosses the occupied pallet."],
				["There are two dry cloths and one wet coat. The sleeper needs a sheet and a blanket.", "Wrap the coat", "Hang the coat separately", 1, "The coat will soak through the clean cloth."],
				"Dry linen waits by the door. Whoever comes can sleep before anyone asks for a name."]
	return []

static func journal(flags: Dictionary, here: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if flags.is_empty() and not SITES.has(here): return entries
	for zone: String in SITES:
		var saved := record(flags,zone)
		if zone != here and saved.is_empty(): continue
		var steps := job(zone,route(flags,zone))
		var count := int(saved.get("count",0))
		var done := not steps.is_empty() and count >= steps.size()-1
		var body := str(SITES[zone][1])+". "
		if done: body += str(steps.back())
		elif steps.is_empty(): body += invitation(zone)
		else: body += str(steps[count][0])
		entries.append({"id":"work:"+key(zone),"title":"Optional · "+str(SITES[zone][0]),"body":body,"zone":zone,"local":zone==here,"status":"completed" if done else "unresolved"})
	return entries

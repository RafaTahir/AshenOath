extends RefCounted
## Optional tabletop work. The returned choices are the complete move set.
## Never mutate a saved array or accept a move from an earlier position.
const SIZES := [8,5,3]
const VESSELS := ["Pail","Jug","Cup"]
const CARGO := ["Ferryman","Dog","Hen","Grain"]

static func initial(wash: bool) -> Array:
	return [8,0,0] if wash else [0,0,0,0]

static func position(wash: bool, raw: Variant) -> Array:
	if not raw is Array or raw.size() != (3 if wash else 4): return initial(wash)
	var result: Array = []
	var total := 0
	for i in raw.size():
		if typeof(raw[i]) not in [TYPE_FLOAT,TYPE_INT]: return initial(wash)
		var n := int(raw[i])
		if n < 0 or n > (int(SIZES[i]) if wash else 1): return initial(wash)
		total += n
		result.append(n)
	if (wash and total != 8) or (not wash and danger(result) != ""): return initial(wash)
	return result

static func solved(wash: bool, state: Array) -> bool:
	return state == ([4,4,0] if wash else [1,1,1,1])

static func danger(state: Array) -> String:
	if state[0] == state[2]: return ""
	if state[1] == state[2]: return "The dog would chase the hen. Try a different crossing."
	if state[2] == state[3]: return "The hen would eat the grain. Try a different crossing."
	return ""

static func moves(wash: bool, state: Array) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if not solved(wash,state):
		if wash:
			for i in 3:
				for j in 3:
					if i == j: continue
					var measure := mini(int(state[i]), int(SIZES[j])-int(state[j]))
					if measure <= 0: continue
					var next := state.duplicate()
					next[i] -= measure
					next[j] += measure
					options.append({"label":"%s to %s · %d" % [VESSELS[i], VESSELS[j], measure],"next":next})
		else:
			for i in 4:
				if state[0] != state[i]: continue
				var next := state.duplicate()
				next[0] = 1 - int(state[0])
				if i > 0: next[i] = next[0]
				var load_name := "alone" if i == 0 else "with the " + str(CARGO[i]).to_lower()
				options.append({"label":("Cross " if state[0] == 0 else "Return ")+load_name, "next":next, "warning":danger(next)})
	if state != initial(wash):
		options.append({"label":"Play again" if solved(wash,state) else "Start over","next":initial(wash)})
	return options

static func describe(wash: bool, state: Array) -> String:
	if solved(wash,state):
		return "Two equal measures. Mira sets a clean cloth beside each bed. Neither patient has to wait." if wash else "All four pieces reach the far bank. Nessa sets the sack upright. A whole bag of grain, and the hen still has her tail."
	if wash:
		return "Mira has two beds and eight measures of hot water. Leave four each in the pail and jug. Pour until full or empty.\nPail %d/8   ·   Jug %d/5   ·   Cup %d/3" % state
	var banks := [PackedStringArray(), PackedStringArray()]
	for i in state.size(): banks[state[i]].append(CARGO[i])
	return "Nessa’s ferry carries a ferryman and one piece at most. Get everyone across. Unwatched, the dog chases the hen and the hen eats the grain.\nNear  %s\nFar  %s" % [", ".join(banks[0]) if banks[0].size() else "—", ", ".join(banks[1]) if banks[1].size() else "—"]

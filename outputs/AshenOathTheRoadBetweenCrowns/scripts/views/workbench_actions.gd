extends RefCounted

const Table = preload("res://scripts/builders/greyfen_worktable.gd")
const Bench = preload("res://scripts/builders/road_workbench.gd")

static func open(game: Node, area: Node) -> bool:
	if area is Table: area.play(game)
	elif area is Bench: area.visit(game)
	else: return false
	return true

static func respond(game: Node, action: Dictionary) -> bool:
	var kind := str(action.get("type",""))
	if kind not in ["greyfen_table_move","road_shift"]: return false
	var site := instance_from_id(int(action.get("site",0)))
	if kind == "greyfen_table_move" and site is Table: site.move_piece(game,action)
	elif kind == "road_shift" and site is Bench: site.choose(game,action)
	else: game._resume_game()
	return true

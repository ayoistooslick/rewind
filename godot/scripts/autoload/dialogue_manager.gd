extends Node

var trees: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open("res://data/dialogue.json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text().replace("\n", "").replace("\r", ""))
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			trees = parsed

func get_dialogue_tree(npc_id: String, ctx: Dictionary) -> Dictionary:
	if not trees.has(npc_id):
		return {"start": "end", "nodes": {"end": {"speaker": npc_id, "text": "Nothing to say right now.", "end": true}}}
	var tree: Dictionary = trees[npc_id].duplicate(true)
	var nodes: Dictionary = tree.get("nodes", {})
	# Loop-aware opening: on later loops the cast remember fragments of earlier nights.
	if int(ctx.get("loop", 0)) > 0:
		if npc_id == "gaku" and nodes.has("loop_intro_1"):
			tree["start"] = "loop_intro_1"
		elif npc_id == "airi" and nodes.has("loop_entry"):
			tree["start"] = "loop_entry"
		elif npc_id == "kenya" and nodes.has("loop_entry"):
			tree["start"] = "loop_entry"
		elif npc_id == "hiromi" and nodes.has("loop_entry"):
			tree["start"] = "loop_entry"
		elif npc_id == "jun" and nodes.has("loop_entry"):
			tree["start"] = "loop_entry"
		elif npc_id == "sachiko" and nodes.has("loop_entry"):
			tree["start"] = "loop_entry"
	return tree

func eval_cond(cond: Variant, ctx: Dictionary) -> bool:
	if typeof(cond) == TYPE_BOOL:
		return cond
	if typeof(cond) != TYPE_STRING:
		return true
	var expr := Expression.new()
	var err := expr.parse(str(cond), ["ctx"])
	if err != OK:
		push_warning("Bad condition: " + str(cond) + " err " + str(err))
		return true
	var res = expr.execute([ctx], self)
	if expr.has_execute_failed():
		push_warning("Condition failed: " + str(cond))
		return true
	return bool(res)

func has_ev(ctx: Dictionary, ids: Array) -> bool:
	var ev: Array = ctx.get("evidence", [])
	for id in ids:
		if not ev.has(id):
			return false
	return true

func has_any(ctx: Dictionary, ids: Array) -> bool:
	var ev: Array = ctx.get("evidence", [])
	for id in ids:
		if ev.has(id):
			return true
	return false

func has_mem(ctx: Dictionary, ids: Array) -> bool:
	var mem: Array = ctx.get("memory", [])
	for id in ids:
		if not mem.has(id):
			return false
	return true

func trust_val(ctx: Dictionary, id: String) -> int:
	return int((ctx.get("trust", {}) as Dictionary).get(id, 0))

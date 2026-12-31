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
		return {"start": "end", "nodes": {"end": {"speaker": npc_id, "text": "I have nothing to say.", "end": true}}}
	var tree = trees[npc_id]
	# start is already resolved string from export
	return tree

func eval_cond(cond: Variant, ctx: Dictionary) -> bool:
	if typeof(cond) == TYPE_BOOL:
		return cond
	if typeof(cond) != TYPE_STRING:
		return true
	var expr := Expression.new()
	var err := expr.parse(cond, ["ctx"])
	if err != OK:
		push_warning("Bad cond: " + cond + " err " + str(err))
		return true
	var res = expr.execute([ctx], self)
	if expr.has_execute_failed():
		push_warning("Cond exec failed: " + cond)
		return true
	return bool(res)

func has_ev(ctx: Dictionary, ids: Array) -> bool:
	for id in ids:
		if not (ctx.evidence as Array).has(id):
			return false
	return true

func has_any(ctx: Dictionary, ids: Array) -> bool:
	for id in ids:
		if (ctx.evidence as Array).has(id):
			return true
	return false

func has_mem(ctx: Dictionary, ids: Array) -> bool:
	for id in ids:
		if not (ctx.memory as Array).has(id):
			return false
	return true

func trust_val(ctx: Dictionary, id: String) -> int:
	return int((ctx.trust as Dictionary).get(id, 0))
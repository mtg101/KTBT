extends RefCounted
## How someone dozing at the counter looks (rules/drinking.gd): seen from behind, they slump, their
## head sinking towards the counter (squashed down from their stool, so where they sit doesn't
## move), with "z z z" drifting up over them. And back again as they wake.

const SLUMP := 0.82  # their height, slumped
const ZZZ := "Zzz"  # the drifting letters' node


static func doze(node: Control) -> void:
	node.pivot_offset = Vector2(node.size.x / 2.0, node.size.y)
	node.create_tween().tween_property(node, "scale:y", SLUMP, 1.2).set_trans(Tween.TRANS_SINE)
	var letters := Label.new()
	letters.name = ZZZ
	letters.text = "z z z"
	letters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letters.add_theme_font_size_override("font_size", 14)
	letters.modulate = Color(1, 1, 1, 0.0)
	letters.scale = Vector2(1.0, 1.0 / SLUMP)  # (not squashed with them)
	letters.position = Vector2(node.size.x * 0.55, node.size.y * 0.12)
	node.add_child(letters)
	var drift := letters.create_tween().set_loops()
	drift.tween_property(letters, "modulate:a", 0.85, 0.8)
	drift.parallel().tween_property(letters, "position:y", node.size.y * 0.02, 2.4).from(node.size.y * 0.12)
	drift.tween_property(letters, "modulate:a", 0.0, 0.8)


static func is_dozing(node: Control) -> bool:
	return node.get_node_or_null(ZZZ) != null


static func wake(node: Control) -> void:
	node.create_tween().tween_property(node, "scale:y", 1.0, 0.35).set_trans(Tween.TRANS_BACK)
	var letters := node.get_node_or_null(ZZZ)
	if letters != null:
		node.remove_child(letters)  # (before freeing: looked for again this frame)
		letters.queue_free()

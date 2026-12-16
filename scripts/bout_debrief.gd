extends RefCounted
## A compact record derived from a settled bout, with plain text for the camp feed.

static func build(result: Dictionary, summary: Dictionary, rival_changes: Dictionary) -> Dictionary:
	return {
		"outcome": summary["outcome"],
		"arena": summary["arena_name"],
		"circuit_rank": summary.get("circuit_rank", 0),
		"circuit_points": summary["circuit_points"],
		"injuries": summary["injuries"].duplicate(),
		"rival_fallen": rival_changes["fallen"],
		"rival_recruits": rival_changes["recruits"],
		"moments": _select_moments(result.get("highlights", [])),
	}


static func _select_moments(highlights: Array) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var seen := {}
	for index in highlights.size():
		var event: Dictionary = highlights[index]
		var text := str(event.get("text", "")).strip_edges()
		if text.is_empty() or seen.has(text):
			continue
		seen[text] = true
		var priority := 0
		if event.get("tone") == "death" or event.get("title") in ["THUMB UP", "THUMB DOWN"]:
			priority = 2
		elif event.get("tone") == "crit" or event.get("title") in ["GUARD BROKEN", "INTERCEPT", "TIMING BROKEN"]:
			priority = 1
		candidates.append({"index": index, "priority": priority, "round": int(event.get("round", 0)), "text": text})
	candidates.sort_custom(func(a, b):
		return a["priority"] > b["priority"] if a["priority"] != b["priority"] else a["index"] < b["index"])
	candidates.resize(mini(3, candidates.size()))
	candidates.sort_custom(func(a, b): return a["index"] < b["index"])
	var moments: Array[Dictionary] = []
	for event in candidates:
		moments.append({"round": event["round"], "text": event["text"]})
	return moments

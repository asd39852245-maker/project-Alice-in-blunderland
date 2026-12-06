extends Node
## Data-driven quest state and progression.

signal quest_updated(quest_id: String, kind: String)
signal quests_changed

const DATA_PATH := "res://data/quests.json"
var _quests: Array = []
var _by_id: Dictionary = {}
var _snapshot: Dictionary = {}
var _suppress_toasts := false

func _ready() -> void:
	_load_quests()
	GameState.flag_changed.connect(_on_state_changed)
	GameState.value_changed.connect(_on_state_changed)
	GameState.item_added.connect(_on_item_changed)
	GameState.item_removed.connect(_on_item_changed)
	GameState.state_loaded.connect(_on_state_loaded)
	_recompute(true)

func _load_quests() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("Quest data is missing: " + DATA_PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not parsed is Dictionary or not parsed.get("quests", []) is Array:
		push_error("Quest data is invalid: " + DATA_PATH)
		return
	_quests = parsed["quests"]
	_by_id.clear()
	for quest in _quests:
		if quest is Dictionary:
			_by_id[str(quest.get("id", ""))] = quest

func _on_state_changed(_key: String, _value: Variant) -> void:
	_recompute(false)

func _on_item_changed(_item_id: String) -> void:
	_recompute(false)

func _on_state_loaded() -> void:
	_suppress_toasts = true
	_recompute(true)
	_release_load_suppression()

func _release_load_suppression() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_suppress_toasts = false

func _recompute(silent: bool) -> void:
	var next: Dictionary = {}
	var events: Array[Array] = []
	for quest in _quests:
		var id := str(quest.get("id", ""))
		var unlocked := _condition(quest.get("unlock", {}))
		var objective_states: Array[bool] = []
		var completed := false
		if unlocked:
			var all_required_done := true
			for objective in quest.get("objectives", []):
				var done := _condition(objective.get("check", {}))
				objective_states.append(done)
				if not bool(objective.get("optional", false)) and not done:
					all_required_done = false
			completed = all_required_done
		next[id] = {"unlocked": unlocked, "completed": completed, "objectives": objective_states}
		var previous: Dictionary = _snapshot.get(id, {})
		if silent or _suppress_toasts or previous.is_empty():
			continue
		if not bool(previous.get("unlocked", false)) and unlocked:
			events.append([id, "unlocked"])
		elif not bool(previous.get("completed", false)) and completed:
			events.append([id, "completed"])
		elif unlocked and not completed and _completed_objective_count(objective_states) > _completed_objective_count(previous.get("objectives", [])):
			events.append([id, "progress"])
	_snapshot = next
	for event in events:
		quest_updated.emit(event[0], event[1])
	quests_changed.emit()

func _completed_objective_count(states: Array) -> int:
	var total := 0
	for state in states:
		if state:
			total += 1
	return total

func _condition(condition: Variant) -> bool:
	if not condition is Dictionary or condition.is_empty():
		return true
	if condition.has("flag"):
		return GameState.has_flag(str(condition["flag"]))
	if condition.has("value_nonempty"):
		var value = GameState.get_value(str(condition["value_nonempty"]), null)
		if value is Array or value is String or value is Dictionary:
			return not value.is_empty()
		return false
	if condition.has("value_contains"):
		var spec: Dictionary = condition["value_contains"]
		var value = GameState.get_value(str(spec.get("key", "")), [])
		return value is Array and spec.get("item") in value
	if condition.has("any_of"):
		for child in condition["any_of"]:
			if _condition(child):
				return true
		return false
	if condition.has("all_of"):
		for child in condition["all_of"]:
			if not _condition(child):
				return false
		return true
	return false

func get_quest(quest_id: String) -> Dictionary:
	return _by_id.get(quest_id, {}).duplicate(true)

func is_unlocked(quest_id: String) -> bool:
	return bool(_snapshot.get(quest_id, {}).get("unlocked", false))

func is_completed(quest_id: String) -> bool:
	return bool(_snapshot.get(quest_id, {}).get("completed", false))

func objective_done(quest_id: String, index: int) -> bool:
	var states: Array = _snapshot.get(quest_id, {}).get("objectives", [])
	return index >= 0 and index < states.size() and bool(states[index])

func get_active_quests() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for quest in _sorted_quests():
		var id := str(quest.get("id", ""))
		if is_unlocked(id) and not is_completed(id):
			result.append(quest.duplicate(true))
	return result

func get_completed_quests() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for quest in _sorted_quests():
		var id := str(quest.get("id", ""))
		if is_completed(id):
			result.append(quest.duplicate(true))
	return result

func _sorted_quests() -> Array:
	var result := _quests.duplicate()
	result.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	return result

func get_tracked_objective() -> Dictionary:
	for quest in _sorted_quests():
		var id := str(quest.get("id", ""))
		if str(quest.get("category", "")) != "main" or not is_unlocked(id) or is_completed(id):
			continue
		var objectives: Array = quest.get("objectives", [])
		for i in range(objectives.size()):
			if not objective_done(id, i) and not bool(objectives[i].get("optional", false)):
				return {"quest_id": id, "title": str(quest.get("title", "")), "text": str(objectives[i].get("text", ""))}
	return {}

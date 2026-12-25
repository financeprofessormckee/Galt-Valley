extends RefCounted

const RandomEventsScript = preload("res://scripts/RandomEventsModel.gd")


func run(h) -> Dictionary:
	h.begin("random_events")
	var valid_requires := ["", "mine_open", "hotel_active", "mine_repairing", "hotel_building"]
	var neutral: Dictionary = RandomEventsScript.neutral_effects()
	var ids: Dictionary = {}
	for event in RandomEventsScript.EVENTS:
		var event_id: String = String(event.get("id", ""))
		h.assert_true("unique event id " + event_id, not ids.has(event_id) and not event_id.is_empty())
		ids[event_id] = true
		h.assert_gt("positive weight " + event_id, float(event.get("weight", 0)), 0.0)
		var req: String = String(event.get("requires", ""))
		h.assert_true("valid state filter " + event_id, req in valid_requires)
		for season in event.get("seasons", []):
			h.assert_in_range("valid season " + event_id, float(season), 0.0, 3.0)
		for key in event.get("effects", {}).keys():
			h.assert_true("effect key declared " + event_id + ":" + String(key), neutral.has(key))

	var model = RandomEventsScript.new()
	model.rng.seed = 7
	var closed_state := {"mine_open": false, "repair_progress": 10.0, "hotel_active": false, "hotel_construction": 10.0, "year": 1}
	var open_state := {"mine_open": true, "hotel_active": true, "year": 1}
	for season in range(4):
		model.roll_season(season, closed_state)
		model.roll_season(season, open_state)
	h.assert_eq("history capped at six entries", 6, model.history.size())
	h.assert_has("neutral effects include mine repair", neutral, "mine_repair_delta")
	h.assert_has("neutral effects include hotel construction", neutral, "hotel_construction_delta")
	h.assert_has("neutral effects include committee satisfaction", neutral, "committee_satisfaction_delta")

	return h.end()

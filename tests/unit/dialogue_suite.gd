extends RefCounted

# Dialogue data integrity + DialogueModel selection rules. Text rules (length, narration,
# real flag and crisis ids) stay in ../scripts/validate_dialogue.py.

const DialogueModelScript = preload("res://scripts/DialogueModel.gd")
const NPCModelScript = preload("res://scripts/NPCModel.gd")
const EXPRESSIONS: Array = ["neutral", "warm", "concerned", "firm"]
const CHAPTERS: Array = ["farm_solvency", "emergency_caretaker", "mine_reopening", "hotel_resort", "town_charter"]
const OUTCOMES: Array = ["success", "partial", "failure"]
const CLARA: String = "fishery_local_steward"
const VIVIAN: String = "tourism_developer"

var model
var npc


func run(h) -> Dictionary:
	h.begin("dialogue")
	model = DialogueModelScript.new()
	npc = NPCModelScript.new()
	_case_data(h)
	_case_tiers_and_choices(h)
	_case_rotation(h)
	_case_overrides(h)
	_case_fallback(h)
	_case_council(h)
	_case_beats(h)
	_case_every_line_reachable(h)
	return h.end()


func _ctx(affection: float, extra: Dictionary = {}) -> Dictionary:
	var ctx: Dictionary = {"affection": affection, "affection_before": affection, "chapter": "", "chapter_running": true,
		"outcome": "", "crises": [], "flags": {}, "seated": false, "mine_open": false, "hotel_open": false, "heard": {}, "turn": 0}
	ctx.merge(extra, true)
	return ctx


func _case_data(h) -> void:
	var seen: Dictionary = {}
	var duplicates: Array = []
	var bad: Array = []
	for id in npc.npcs.keys() + [DialogueModelScript.BEATS_FILE]:
		var lines: Array = model.get_lines(id)
		h.assert_true("data: %s has lines" % id, not lines.is_empty())
		for line in lines:
			if seen.has(line["id"]):
				duplicates.append(line["id"])
			seen[line["id"]] = true
			if not line.get("expression", "") in EXPRESSIONS or String(line.get("text", "")) == "":
				bad.append(line["id"])
		if id == DialogueModelScript.BEATS_FILE:
			continue
		if npc.is_caretaker(id):
			for state in ["crisis", "low", "high", "steady"]:
				for mine_open in [true, false]:
					var line: Dictionary = model.get_council_line(id, _ctx(0.0, {"council": state, "mine_open": mine_open}))
					h.assert_eq("data: %s covers council %s (mine open %s)" % [id, state, mine_open], "council", line["pool"])
		else:
			for tier in range(4):
				var count: int = lines.filter(func(l): return l["pool"] == "tier" and int(l["tier"]) == tier).size()
				h.assert_true("data: %s has 2+ lines at tier %d" % [id, tier], count >= 2)
	h.assert_eq("data: line ids are unique", [], duplicates)
	h.assert_eq("data: every line has text and a known expression", [], bad)


func _case_tiers_and_choices(h) -> void:
	for pair in [[0.0, 0], [19.9, 0], [20.0, 1], [39.9, 1], [40.0, 2], [59.9, 2], [60.0, 3], [100.0, 3]]:
		h.assert_eq("tier at %s" % pair[0], pair[1], DialogueModelScript.tier_for(pair[0]))
	var leads: Array = [[CLARA, 20.0], ["forest_local_steward", 40.0], ["mine_local_technocrat", 40.0], ["civic_mayor", 60.0], [VIVIAN, 40.0]]
	for lead in leads:
		var at: float = lead[1]
		h.assert_eq("choice: %s fires on crossing %s" % [lead[0], at], "choice",
			model.get_visit_line(lead[0], _ctx(at, {"affection_before": at - 5.0}))["pool"])
		h.assert_true("choice: %s silent on the next visit" % lead[0],
			model.get_visit_line(lead[0], _ctx(at + 5.0, {"affection_before": at}))["pool"] != "choice")
	h.assert_eq("choice: bonus affection can skip the exact boundary", "choice",
		model.get_visit_line(CLARA, _ctx(22.0, {"affection_before": 17.0}))["pool"])
	h.assert_true("choice: no choice authored at Clara's tier 2",
		model.get_visit_line(CLARA, _ctx(40.0, {"affection_before": 35.0}))["pool"] != "choice")


func _case_rotation(h) -> void:
	var first: Dictionary = model.get_visit_line(CLARA, _ctx(5.0, {"affection_before": 0.0}))
	h.assert_eq("rotation: first visit plays the first line", "clara_tier_0a", first["id"])
	h.assert_eq("rotation: same context, same line", first, model.get_visit_line(CLARA, _ctx(5.0, {"affection_before": 0.0})))
	for id in npc.npcs:
		if npc.is_caretaker(id):
			continue
		var previous: String = ""
		var repeats: Array = []
		for visit in range(1, 21):
			var line_id: String = model.get_visit_line(id, _ctx(visit * 5.0, {"affection_before": visit * 5.0 - 5.0}))["id"]
			if line_id == previous:
				repeats.append(line_id)
			previous = line_id
		h.assert_eq("rotation: %s never repeats back to back over 20 visits" % id, [], repeats)
	var guarded: Array = []
	for visit in range(8, 21):
		var line: Dictionary = model.get_visit_line(CLARA, _ctx(visit * 5.0))
		if int(line.get("tier", -1)) == 0:
			guarded.append(line["id"])
	h.assert_eq("rotation: no tier 0 small talk from tier 2 up", [], guarded)
	h.assert_true("rotation: turn keeps it moving at 100 affection",
		model.get_visit_line(CLARA, _ctx(100.0, {"turn": 1}))["id"] != model.get_visit_line(CLARA, _ctx(100.0, {"turn": 2}))["id"])


func _case_overrides(h) -> void:
	var both: Dictionary = {"crises": ["fish_disease"], "chapter": "emergency_caretaker", "chapter_running": false, "outcome": "success"}
	var ctx: Dictionary = _ctx(10.0, both)
	h.assert_eq("override: crisis beats outcome", "clara_crisis_disease", model.get_visit_line(CLARA, ctx)["id"])
	ctx["heard"] = {"clara_crisis_disease": ["fish_disease"]}
	h.assert_eq("override: outcome once the crisis is heard", "clara_outcome_ch1_success", model.get_visit_line(CLARA, ctx)["id"])
	ctx["heard"]["clara_outcome_ch1_success"] = []
	h.assert_eq("override: rotation once both are heard", "tier", model.get_visit_line(CLARA, ctx)["pool"])
	var crossing: Dictionary = _ctx(20.0, both)
	crossing["affection_before"] = 15.0
	h.assert_eq("override: a choice beats everything", "choice", model.get_visit_line(CLARA, crossing)["pool"])


func _case_fallback(h) -> void:
	var line: Dictionary = model.get_visit_line("nobody", _ctx(0.0))
	h.assert_eq("fallback: unknown id gives the generic line", "generic", line["pool"])
	h.assert_eq("fallback: generic line keeps its speaker", "nobody", line["speaker"])
	h.assert_true("fallback: generic line has text", String(line["text"]) != "")
	h.assert_eq("fallback: unknown caretaker at council", "generic", model.get_council_line("nobody", _ctx(0.0, {"council": "steady"}))["pool"])
	h.assert_eq("fallback: unknown chapter has no beats", [], model.get_chapter_beats("nowhere", "start", "", {}))


func _case_council(h) -> void:
	h.assert_eq("council: low below 25", "low", DialogueModelScript.council_state(24.9, "mine", []))
	h.assert_eq("council: steady at 25", "steady", DialogueModelScript.council_state(25.0, "mine", []))
	h.assert_eq("council: high at 60", "high", DialogueModelScript.council_state(60.0, "mine", []))
	h.assert_eq("council: own crisis wins", "crisis", DialogueModelScript.council_state(90.0, "forest", ["forest_fire"]))
	h.assert_eq("council: another sector's crisis is ignored", "high", DialogueModelScript.council_state(90.0, "mine", ["forest_fire"]))


func _case_beats(h) -> void:
	for chapter in CHAPTERS:
		h.assert_true("beats: %s has a start" % chapter, not model.get_chapter_beats(chapter, "start", "", {}).is_empty())
		for outcome in OUTCOMES:
			h.assert_true("beats: %s has a %s outcome" % [chapter, outcome], not model.get_chapter_beats(chapter, "outcome", outcome, {}).is_empty())
	h.assert_eq("beats: flagged start replaces the fallback", "beat_ch1_start_disappointed",
		model.get_chapter_beats("emergency_caretaker", "start", "", {"mayor_disappointed": true})[0]["id"])
	h.assert_eq("beats: a false flag does not count", "beat_ch1_start",
		model.get_chapter_beats("emergency_caretaker", "start", "", {"mayor_disappointed": false})[0]["id"])
	h.assert_eq("beats: flags_all needs every flag", "beat_ch4_start",
		model.get_chapter_beats("town_charter", "start", "", {"mine_corporate_backing": true})[0]["id"])
	var ch1: Array = model.get_chapter_beats("emergency_caretaker", "start", "", {})
	h.assert_eq("beats: Vivian's cameo follows Ruth", ["civic_mayor", VIVIAN], ch1.map(func(l): return l["speaker"]))
	h.assert_eq("beats: Vivian opens Chapter 3 herself", VIVIAN, model.get_chapter_beats("hotel_resort", "start", "", {})[0]["speaker"])


# Build the context a line asks for and check that selection can return it.
func _case_every_line_reachable(h) -> void:
	var unreachable: Array = []
	for id in npc.npcs:
		for line in model.get_lines(id):
			if not _reachable(id, line):
				unreachable.append(line["id"])
	for line in model.get_lines(DialogueModelScript.BEATS_FILE):
		if not _beat_reachable(line):
			unreachable.append(line["id"])
	h.assert_eq("reachable: every authored line can play", [], unreachable)


func _reachable(id: String, line: Dictionary) -> bool:
	var req: Dictionary = line.get("requires", {})
	if line["pool"] == "cameo":
		return _beat_reachable(line)
	# Visit Hotel needs an open hotel; before that Vivian only speaks at council in Chapter 3.
	var ctx: Dictionary = _ctx(0.0, {"crises": req.get("crisis", []), "chapter": req.get("chapter", ""),
		"outcome": req.get("outcome", ""), "chapter_running": not req.has("outcome"),
		"mine_open": req.get("mine_open", false), "hotel_open": req.get("hotel_open", id == VIVIAN),
		"council": req.get("council", ""), "seated": line["pool"] == "seated"})
	if line["pool"] == "council":
		for season in range(4):
			ctx["season_count"] = season
			if model.get_council_line(id, ctx)["id"] == line["id"]:
				return true
		return false
	if line["pool"] == "choice":
		ctx["affection"] = float(DialogueModelScript.TIER_FLOORS[int(line["tier"])])
		ctx["affection_before"] = float(ctx["affection"]) - 5.0
		return model.get_visit_line(id, ctx)["id"] == line["id"]
	# Overrides ahead of this one in the file will already have been heard.
	for other in model.get_lines(id):
		if other["id"] == line["id"]:
			break
		ctx["heard"][other["id"]] = []
	for visit in range(1, 21):
		ctx["affection"] = visit * 5.0
		ctx["affection_before"] = visit * 5.0
		if model.get_visit_line(id, ctx)["id"] == line["id"]:
			return true
	return false


func _beat_reachable(line: Dictionary) -> bool:
	var req: Dictionary = line.get("requires", {})
	var after: String = String(req.get("after", "outcome" if line["pool"] == "chapter_outcome" else "start"))
	var flags: Dictionary = {}
	for f in req.get("flags_all", []) + req.get("flags_any", []).slice(0, 1):
		flags[f] = true
	for outcome in ([req["outcome"]] if req.has("outcome") else OUTCOMES):
		for beat in model.get_chapter_beats(String(req["chapter"]), after, outcome if after == "outcome" else "", flags):
			if beat["id"] == line["id"]:
				return true
	return false

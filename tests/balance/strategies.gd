extends RefCounted

# Archetype player strategies for the balance harness. Each strategy is a Dictionary
# of slider values + an appoint_plan + invest_plan + an `actions` Callable(sim) that
# returns up to 12 action tokens for the current season. Strategies are REACTIVE: they
# read live sim state (trust, affection, chapter) rather than hardcoding season indices,
# which both fixes the chapter-transition off-by-one and better models competent play.
# Token grammar: see balance_sim.gd apply_action.

const FISHERY_LOCAL := "fishery_local_steward"  # local_steward, eligible for the fishery committee


func all() -> Array:
	return [naive(), farm_focused(), extractive(), balanced(), charter_focused(), restorer(), mine_focused(), resort_builder(), lapsed_restorer(), prosperous_neglecter(), borderline()]


func naive() -> Dictionary:
	return {
		"name": "Naive/passive",
		"crop_intensity": 0.5, "fertilizer": 0.0,
		"enf_share": 0.0, "maint_share": 0.0, "legal_share": 0.0, "reserve_share": 1.0,
		"appoint_plan": [], "invest_plan": [],
		"actions": Callable(self, "_no_actions"),
	}


func farm_focused() -> Dictionary:
	return {
		"name": "Farm-focused",
		"crop_intensity": 0.7, "fertilizer": 0.2,
		"enf_share": 0.0, "maint_share": 0.6, "legal_share": 0.0, "reserve_share": 0.4,
		"appoint_plan": [_fishery_appoint()], "invest_plan": [],
		"actions": Callable(self, "_farm_actions"),
	}


func extractive() -> Dictionary:
	return {
		"name": "Extractive",
		"crop_intensity": 0.9, "fertilizer": 0.4,
		"enf_share": 0.0, "maint_share": 0.0, "legal_share": 0.0, "reserve_share": 1.0,
		"appoint_plan": [_fishery_appoint()], "invest_plan": [],
		"actions": Callable(self, "_extract_actions"),
	}


func balanced() -> Dictionary:
	return {
		"name": "Balanced",
		"crop_intensity": 0.7, "fertilizer": 0.2,
		"enf_share": 0.2, "maint_share": 0.4, "legal_share": 0.0, "reserve_share": 0.4,
		"appoint_plan": [_fishery_appoint()], "invest_plan": [],
		"actions": Callable(self, "_balanced_actions"),
	}


# Courts the local + banks trust but does NOT restore — should still fail Ch1 because
# the every-season fire pins trust at 0. Demonstrates restoration is the necessary lever.
func charter_focused() -> Dictionary:
	return {
		"name": "Charter (no restore)",
		"crop_intensity": 0.6, "fertilizer": 0.1,
		"enf_share": 0.15, "maint_share": 0.5, "legal_share": 0.0, "reserve_share": 0.35,
		"appoint_plan": [_fishery_appoint()], "invest_plan": [],
		"actions": Callable(self, "_charter_actions"),
	}


# Intended "competent" Ch1 path: un-gated restoration investments break the fire trap and
# lift stocks, court one local to 60, bank town-hall trust, appoint (automatic once both
# prerequisites hold). The strategy that *should* win Ch1 if the chapter is tunable.
func restorer() -> Dictionary:
	return {
		"name": "Restorer",
		"crop_intensity": 0.6, "fertilizer": 0.1,
		"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.0, "reserve_share": 0.3,
		"appoint_plan": [_fishery_appoint()],
		"invest_plan": ["forest_fire", "tree_replant", "forest_seed", "fish_restock", "fishery_hab", "soil_restore"],
		"actions": Callable(self, "_restorer_actions"),
	}


# Intended "competent" Ch2 path: plays like the Restorer through Ch0/Ch1 (restoration is
# still the necessary lever), then leans on the legal budget: legal-heavy surplus shares
# plus repeated mine_permit purchases (+6 repair each). Keeps trust banked so the
# institutional multiplier doesn't strangle the repair rate. Should win Ch2 with margin.
func mine_focused() -> Dictionary:
	return {
		"name": "Mine-focused",
		"crop_intensity": 0.6, "fertilizer": 0.1,
		"enf_share": 0.1, "maint_share": 0.4, "legal_share": 0.3, "reserve_share": 0.2,
		"appoint_plan": [_fishery_appoint()],
		"invest_plan": ["forest_fire", "tree_replant", "forest_seed", "fish_restock", "fishery_hab", "mine_permit", "soil_restore"],
		"actions": Callable(self, "_mine_focused_actions"),
	}


# Intended full-arc winner. Plays restoration through Ch0-Ch2 (banking trust for the mine),
# then pivots to tourism: legal-heavy surplus feeds the tourism budget once the mine is open and
# trust>=60, repeated hotel_permit purchases open the resort, and sustained restoration keeps
# fish/forest climbing toward the Ch3 healthy-valley floors (>=250). Through Ch4 it just holds the
# equilibrium (high trust, cleared debts). Should win Ch3 and Ch4 if those thresholds are reachable.
func resort_builder() -> Dictionary:
	return {
		"name": "Resort-builder",
		"crop_intensity": 0.6, "fertilizer": 0.1,
		"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.0, "reserve_share": 0.3,
		"appoint_plan": [_fishery_appoint()],
		"invest_plan": ["forest_fire", "tree_replant", "forest_seed", "fish_restock", "fishery_hab", "mine_permit", "hotel_permit", "soil_restore"],
		"invest_plan_by_chapter": {
			"emergency_caretaker": ["forest_fire", "tree_replant", "forest_seed", "fish_restock", "fishery_hab", "soil_restore"],
			"mine_reopening": ["forest_fire", "tree_replant", "forest_seed", "fish_restock", "fishery_hab", "mine_permit", "hotel_permit", "soil_restore"],
		},
		"share_overrides_by_chapter": {
			"emergency_caretaker": {"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.0, "reserve_share": 0.3},
			"mine_reopening": {"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.2, "reserve_share": 0.1},
			"hotel_resort": {"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.2, "reserve_share": 0.1},
			"town_charter": {"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.2, "reserve_share": 0.1},
		},
		"actions": Callable(self, "_resort_builder_actions"),
	}


# The fail-forward probe: plays the Restorer through Ch0-Ch1 (wins Ch1), then goes fully
# passive — no visits, no farm labor. Tests whether a competent-early / lapsed-late player
# gets crippled into the shoestring/budget-motel tier and, if so, whether Ch4 is survivable
# under that austerity. This is the strategy that most directly probes the design thesis.
func lapsed_restorer() -> Dictionary:
	return {
		"name": "Lapsed-restorer",
		"crop_intensity": 0.6, "fertilizer": 0.1,
		"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.0, "reserve_share": 0.3,
		"appoint_plan": [_fishery_appoint()],
		"invest_plan": ["forest_fire", "tree_replant", "forest_seed", "fish_restock", "fishery_hab", "soil_restore"],
		"actions": Callable(self, "_lapsed_actions"),
	}


# Restores stocks/trust like Restorer (should sweep Ch0-Ch3 on the same terms) but never
# visits or appoints beyond the single Ch1 minimum (one appoint prereq + one Mayor visit) —
# no ongoing visit_town trust-topping, no other-local courting. Probes whether the Ch4
# committee-satisfaction floor (CH4_SAT_AVG_PRIMARY_MIN) bites in isolation: banked trust and
# healthy stocks should clear every other Ch4 primary, but starved satisfaction should not.
func prosperous_neglecter() -> Dictionary:
	return {
		"name": "Prosperous-neglecter",
		"crop_intensity": 0.6, "fertilizer": 0.1,
		"enf_share": 0.1, "maint_share": 0.4, "legal_share": 0.3, "reserve_share": 0.2,
		"appoint_plan": [_fishery_appoint()],
		"invest_plan": ["forest_fire", "tree_replant", "forest_seed", "fish_restock", "fishery_hab", "mine_permit", "hotel_permit", "soil_restore"],
		"actions": Callable(self, "_prosperous_actions"),
	}


# Deliberately thin-margin competent line. It handles the early fire trap and reaches the
# mine/resort, but omits the two stock-expansion projects so Ch3 environmental quality stays
# close to its primary threshold and can be moved by a late event.
func borderline() -> Dictionary:
	return {
		"name": "Borderline",
		"crop_intensity": 0.6, "fertilizer": 0.1,
		"enf_share": 0.1, "maint_share": 0.6, "legal_share": 0.2, "reserve_share": 0.1,
		"appoint_plan": [_fishery_appoint()],
		"invest_plan": ["forest_fire", "tree_replant", "fishery_hab", "fish_restock", "mine_permit", "hotel_permit", "soil_restore"],
		"investment_limits": {"hotel_permit": 3},
		"actions": Callable(self, "_borderline_actions"),
	}


func _lapsed_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
			out[1] = "visit:%s" % FISHERY_LOCAL
		return out
	if sim.effective_chapter_id() == "emergency_caretaker":
		return _ch1_court_then_bank(sim)  # win Ch1, then lapse
	return []  # Ch2 onward: fully passive (no trust banking, no farm labor)


func _fishery_appoint() -> Dictionary:
	return {"npc_id": FISHERY_LOCAL, "committee": "fishery", "seat_id": "fishery_local_a"}


# --- reactive action generators (all take the sim) ---

func _ch0(sim) -> bool:
	return sim.effective_chapter_id() == "farm_solvency"


func _mayor_unseen(sim) -> bool:
	return not sim.chapter.npcs_visited.has("civic_mayor")


func _fill(token: String, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(token)
	return out


func _no_actions(_sim) -> Array:
	return []


func _farm_actions(sim) -> Array:
	var out: Array = _fill("work_farm", 12)
	if _ch0(sim) and _mayor_unseen(sim):
		out[0] = "visit:civic_mayor"
		out[1] = "visit:%s" % FISHERY_LOCAL  # meet one other local (Ch0 success optional)
	return out


func _extract_actions(_sim) -> Array:
	var out: Array = ["extract_forest", "extract_fishery"]
	out.append_array(_fill("work_farm", 10))
	return out


func _balanced_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
			out[1] = "visit:%s" % FISHERY_LOCAL  # meet one other local (Ch0 success optional)
		return out
	var ch1: Array = ["visit_town", "visit_town"]
	ch1.append_array(_fill("work_farm", 10))
	return ch1


# Ch1: court the local to appointable, then bank trust hard. Banking to >60 matters because
# sector-satisfaction equilibrium is trust-gated (trust>60 -> +1/season toward ~83); stopping
# early strands satisfactions near ~17. (No restoration -> fire keeps trust pinned regardless.)
func _ch1_court_then_bank(sim) -> Array:
	if sim.npc.get_affection(FISHERY_LOCAL) < 60.0:
		return _fill("visit:%s" % FISHERY_LOCAL, 12)
	if sim.trust.trust < 65.0:
		return _fill("visit_town", 12)
	return _fill("work_farm", 12)


func _charter_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
		return out
	return _ch1_court_then_bank(sim)


func _restorer_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
			out[1] = "visit:%s" % FISHERY_LOCAL  # meet one other local (Ch0 optional) + pre-court for Ch1
		return out
	return _ch1_court_then_bank(sim)


func _mine_focused_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
			out[1] = "visit:%s" % FISHERY_LOCAL
		return out
	if sim.effective_chapter_id() == "mine_reopening":
		# Trust drives both the institutional multiplier (repair rate) and the stability floor;
		# farm labor keeps farm income funding the mine_permit waterfall.
		if sim.trust.trust < 60.0:
			return _fill("visit_town", 12)
		return _fill("work_farm", 12)
	return _ch1_court_then_bank(sim)


# Trust only where each chapter's OWN gate demands it (Ch1/Ch2 ~25, Ch3 ~60, Ch4 ~40) rather
# than banking straight to Restorer's 65 in Ch1 and coasting there for the rest of the arc —
# minimizes seasons spent above the satisfaction model's trust>60 bonus threshold, unlike every
# other competent archetype which reaches and holds high trust from Ch1 onward.
func _prosperous_trust_floor(sim) -> float:
	match sim.effective_chapter_id():
		"hotel_resort": return 60.0
		"town_charter": return 42.0
		_: return 28.0


# Courts the local just enough to reach the Ch1 appointment prereq, then tops up trust only to
# the current chapter's own floor (never Restorer's blanket 65) — no extra visits/appointments,
# no proactive trust banking beyond what each gate requires. For Ch3's trust>=60 gate, waits
# until the last couple seasons before the deadline to bank it — trust does not decay on its
# own, so every season spent above 60 keeps dragging committee satisfaction toward the model's
# higher equilibrium; banking late minimizes how many Ch3+Ch4 seasons sit in that band.
func _prosperous_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
			out[1] = "visit:%s" % FISHERY_LOCAL
		return out
	if sim.npc.get_affection(FISHERY_LOCAL) < 60.0:
		return _fill("visit:%s" % FISHERY_LOCAL, 12)
	if sim.effective_chapter_id() == "hotel_resort":
		var seasons_left: int = sim.chapter.deadline_seasons - sim.chapter.elapsed_seasons
		if seasons_left > 3 and sim.trust.trust < _prosperous_trust_floor(sim):
			return _fill("work_farm", 12)
	if sim.trust.trust < _prosperous_trust_floor(sim):
		return _fill("visit_town", 12)
	return _fill("work_farm", 12)


func _borderline_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
			out[1] = "visit:%s" % FISHERY_LOCAL
		return out
	if sim.effective_chapter_id() == "emergency_caretaker":
		return _ch1_court_then_bank(sim)
	if sim.trust.trust < 58.0:
		return _fill("visit_town", 12)
	if sim.effective_chapter_id() == "hotel_resort":
		var resort_out: Array = _fill("work_farm", 12)
		for i in range(6):
			resort_out[i] = "extract_mine"
		return resort_out
	return _fill("work_farm", 12)


func _resort_builder_actions(sim) -> Array:
	if _ch0(sim):
		var out: Array = _fill("work_farm", 12)
		if _mayor_unseen(sim):
			out[0] = "visit:civic_mayor"
			out[1] = "visit:%s" % FISHERY_LOCAL
		return out
	if sim.effective_chapter_id() == "emergency_caretaker":
		return _ch1_court_then_bank(sim)
	# Ch2/Ch3/Ch4: bank trust high (>=65) — it gates the tourism budget + hotel construction (trust>=60),
	# drives the institutional multiplier, and clears the stability floors — then work the farm to fund
	# the mine_permit -> hotel_permit invest waterfall and keep every sector out of debt.
	if sim.trust.trust < 65.0:
		return _fill("visit_town", 12)
	return _fill("work_farm", 12)

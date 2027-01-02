extends RefCounted

# Balance harness — faithful headless port of main.gd's season loop.
#
# main.gd cannot be instantiated headless (it has @onready UI node refs), so this
# rebuilds the same model graph and reproduces realize_season() + apply_consequences()
# line-for-line, with UI slider reads replaced by `strategy` fields and the 12
# player actions/season modelled by apply_action(). Line pointers like "main.gd:NNN"
# mark the source block each section mirrors. If main.gd's loop changes, update here.
#
# Action constants (main.gd:1002-1003).
const EXTRACT_TRUST_COST: float = 0.5
const VISIT_TOWN_TRUST_GAIN: float = 1.0
# Farm investments are allowed any season (not council/civic-locked) — main.gd _is_farm_invest.
const FARM_INVESTS: Array = ["soil_restore", "farm_fert", "farm_rec", "farm_expand_1", "farm_expand_2", "specialty_crop"]

const FisheryScript = preload("res://scripts/FisheryModel.gd")
const FarmScript = preload("res://scripts/FarmModel.gd")
const TownBudgetScript = preload("res://scripts/TownBudgetModel.gd")
const ForestScript = preload("res://scripts/ForestModel.gd")
const MineScript = preload("res://scripts/MineModel.gd")
const TrustScript = preload("res://scripts/TrustModel.gd")
const SatisfactionScript = preload("res://scripts/SatisfactionModel.gd")
const PoliticalWeightScript = preload("res://scripts/PoliticalWeightModel.gd")
const SurplusAllocScript = preload("res://scripts/SurplusAllocationModel.gd")
const SavingsScript = preload("res://scripts/SavingsModel.gd")
const PublicWorksScript = preload("res://scripts/PublicWorksModel.gd")
const DebtScript = preload("res://scripts/DebtModel.gd")
const HotelScript = preload("res://scripts/HotelModel.gd")
const RandomEventsScript = preload("res://scripts/RandomEventsModel.gd")
const MarketScript = preload("res://scripts/MarketModel.gd")
const NPCScript = preload("res://scripts/NPCModel.gd")
const CompositionScript = preload("res://scripts/CommitteeCompositionModel.gd")
const TraitsScript = preload("res://scripts/CommitteeTraitModel.gd")
const ChapterScript = preload("res://scripts/ChapterModel.gd")

var fishery
var farm
var town_budget
var forest
var mine
var trust
var satisfaction
var political_weight
var surplus_allocation
var savings
var public_works
var debt
var hotel
var random_events
var market
var events_enabled: bool = true
var npc
var committee_traits
var composition
var chapter

# Lagged council state — mirrors main.gd's instance vars (main.gd:42-47).
var prev_enf_budget: float = 0.0
var prev_maint_budget: float = 0.0
var prev_legal_budget: float = 0.0
var prev_eff: float = 1.0
var prev_im: float = 1.0
var year: int = 1
var season: int = 0
var _pending_chapter_start: String = ""
var last_event: Dictionary = {}
var chapter_flags: Dictionary = {}
# Chapter 4 "The Town Charter" permanent outcome lever (main.gd top-level scalar).
var charter_income_multiplier: float = 1.0

var trajectory: Array = []  # one snapshot+eval dict per completed season
var investment_counts: Dictionary = {}


func _init(rng_seed: int = 12345) -> void:
	fishery = FisheryScript.new()
	farm = FarmScript.new()
	town_budget = TownBudgetScript.new()
	forest = ForestScript.new()
	mine = MineScript.new()
	trust = TrustScript.new()
	satisfaction = SatisfactionScript.new()
	political_weight = PoliticalWeightScript.new()
	surplus_allocation = SurplusAllocScript.new()
	savings = SavingsScript.new()
	public_works = PublicWorksScript.new()
	debt = DebtScript.new()
	hotel = HotelScript.new()
	random_events = RandomEventsScript.new()
	random_events.rng.seed = rng_seed
	market = MarketScript.new()
	npc = NPCScript.new()
	committee_traits = TraitsScript.new()
	composition = CompositionScript.new(npc)
	chapter = ChapterScript.new()


func set_events_enabled(enabled: bool) -> void:
	events_enabled = enabled


# --- chapter setup (main.gd:208-210, 1448-1471) ---

func start_chapter(chapter_id: String) -> void:
	chapter.start_chapter(chapter_id, _build_chapter_snapshot(), chapter_flags)
	if chapter_id == "farm_solvency":
		savings.farm_savings = -40.0


func _build_chapter_snapshot() -> Dictionary:
	return {
		"trust": trust.trust,
		"reserve_fund": surplus_allocation.reserve_fund,
		"fishery_satisfaction": satisfaction.fish_satisfaction,
		"forest_satisfaction": satisfaction.forest_satisfaction,
		"mine_satisfaction": satisfaction.mine_satisfaction,
		"fish_stock": fishery.fish_stock,
		"forest_health": forest.tree_stock,
		"mine_open": mine.is_open,
		"repair_progress": mine.repair_progress,
		"mine_capacity": mine.mine_capacity,
		# Ch3/Ch4 keys (main.gd:1465-1469). env_quality mirrors HotelModel FOREST/FISH weights (0.6/0.4).
		"hotel_active": hotel.tourism_active,
		"hotel_construction": hotel.construction_progress,
		"env_quality": (0.6 * (forest.tree_stock / forest.carrying_capacity) + 0.4 * (fishery.fish_stock / fishery.carrying_capacity)) if (forest.carrying_capacity > 0.0 and fishery.carrying_capacity > 0.0) else 0.0,
		"mine_local_seat": composition.has_local_on_committee("mine", npc),
		"all_savings_nonneg": (savings.farm_savings >= 0.0 and savings.fishery_savings >= 0.0 and savings.forest_savings >= 0.0 and savings.mine_savings >= 0.0 and savings.hotel_savings >= 0.0),
		"local_committee_seats": composition.count_local_committee_seats(npc),
		"fishery_rep_affection": composition.get_effective_affection("fishery", npc),
		"forest_rep_affection": composition.get_effective_affection("forest", npc),
		"mine_rep_affection": composition.get_effective_affection("mine", npc),
		"mayor_affection": composition.get_civic_effective_affection(npc),
		"investments_purchased": int(chapter.event_counts.get("investments_purchased", 0)),
		"public_works_purchased": int(chapter.event_counts.get("public_works_purchased", 0)),
		"farm_savings": savings.farm_savings,
		"soil_fertility": farm.soil_fertility,
	}


func _civic_aff() -> float:
	return composition.get_civic_effective_affection(npc)


# The chapter the player is effectively acting toward this season: if a transition is
# pending it will be consumed in this season's _realize_season, so strategies should
# already be playing the next chapter. Avoids an off-by-one on the first season of Ch1.
func effective_chapter_id() -> String:
	return _pending_chapter_start if _pending_chapter_start != "" else chapter.current_chapter_id


func _tourism_phase_active() -> bool:
	return mine.is_open and trust.trust >= HotelScript.TRUST_THRESHOLD


# --- player actions (main.gd:1005-1118) ---
# Token grammar: "work_farm", "extract_forest", "extract_fishery", "extract_mine",
# "visit_town", "visit_hotel", "visit:<npc_id>". Unknown / gated tokens are no-ops.

func apply_action(token: String) -> void:
	if token == "work_farm":
		farm.apply_labor_action()
	elif token == "extract_forest":
		var r: Dictionary = forest.apply_player_extract()
		savings.forest_savings += float(r.get("income", 0.0))
		trust.apply_player_action_delta(-EXTRACT_TRUST_COST)
	elif token == "extract_fishery":
		var r: Dictionary = fishery.apply_player_extract()
		savings.fishery_savings += float(r.get("income", 0.0))
		trust.apply_player_action_delta(-EXTRACT_TRUST_COST)
	elif token == "extract_mine":
		if not mine.is_open:
			return
		var r: Dictionary = mine.apply_player_extract()
		savings.mine_savings += float(r.get("income", 0.0))
		trust.apply_player_action_delta(-EXTRACT_TRUST_COST)
	elif token == "visit_town":
		trust.apply_player_action_delta(VISIT_TOWN_TRUST_GAIN)
	elif token == "visit_hotel":
		if not hotel.tourism_active:
			return
		var r: Dictionary = hotel.apply_player_visit()
		var cost: float = float(r.get("cost", 0.0))
		if savings.farm_savings < cost:
			return
		savings.farm_savings -= cost
		savings.hotel_savings += float(r.get("income", 0.0))
		trust.apply_player_action_delta(float(r.get("trust_delta", 0.0)))
	elif token.begins_with("visit:"):
		var npc_id: String = token.substr(6)
		npc.apply_visit(npc_id)
		chapter.record_event("visit", {"npc_id": npc_id})


# Attempt appointments declared in the strategy. Mirrors _on_appoint_pressed gating
# (main.gd:1423-1442): current trust + committee env score, can_appoint, one swap/committee.
func _try_appoints(plan: Array) -> void:
	var env: float = composition.env_score(fishery.fish_stock, fishery.carrying_capacity, forest.tree_stock, forest.carrying_capacity)
	for entry in plan:
		var npc_id: String = String(entry.get("npc_id", ""))
		var committee_id: String = String(entry.get("committee", ""))
		var seat_id: String = String(entry.get("seat_id", ""))
		var n: Dictionary = npc.get_npc(npc_id)
		if composition.can_appoint(n, committee_id, seat_id, trust.trust, env):
			composition.appoint(npc_id, committee_id, seat_id, npc)
			chapter.record_event("appointment", {"npc_id": npc_id, "committee_id": committee_id})


# --- the season (main.gd:241-483) ---

func run_season(strategy: Dictionary, season_actions: Array) -> Dictionary:
	for token in season_actions:
		apply_action(String(token))
	_realize_season(strategy)
	_council(strategy)
	var result: Dictionary = _apply_consequences(strategy)
	_advance_season()
	return result


func _council(strategy: Dictionary) -> void:
	# During Chapter 0 civic levers are locked (main.gd:1495-1496): no appoints, farm-only invests.
	var ch0: bool = chapter.is_active() and chapter.current_chapter_id == "farm_solvency"
	if not ch0:
		_try_appoints(strategy.get("appoint_plan", []))
	# Greedily spend the strategy's priority invest list, multiple passes so levels stack.
	var plan: Array = strategy.get("invest_plan", [])
	var chapter_plans: Dictionary = strategy.get("invest_plan_by_chapter", {})
	if chapter_plans.has(effective_chapter_id()):
		plan = chapter_plans[effective_chapter_id()]
	var limits: Dictionary = strategy.get("investment_limits", {})
	var progress: bool = true
	while progress:
		progress = false
		for up in plan:
			var name: String = String(up)
			if ch0 and not (name in FARM_INVESTS):
				continue
			if limits.has(name) and int(investment_counts.get(name, 0)) >= int(limits[name]):
				continue
			if invest(name):
				investment_counts[name] = int(investment_counts.get(name, 0)) + 1
				progress = true


func _eff_aff(rep: String) -> float:
	return composition.get_effective_affection(rep, npc) if rep != "" else 0.0


# Faithful port of _on_invest_pressed gating + effect dispatch (main.gd:686-735).
func invest(upgrade: String) -> bool:
	var t: float = trust.trust
	match upgrade:
		"mine_safety":
			if t < 50.0: return false
		"mine_expand":
			if t < 70.0 or mine.mine_capacity < 80.0 or _eff_aff("mine") < 60.0: return false
		"fishery_hatchery":
			if t < 70.0 or _eff_aff("fishery") < 60.0: return false
		"farm_expand_1":
			if t < 60.0: return false
		"farm_expand_2":
			if t < 70.0 or not savings.farm_expanded_1: return false
		"hotel_permit":
			if not mine.is_open or t < 60.0 or hotel.tourism_active: return false
		"specialty_crop":
			if t < 50.0 or farm.soil_fertility < 40.0: return false
		"premium_fishery":
			if not mine.is_open or t < 55.0 or fishery.fish_stock < 300.0: return false
		"hardwood_program":
			if not mine.is_open or t < 55.0 or forest.tree_stock < 400.0 or _eff_aff("forest") < 60.0: return false
		"high_grade_ore":
			if not mine.is_open or t < 60.0 or mine.mine_capacity < 70.0: return false
	var rep: String = savings.UPGRADE_REP.get(upgrade, "")
	var aff: float = _eff_aff(rep)
	var result: Dictionary = savings.purchase(upgrade, t, aff)
	if not result["success"]:
		return false
	chapter.record_event("investment_purchased", {"investment_id": upgrade})
	match upgrade:
		"soil_restore": farm.soil_fertility = minf(100.0, farm.soil_fertility + result["effect"])
		"fish_restock": fishery.fish_stock = minf(fishery.carrying_capacity, fishery.fish_stock + result["effect"])
		"tree_replant": forest.tree_stock = minf(forest.carrying_capacity, forest.tree_stock + result["effect"])
		"mine_permit":
			mine.repair_progress = minf(100.0, mine.repair_progress + result["effect"])
			if mine.repair_progress >= 100.0:
				mine.is_open = true
				mine.mine_capacity = minf(100.0, mine.capacity_ceiling)
		"mine_shore": mine.mine_capacity = minf(mine.capacity_ceiling, mine.mine_capacity + result["effect"])
		"mine_expand": mine.base_income = 180.0
		"fishery_hatchery": fishery.stock_floor = 100.0
		"forest_lookout": forest.fire_damage_fraction = 0.25
		"farm_expand_1": farm.base_yield = 140.0
		"farm_expand_2": farm.base_yield = 180.0
		"hotel_permit":
			hotel.construction_progress = minf(100.0, hotel.construction_progress + result["effect"])
			if hotel.construction_progress >= 100.0:
				hotel.tourism_active = true
	return true


func _advance_season() -> void:
	season = (season + 1) % 4
	if season == 0:
		year += 1
	# Prices for the coming season, as in main.gd _on_button_pressed(). Without events they stay at 1.
	if events_enabled:
		market.advance(random_events.roll_prices(market.GOODS))
		fishery.fish_price = market.price("fish")
		forest.wood_price = market.price("timber")
		mine.ore_price = market.price("ore")
		farm.crop_price = market.price("produce")


func _realize_season(strategy: Dictionary) -> void:
	# main.gd:241-383
	if _pending_chapter_start != "":
		chapter.start_chapter(_pending_chapter_start, _build_chapter_snapshot(), chapter_flags)
		_pending_chapter_start = ""

	var institutional_multiplier: float = trust.get_multiplier()
	var nature_health: float = (fishery.fish_stock + forest.tree_stock) / (fishery.carrying_capacity + forest.carrying_capacity)

	var ev: Dictionary = {"active": false, "name": "Calm Season", "flavor": "No notable events.", "effects": RandomEventsScript.neutral_effects()}
	if events_enabled:
		ev = random_events.roll_season(season, {
			"mine_open": mine.is_open,
			"repair_progress": mine.repair_progress,
			"hotel_active": hotel.tourism_active,
			"hotel_construction": hotel.construction_progress,
			"year": year,
		})
	last_event = ev
	var ef: Dictionary = ev["effects"]
	fishery.fish_stock = clampf(fishery.fish_stock + float(ef["fish_stock_delta"]), 0.0, fishery.carrying_capacity)
	if mine.is_open:
		mine.mine_capacity = clampf(mine.mine_capacity + float(ef["mine_capacity_delta"]), 0.0, mine.capacity_ceiling)
	else:
		mine.repair_progress = clampf(mine.repair_progress + float(ef["mine_repair_delta"]), 0.0, 100.0)
	if not hotel.tourism_active:
		hotel.construction_progress = clampf(hotel.construction_progress + float(ef["hotel_construction_delta"]), 0.0, hotel.CONSTRUCTION_COST)
	surplus_allocation.reserve_fund += float(ef["reserve_delta"])

	var hotel_budget_in: float = prev_legal_budget * prev_eff if _tourism_phase_active() else 0.0
	var hotel_result = hotel.update_year(
		trust.trust, hotel_budget_in, institutional_multiplier,
		fishery.fish_stock, fishery.carrying_capacity,
		forest.tree_stock, forest.carrying_capacity,
		float(ef["hotel_income_mult"])
	)

	var s_farm_recovery_boost: float  = 1.5  if season == 0 else 0.0
	var s_farm_yield_mult: float      = 0.60 if season == 3 else 1.0
	var s_fish_extra_restock: float   = 4.0  if season == 3 else 0.0
	var s_fish_income_mult: float     = 1.10 if season == 2 else 1.0
	var s_forest_fire_pressure: float = 0.05 if season == 1 else 0.0
	var s_forest_income_mult: float   = 1.05 if season == 2 else 1.0

	s_farm_recovery_boost  += float(ef["farm_recovery_boost"])
	s_farm_yield_mult      *= float(ef["farm_yield_mult"])
	s_fish_extra_restock   += float(ef["fish_extra_restock"])
	s_fish_income_mult     *= float(ef["fishery_income_mult"])
	s_forest_fire_pressure += float(ef["forest_fire_pressure"])
	s_forest_income_mult   *= float(ef["forest_income_mult"])

	fishery.premium_unlocked = savings.premium_fishery_unlocked
	forest.hardwood_unlocked = savings.hardwood_program_unlocked
	mine.high_grade_unlocked = savings.high_grade_ore_unlocked
	var specialty_share: float = 0.0  # no specialty slider in headless sim
	var fish_profile: Dictionary = composition.get_committee_profile("fishery", npc, committee_traits)
	var forest_profile: Dictionary = composition.get_committee_profile("forest", npc, committee_traits)
	var mine_profile: Dictionary = composition.get_committee_profile("mine", npc, committee_traits)
	var fish_eff_aff: float = composition.get_effective_affection("fishery", npc)
	var forest_eff_aff: float = composition.get_effective_affection("forest", npc)
	var mine_eff_aff: float = composition.get_effective_affection("mine", npc)

	var fish_result = fishery.update_year(satisfaction.fish_satisfaction, trust.trust, prev_enf_budget * prev_eff, institutional_multiplier, savings.fishery_hab_level, savings.fishery_enf_level, hotel_result["illegal_pressure"], s_fish_extra_restock, s_fish_income_mult, savings.fishery_gear_level, float(ef["fishery_premium_mult"]), fish_profile)
	var farm_result = farm.update_year(_slider(strategy, "crop_intensity", 0.5), _slider(strategy, "fertilizer", 0.0), savings.farm_fert_level, savings.farm_rec_level, s_farm_recovery_boost, s_farm_yield_mult, specialty_share)
	var forest_result = forest.update_year(satisfaction.forest_satisfaction, trust.trust, institutional_multiplier, savings.forest_seed_level, s_forest_income_mult, savings.forest_eff_level, float(ef["forest_premium_mult"]), forest_profile)
	var mine_result = mine.update_year(prev_legal_budget * prev_eff, institutional_multiplier, savings.mine_tech_level, savings.mine_auto_level, savings.mine_safety_level, satisfaction.mine_satisfaction, trust.trust, float(ef["mine_premium_mult"]), mine_profile)

	var sav_result = savings.update_year(farm_result["income"] * prev_im, fish_result["income"] * prev_im, forest_result["income"] * prev_im, mine_result["income"] * prev_im, hotel_result["tourism_income"] * prev_im, fish_eff_aff, forest_eff_aff, mine_eff_aff)

	var debt_result = debt.apply_debt(
		savings.farm_savings, savings.fishery_savings, savings.forest_savings,
		savings.mine_savings, surplus_allocation.reserve_fund
	)
	savings.farm_savings            += debt_result["farm_interest"]
	savings.fishery_savings         += debt_result["fishery_interest"]
	savings.forest_savings          += debt_result["forest_interest"]
	savings.mine_savings            += debt_result["mine_interest"]
	surplus_allocation.reserve_fund += debt_result["town_interest"]
	sav_result["farm_savings"]    = savings.farm_savings
	sav_result["fishery_savings"] = savings.fishery_savings
	sav_result["forest_savings"]  = savings.forest_savings
	sav_result["mine_savings"]    = savings.mine_savings

	var current_total_income: float = (
		maxf(0.0, sav_result["farm_net"]) + maxf(0.0, sav_result["fishery_net"]) +
		maxf(0.0, sav_result["forest_net"]) + maxf(0.0, sav_result["mine_net"]) +
		maxf(0.0, hotel_result["tourism_income"])
	)
	# main.gd:326-329 — Chapter 4 outcome permanently scales the tax base (1.0 until Ch4 resolves).
	var taxable_income: float = current_total_income * charter_income_multiplier
	var budget_result = town_budget.update_year(taxable_income, trust.trust)
	var pol_result = political_weight.compute_allocations(
		fish_result["income"], forest_result["income"], mine_result["income"], farm_result["income"],
		satisfaction.fish_satisfaction, satisfaction.forest_satisfaction, satisfaction.mine_satisfaction,
		budget_result["tax_revenue"], trust.trust
	)

	pending = {
		"fish_result": fish_result,
		"farm_result": farm_result,
		"forest_result": forest_result,
		"mine_result": mine_result,
		"hotel_result": hotel_result,
		"sav_result": sav_result,
		"debt_result": debt_result,
		"budget_result": budget_result,
		"pol_result": pol_result,
		"ef": ef,
		"institutional_multiplier": institutional_multiplier,
		"nature_health": nature_health,
		"extra_fire_pressure": hotel_result["fire_pressure"] + s_forest_fire_pressure,
	}


var pending: Dictionary = {}


func _apply_consequences(strategy: Dictionary) -> Dictionary:
	# main.gd:385-483
	var p: Dictionary = pending
	if p.is_empty():
		return {}
	var legal_active: bool = (not mine.is_open) or _tourism_phase_active()
	var pol_result: Dictionary = p["pol_result"]
	var share_overrides: Dictionary = strategy.get("share_overrides_by_chapter", {}).get(effective_chapter_id(), {})
	var alloc_result = surplus_allocation.allocate_surplus(
		pol_result["enforcement_budget"], pol_result["maintenance_budget"], pol_result["legal_budget"],
		pol_result["surplus"],
		float(share_overrides.get("enf_share", _slider(strategy, "enf_share", 0.0))),
		float(share_overrides.get("maint_share", _slider(strategy, "maint_share", 0.5))),
		(float(share_overrides.get("legal_share", _slider(strategy, "legal_share", 0.0))) if legal_active else 0.0),
		float(share_overrides.get("reserve_share", _slider(strategy, "reserve_share", 0.5)))
	)

	var pw = public_works.get_effects(alloc_result["maintenance_budget"], p["nature_health"])
	var eff: float = pw["budget_efficiency"]
	var im: float = pw["income_multiplier"]

	var fire_roll: Dictionary = forest.roll_fire(
		alloc_result["maintenance_budget"] * eff, p["institutional_multiplier"],
		savings.forest_fire_level, p["extra_fire_pressure"]
	)
	var forest_result: Dictionary = p["forest_result"]
	forest_result["fire_event"] = fire_roll["fire_event"]
	forest_result["tree_stock"] = fire_roll["tree_stock"]

	var fish_result: Dictionary = p["fish_result"]
	var ef: Dictionary = p["ef"]
	var debt_result: Dictionary = p["debt_result"]
	var budget_result: Dictionary = p["budget_result"]

	var trust_result = trust.update_year(
		pol_result["surplus"],
		fish_result["collapse"],
		forest_result["fire_event"],
		fish_result["fish_stock"],
		fishery.carrying_capacity,
		forest_result["tree_stock"],
		forest.carrying_capacity,
		pw["trust_bonus"],
		_civic_aff()
	)
	var committee_trust_delta: float = 0.0
	for cid in composition.COMMITTEES:
		var prof: Dictionary = composition.get_committee_profile(cid, npc, committee_traits)
		committee_trust_delta += float(prof.get("trust_delta_per_season", 0.0))
	trust.trust = clampf(trust.trust + debt_result["trust_delta"] + float(ef["trust_delta"]) + committee_trust_delta, 0.0, 100.0)

	var mine_result: Dictionary = p["mine_result"]
	satisfaction.update_year(
		fish_result["income"], forest_result["income"], mine_result["income"],
		budget_result["tax_rate"],
		fish_result["collapse"], forest_result["fire_event"],
		fish_result["fish_stock"], fishery.carrying_capacity,
		forest_result["tree_stock"], forest.carrying_capacity,
		mine_result["is_open"], mine_result["mine_capacity"], mine_result["repair_progress"],
		trust.trust,
		pw["community_hall_active"]
	)
	var event_sat_delta: float = float(ef["committee_satisfaction_delta"])
	satisfaction.fish_satisfaction   = clampf(satisfaction.fish_satisfaction   + debt_result["fish_sat_delta"] + event_sat_delta,   0.0, 100.0)
	satisfaction.forest_satisfaction = clampf(satisfaction.forest_satisfaction + debt_result["forest_sat_delta"] + event_sat_delta, 0.0, 100.0)
	satisfaction.mine_satisfaction   = clampf(satisfaction.mine_satisfaction   + debt_result["mine_sat_delta"] + event_sat_delta,   0.0, 100.0)

	prev_enf_budget = alloc_result["enforcement_budget"]
	prev_maint_budget = alloc_result["maintenance_budget"]
	prev_legal_budget = alloc_result["legal_budget"]
	prev_eff = eff
	prev_im = im

	var snapshot: Dictionary = _build_chapter_snapshot()
	var chapter_result: Dictionary = chapter.on_season_end(snapshot)
	_apply_chapter_result(chapter_result)
	pending = {}
	composition.reset_swaps()

	var entry: Dictionary = snapshot.duplicate(true)
	entry["year"] = year
	entry["season"] = season
	entry["chapter_status"] = chapter.status
	entry["chapter_id_at_eval"] = String(chapter_result.get("chapter_id", chapter.current_chapter_id))
	entry["chapter_finished"] = bool(chapter_result.get("chapter_finished", false))
	entry["outcome"] = String(chapter_result.get("outcome", "none"))
	entry["fire_event"] = bool(forest_result["fire_event"])
	entry["fish_collapse"] = bool(fish_result["collapse"])
	entry["event_name"] = String(last_event.get("name", ""))
	entry["cand_aff"] = npc.get_affection("fishery_local_steward")  # courtship progress for the usual appoint target
	entry["forest_fire_level"] = savings.forest_fire_level
	trajectory.append(entry)
	return chapter_result


func _apply_chapter_result(result: Dictionary) -> void:
	# main.gd:1474-1492
	if not bool(result.get("chapter_finished", false)):
		return
	var delta: float = float(result.get("trust_delta", 0.0))
	trust.trust = clampf(trust.trust + delta, 0.0, 100.0)
	var f: Dictionary = result.get("flags", {})
	for k in f:
		chapter_flags[k] = f[k]
	var finished_chapter_id: String = String(result.get("chapter_id", ""))
	if finished_chapter_id == "farm_solvency":
		var outcome: String = String(result.get("outcome", ""))
		var mayor_delta: float = 0.0
		match outcome:
			"success": mayor_delta = 5.0
			"partial": mayor_delta = 2.0
			_: mayor_delta = 0.0
		if mayor_delta != 0.0:
			npc.apply_affection_delta("civic_mayor", mayor_delta)
		_pending_chapter_start = "emergency_caretaker"
	elif finished_chapter_id == "emergency_caretaker":
		# main.gd:1497-1499 — fail-forward: Ch2 starts regardless of the Ch1 outcome.
		_pending_chapter_start = "mine_reopening"
	elif finished_chapter_id == "mine_reopening":
		# main.gd:1506-1512
		var ceiling: float = float(result.get("mine_ceiling", 0.0))
		if ceiling > 0.0:
			mine.apply_shoestring(ceiling)
		# Fail-forward: Ch3 starts regardless of the mine's outcome.
		_pending_chapter_start = "hotel_resort"
	elif finished_chapter_id == "hotel_resort":
		# main.gd:1513-1520
		var mult: float = float(result.get("hotel_demand_multiplier", 0.0))
		if mult > 0.0:
			if bool(result.get("hotel_force_open", false)):
				hotel.apply_budget_motel(mult)
			else:
				hotel.demand_multiplier = mult
		# Fail-forward: Ch4 (terminal charter review) starts regardless of the resort's outcome.
		_pending_chapter_start = "town_charter"
	elif finished_chapter_id == "town_charter":
		# main.gd:1521-1528 — terminal: apply the permanent income lever + reserve wipe; nothing chains.
		var charter_mult: float = float(result.get("charter_income_multiplier", 1.0))
		if charter_mult > 0.0:
			charter_income_multiplier = charter_mult
		if bool(result.get("charter_reserve_wipe", false)):
			surplus_allocation.reserve_fund = 0.0


func _slider(strategy: Dictionary, key: String, fallback: float) -> float:
	return float(strategy.get(key, fallback))

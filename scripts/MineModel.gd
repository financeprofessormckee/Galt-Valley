class_name MineModel
extends RefCounted

var repair_progress: float = 0.0
var is_open: bool = false
var mine_capacity: float = 0.0
# Permanent cap set by Chapter 2's fail-forward outcomes ("Shoestring Mine"); 100 = uncapped.
var capacity_ceiling: float = 100.0

var repair_efficiency: float = 0.3
var base_income: float = 150.0
var maintenance_sensitivity: float = 0.5
var prev_income: float = 0.0
var prev_prev_income: float = 0.0
var high_grade_unlocked: bool = false

const DEPRECIATION_RATE: float = 4.0
const MAINTENANCE_EFFICIENCY: float = 0.5
const MAINTENANCE_TARGET: float = 100.0

var ore_price: float = 1.0

const BASE_PREM     := 0.15
const ALPHA_PREM    := 0.40
const BETA_PREM     := 0.30
const GAMMA_PREM    := 0.30
const MAX_PREM      := 0.80
const PREMIUM_INCOME_MULT: float = 1.8
const PREMIUM_DEPR_MULT:   float = 0.6   # added depreciation fraction at premium=1
const PREMIUM_CAP_HIGH: float = 70.0
const PREMIUM_CAP_LOW:  float = 40.0

const PLAYER_EXTRACT_CAPACITY: float = 2.0
const PLAYER_EXTRACT_PRICE:    float = 25.0

func apply_player_extract() -> Dictionary:
	if not is_open:
		return {"stock_delta": 0.0, "income": 0.0}
	var amount: float = minf(PLAYER_EXTRACT_CAPACITY, mine_capacity)
	mine_capacity -= amount
	var income: float = (amount / PLAYER_EXTRACT_CAPACITY) * PLAYER_EXTRACT_PRICE * ore_price
	return {"stock_delta": amount, "income": income}

func apply_shoestring(ceiling: float) -> void:
	# Chapter 2 fail-forward: the conglomerate walks; a scaled-back operation opens anyway.
	capacity_ceiling = ceiling
	repair_progress = 100.0
	is_open = true
	mine_capacity = ceiling if mine_capacity <= 0.0 else minf(mine_capacity, ceiling)

func update_year(legal_budget: float, institutional_multiplier: float, tech_level: int = 0, auto_level: int = 0, safety_level: int = 0, mine_satisfaction: float = 50.0, trust: float = 50.0, premium_event_mult: float = 1.0, committee_profile: Dictionary = {}) -> Dictionary:
	var income: float = 0.0
	var staple_income: float = 0.0
	var premium_income: float = 0.0
	var premium_share: float = 0.0

	if not is_open:
		var effective_legal: float = legal_budget * institutional_multiplier
		repair_progress = clampf(repair_progress + repair_efficiency * effective_legal, 0.0, 100.0)
		if repair_progress >= 100.0:
			is_open = true
			mine_capacity = minf(100.0, capacity_ceiling)
	else:
		if high_grade_unlocked:
			var income_delta_norm := 0.0
			if prev_prev_income > 0.0:
				income_delta_norm = (prev_income - prev_prev_income) / prev_prev_income
			var income_pressure := maxf(0.0, -income_delta_norm)
			var dissat_pressure := (100.0 - mine_satisfaction) / 100.0
			var trust_restraint := trust / 100.0
			var ext_bias := float(committee_profile.get("extraction_bias_pp", 0.0)) / 100.0
			premium_share = clampf(BASE_PREM + ALPHA_PREM * income_pressure + BETA_PREM * dissat_pressure - GAMMA_PREM * trust_restraint + ext_bias, 0.0, MAX_PREM)
		var capacity_throttle: float = 0.0
		if mine_capacity >= PREMIUM_CAP_HIGH:
			capacity_throttle = 1.0
		elif mine_capacity > PREMIUM_CAP_LOW:
			capacity_throttle = (mine_capacity - PREMIUM_CAP_LOW) / (PREMIUM_CAP_HIGH - PREMIUM_CAP_LOW)
		var effective_premium_share: float = premium_share * capacity_throttle

		var effective_depreciation: float = maxf(2.5, DEPRECIATION_RATE - 0.5 * safety_level) * (1.0 + PREMIUM_DEPR_MULT * effective_premium_share)
		mine_capacity -= effective_depreciation
		var capacity_gap: float = minf(MAINTENANCE_TARGET, capacity_ceiling) - mine_capacity
		var maintenance_spending: float = capacity_gap * maintenance_sensitivity if capacity_gap > 0.0 else 0.0
		var current_efficiency: float = MAINTENANCE_EFFICIENCY + 0.15 * auto_level
		mine_capacity = clampf(mine_capacity + maintenance_spending * current_efficiency, 0.0, capacity_ceiling)
		var effective_base_income: float = base_income + 10.0 * tech_level
		var base_capacity_income: float = effective_base_income * (mine_capacity / 100.0) * ore_price
		staple_income  = base_capacity_income * (1.0 - effective_premium_share)
		premium_income = base_capacity_income * effective_premium_share * PREMIUM_INCOME_MULT * premium_event_mult
		var gross_income: float = staple_income + premium_income
		income = maxf(gross_income - maintenance_spending, 0.0)
	prev_prev_income = prev_income
	prev_income = income

	return {
		"repair_progress": repair_progress,
		"is_open": is_open,
		"income": income,
		"staple_income": staple_income,
		"premium_income": premium_income,
		"premium_share": premium_share,
		"mine_capacity": mine_capacity,
	}

func serialize() -> Dictionary:
	return {"repair_progress": repair_progress, "is_open": is_open, "mine_capacity": mine_capacity, "capacity_ceiling": capacity_ceiling, "base_income": base_income, "prev_income": prev_income, "prev_prev_income": prev_prev_income, "high_grade_unlocked": high_grade_unlocked}

func deserialize(data: Dictionary) -> void:
	repair_progress = float(data.get("repair_progress", repair_progress))
	is_open = bool(data.get("is_open", is_open))
	mine_capacity = float(data.get("mine_capacity", mine_capacity))
	capacity_ceiling = float(data.get("capacity_ceiling", capacity_ceiling))
	base_income = float(data.get("base_income", base_income))
	prev_income = float(data.get("prev_income", prev_income))
	prev_prev_income = float(data.get("prev_prev_income", prev_prev_income))
	high_grade_unlocked = bool(data.get("high_grade_unlocked", high_grade_unlocked))

class_name HotelModel
extends RefCounted

var tourism_active: bool = false
var tourism_income: float = 0.0
var prev_tourism_income: float = 0.0
var construction_progress: float = 0.0
var base_demand: float = 120.0
# Chapter 3 outcome: permanent multiplier on tourism income. 1.0 = default; the luxury
# eco-resort success boosts it, the "Budget Motel" fail-forward slashes it. Set by main.gd
# from the chapter outcome (the model never mutates other systems).
var demand_multiplier: float = 1.0

const TRUST_THRESHOLD: float = 60.0
const CONSTRUCTION_COST: float = 100.0
const CONSTRUCTION_EFFICIENCY: float = 0.5
const TOURISM_INCOME_CAP: float = 20.0
const TOURISM_INCOME_PER_DOLLAR: float = 0.01
const BASE_TOURISM_DEMAND: float = 120.0
const FOREST_WEIGHT: float = 0.6
const FISH_WEIGHT: float = 0.4
const FIRE_PRESSURE: float = 0.02
const ILLEGAL_PRESSURE: float = 0.02

const PLAYER_VISIT_COST:   float = 30.0
const PLAYER_VISIT_INCOME: float = 30.0
const PLAYER_VISIT_TRUST:  float = 2.0

func apply_player_visit() -> Dictionary:
	if not tourism_active:
		return {"cost": 0.0, "income": 0.0, "trust_delta": 0.0}
	return {"cost": PLAYER_VISIT_COST, "income": PLAYER_VISIT_INCOME, "trust_delta": PLAYER_VISIT_TRUST}

func update_year(trust: float, hotel_budget: float, institutional_multiplier: float,
		fish_stock: float, fish_capacity: float,
		tree_stock: float, tree_capacity: float,
		income_multiplier: float = 1.0) -> Dictionary:
	if not tourism_active:
		if trust >= TRUST_THRESHOLD:
			construction_progress = minf(CONSTRUCTION_COST,
				construction_progress + hotel_budget * institutional_multiplier * CONSTRUCTION_EFFICIENCY)
		if construction_progress >= CONSTRUCTION_COST:
			tourism_active = true
		return {"tourism_active": tourism_active, "tourism_income": 0.0,
				"fire_pressure": 0.0, "illegal_pressure": 0.0,
				"construction_progress": construction_progress}
	var forest_ratio: float = tree_stock / tree_capacity if tree_capacity > 0.0 else 0.0
	var fish_ratio: float   = fish_stock / fish_capacity if fish_capacity > 0.0 else 0.0
	var env_quality: float  = FOREST_WEIGHT * forest_ratio + FISH_WEIGHT * fish_ratio
	var boost: float = 1.0 + minf(hotel_budget, TOURISM_INCOME_CAP) * TOURISM_INCOME_PER_DOLLAR
	prev_tourism_income = tourism_income
	tourism_income = base_demand * demand_multiplier * sqrt(env_quality) * (trust / 100.0) * boost * income_multiplier
	return {"tourism_active": true, "tourism_income": tourism_income,
			"fire_pressure": FIRE_PRESSURE, "illegal_pressure": ILLEGAL_PRESSURE,
			"construction_progress": CONSTRUCTION_COST}

# Chapter 3 fail-forward: the corporate luxury funding is pulled, so the love interest
# opens a downgraded operation anyway. Force-opens the hotel at a slashed demand,
# bypassing the normal trust>=60 construction gate (mirrors MineModel.apply_shoestring).
func apply_budget_motel(mult: float) -> void:
	tourism_active = true
	construction_progress = CONSTRUCTION_COST
	demand_multiplier = mult

func serialize() -> Dictionary:
	return {"tourism_active": tourism_active, "construction_progress": construction_progress, "base_demand": base_demand, "demand_multiplier": demand_multiplier, "prev_tourism_income": prev_tourism_income}

func deserialize(data: Dictionary) -> void:
	tourism_active = bool(data.get("tourism_active", tourism_active))
	construction_progress = float(data.get("construction_progress", construction_progress))
	base_demand = float(data.get("base_demand", base_demand))
	demand_multiplier = float(data.get("demand_multiplier", demand_multiplier))
	prev_tourism_income = float(data.get("prev_tourism_income", prev_tourism_income))

class_name FarmModel
extends RefCounted

var soil_fertility: float = 10.0
var base_yield: float = 100.0
var fertilizer_boost: float = 0.5
var depletion_rate: float = 4.0
var fertilizer_damage_rate: float = 3.0
var recovery_rate: float = 4.0
var crop_price: float = 1.0

const LABOR_SOIL_RATE: float = 2.0


func apply_labor_action() -> float:
	var delta: float = LABOR_SOIL_RATE * (1.0 - soil_fertility / 100.0)
	soil_fertility = clampf(soil_fertility + delta, 0.0, 100.0)
	return delta

const SPECIALTY_PRICE_HIGH: float = 2.0
const SPECIALTY_PRICE_LOW:  float = 0.5
const SPECIALTY_SOIL_HIGH:  float = 60.0
const SPECIALTY_SOIL_LOW:   float = 30.0
const SPECIALTY_WINTER_FACTOR: float = 0.333  # cuts specialty winter yield from 0.6 to ~0.20


func update_year(crop_intensity: float, fertilizer_use: float, fert_level: int = 0, rec_level: int = 0, recovery_boost: float = 0.0, yield_multiplier: float = 1.0, specialty_share: float = 0.0) -> Dictionary:
	var effective_fertility: float = soil_fertility / 100.0
	var base_crop_yield: float = base_yield * crop_intensity * effective_fertility \
		* (1.0 + fertilizer_use * fertilizer_boost) * yield_multiplier

	var specialty_price_mult: float = SPECIALTY_PRICE_LOW
	if soil_fertility >= SPECIALTY_SOIL_HIGH:
		specialty_price_mult = SPECIALTY_PRICE_HIGH
	elif soil_fertility > SPECIALTY_SOIL_LOW:
		var t: float = (soil_fertility - SPECIALTY_SOIL_LOW) / (SPECIALTY_SOIL_HIGH - SPECIALTY_SOIL_LOW)
		specialty_price_mult = SPECIALTY_PRICE_LOW + t * (SPECIALTY_PRICE_HIGH - SPECIALTY_PRICE_LOW)
	var winter_extra: float = SPECIALTY_WINTER_FACTOR if yield_multiplier < 1.0 else 1.0

	var staple_yield: float   = base_crop_yield * (1.0 - specialty_share)
	var premium_yield: float  = base_crop_yield * specialty_share * winter_extra
	var crop_yield: float     = staple_yield + premium_yield
	var staple_income: float  = staple_yield  * crop_price
	var premium_income: float = premium_yield * crop_price * specialty_price_mult
	var income: float         = staple_income + premium_income

	var depletion: float = depletion_rate * crop_intensity * (1.0 + specialty_share * 0.6)
	var effective_fert_damage_rate: float = maxf(0.6, 3.0 - 0.8 * fert_level)
	var fertilizer_damage: float = effective_fert_damage_rate * fertilizer_use * crop_intensity * (1.0 + specialty_share * 0.3)
	var recovery: float = (4.0 + 1.0 * rec_level + recovery_boost) * (1.0 - crop_intensity)

	soil_fertility = clampf(soil_fertility - depletion - fertilizer_damage + recovery, 0.0, 100.0)

	return {
		"soil_fertility": soil_fertility,
		"yield": crop_yield,
		"income": income,
		"staple_income": staple_income,
		"premium_income": premium_income,
		"specialty_share": specialty_share,
		"depletion": depletion,
		"recovery": recovery,
	}

func serialize() -> Dictionary:
	return {"soil_fertility": soil_fertility, "base_yield": base_yield}

func deserialize(data: Dictionary) -> void:
	soil_fertility = float(data.get("soil_fertility", soil_fertility))
	base_yield = float(data.get("base_yield", base_yield))

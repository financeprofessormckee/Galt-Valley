class_name RandomEventsModel
extends RefCounted

var rng := RandomNumberGenerator.new()
var history: Array = []  # last HISTORY_MAX entries: {year, season, name, flavor}

const HISTORY_MAX: int = 6
const CALM_WEIGHT: int = 25

# Seasons: 0=Spring 1=Summer 2=Fall 3=Winter. Empty "seasons" means any.
# requires: "" | "mine_open" | "hotel_active" | "mine_repairing" | "hotel_building"
# effects keys (merged multiplicatively for *_mult, additively for *_delta / _boost / _restock / _pressure):
#   farm_yield_mult, farm_recovery_boost, fish_extra_restock, fishery_income_mult,
#   forest_fire_pressure, forest_income_mult, hotel_income_mult,
#   fish_stock_delta, mine_capacity_delta, mine_repair_delta, hotel_construction_delta,
#   committee_satisfaction_delta, trust_delta, reserve_delta
const EVENTS: Array = [
	{"id": "drought",         "name": "Drought",            "seasons": [0, 1], "weight": 8, "requires": "",
	 "effects": {"farm_yield_mult": 0.5},
	 "flavor": "Crops wither under a dry sky."},
	{"id": "bumper_crop",     "name": "Bumper Crop",        "seasons": [0],    "weight": 6, "requires": "",
	 "effects": {"farm_recovery_boost": 2.0, "farm_yield_mult": 1.2},
	 "flavor": "Fields come in lush and heavy."},
	{"id": "early_frost",     "name": "Early Frost",        "seasons": [2],    "weight": 6, "requires": "",
	 "effects": {"farm_yield_mult": 0.7},
	 "flavor": "Frost arrives before the last harvest."},
	{"id": "fish_disease",    "name": "Fish Disease",       "seasons": [],     "weight": 7, "requires": "",
	 "effects": {"fish_stock_delta": -25.0, "fishery_premium_mult": 0.5},
	 "flavor": "A parasitic bloom thins the shoals."},
	{"id": "bumper_fish",     "name": "Bumper Fish Run",    "seasons": [0],    "weight": 7, "requires": "",
	 "effects": {"fish_extra_restock": 30.0},
	 "flavor": "An unusually strong spawning run."},
	{"id": "fish_price_up",   "name": "Fish Price Spike",   "seasons": [],     "weight": 5, "requires": "",
	 "effects": {"fishery_income_mult": 1.3},
	 "flavor": "Regional shortage lifts dock prices."},
	{"id": "fish_price_down", "name": "Fish Price Crash",   "seasons": [],     "weight": 1, "requires": "",
	 "effects": {"fishery_income_mult": 0.7},
	 "flavor": "Imported fish flood the market."},
	{"id": "dry_lightning",   "name": "Dry Lightning",      "seasons": [1],    "weight": 6, "requires": "",
	 "effects": {"forest_fire_pressure": 0.15, "forest_premium_mult": 0.5},
	 "flavor": "Storm cells pass without rain."},
	{"id": "timber_boom",     "name": "Timber Boom",        "seasons": [2],    "weight": 5, "requires": "",
	 "effects": {"forest_income_mult": 1.25},
	 "flavor": "Mill orders surge; lumber fetches a premium."},
	{"id": "mine_cave_in",    "name": "Mine Cave-in",       "seasons": [],     "weight": 6, "requires": "mine_open",
	 "effects": {"mine_capacity_delta": -10.0, "mine_premium_mult": 0.5},
	 "flavor": "A section of the shaft collapses."},
	{"id": "tourism_surge",   "name": "Tourism Surge",      "seasons": [1],    "weight": 5, "requires": "hotel_active",
	 "effects": {"hotel_income_mult": 1.5},
	 "flavor": "Word-of-mouth brings a wave of visitors."},
	{"id": "tourism_slump",   "name": "Tourism Slump",      "seasons": [1],    "weight": 5, "requires": "hotel_active",
	 "effects": {"hotel_income_mult": 0.5},
	 "flavor": "Regional travel falls off sharply."},
	{"id": "scandal",         "name": "Corruption Scandal", "seasons": [],     "weight": 4, "requires": "",
	 "effects": {"trust_delta": -5.0},
	 "flavor": "A kickback story runs in the weekly."},
	{"id": "bequest",         "name": "Civic Bequest",      "seasons": [],     "weight": 3, "requires": "",
	 "effects": {"reserve_delta": 200.0},
	 "flavor": "An old rancher leaves the town a gift."},
	{"id": "legal_setback",   "name": "Legal Setback",      "seasons": [2, 3], "weight": 1, "requires": "mine_repairing",
	 "effects": {"mine_repair_delta": -8.0},
	 "flavor": "A filing challenge sends the mine's approval back to committee."},
	{"id": "resort_setback",  "name": "Resort Setback",     "seasons": [1, 2], "weight": 1, "requires": "hotel_building",
	 "effects": {"hotel_construction_delta": -3.0},
	 "flavor": "A contractor walks off the resort site after a costly delay."},
	{"id": "resort_windfall",  "name": "Resort Windfall",     "seasons": [0, 3], "weight": 3, "requires": "hotel_building",
	 "effects": {"hotel_construction_delta": 18.0},
	 "flavor": "A donated prefab shipment puts the resort build ahead of schedule."},
	{"id": "committee_walkout", "name": "Committee Walkout", "seasons": [], "weight": 4, "requires": "hotel_active",
	 "effects": {"committee_satisfaction_delta": -2.0, "trust_delta": -10.0},
	 "flavor": "Frustrated committee members walk out of the council chamber."},
	{"id": "civic_grant",      "name": "Civic Grant",         "seasons": [0, 2], "weight": 4, "requires": "",
	 "effects": {"reserve_delta": 120.0},
	 "flavor": "A regional grant arrives for the valley's recovery work."},
]

func _init() -> void:
	rng.randomize()

static func neutral_effects() -> Dictionary:
	return {
		"farm_yield_mult": 1.0,
		"farm_recovery_boost": 0.0,
		"fish_extra_restock": 0.0,
		"fishery_income_mult": 1.0,
		"forest_fire_pressure": 0.0,
		"forest_income_mult": 1.0,
		"hotel_income_mult": 1.0,
		"fishery_premium_mult": 1.0,
		"forest_premium_mult": 1.0,
		"mine_premium_mult": 1.0,
		"fish_stock_delta": 0.0,
		"mine_capacity_delta": 0.0,
		"mine_repair_delta": 0.0,
		"hotel_construction_delta": 0.0,
		"committee_satisfaction_delta": 0.0,
		"trust_delta": 0.0,
		"reserve_delta": 0.0,
	}

func _eligible(ev: Dictionary, season: int, state: Dictionary) -> bool:
	var seasons: Array = ev["seasons"]
	if seasons.size() > 0 and not (season in seasons):
		return false
	var req: String = ev["requires"]
	if req == "mine_open" and not state.get("mine_open", false):
		return false
	if req == "mine_repairing" and state.get("mine_open", false):
		return false
	if req == "mine_repairing" and float(state.get("repair_progress", 0.0)) <= 0.0:
		return false
	if req == "hotel_active" and not state.get("hotel_active", false):
		return false
	if req == "hotel_building" and state.get("hotel_active", false):
		return false
	if req == "hotel_building" and float(state.get("hotel_construction", 0.0)) <= 0.0:
		return false
	return true

func roll_season(season: int, state: Dictionary) -> Dictionary:
	var pool: Array = []
	var total: int = CALM_WEIGHT
	for ev in EVENTS:
		if _eligible(ev, season, state):
			pool.append(ev)
			total += int(ev["weight"])
	var pick: int = rng.randi_range(0, total - 1)
	var acc: int = CALM_WEIGHT
	var effects: Dictionary = neutral_effects()
	var result := {"active": false, "name": "Calm Season", "flavor": "No notable events.", "effects": effects}
	if pick >= acc:
		for ev in pool:
			acc += int(ev["weight"])
			if pick < acc:
				for k in ev["effects"].keys():
					effects[k] = ev["effects"][k]
				result["active"] = true
				result["name"] = ev["name"]
				result["flavor"] = ev["flavor"]
				break
	var year_val: int = int(state.get("year", 0))
	history.append({"year": year_val, "season": season, "name": result["name"], "flavor": result["flavor"]})
	if history.size() > HISTORY_MAX:
		history.pop_front()
	return result

# One number from -1 to 1 for each good. Drawn from a side stream seeded by the event
# stream's position, so prices neither change which events come nor need saving.
func roll_prices(goods: Array) -> Dictionary:
	var side := RandomNumberGenerator.new()
	side.seed = hash("prices %d" % rng.state)
	var rolls: Dictionary = {}
	for good in goods:
		rolls[good] = side.randf_range(-1.0, 1.0)
	return rolls

func serialize() -> Dictionary:
	# rng.state is a 64-bit value; store as String to avoid JSON float precision loss.
	return {"rng_state": str(rng.state), "history": history.duplicate(true)}

func deserialize(data: Dictionary) -> void:
	if data.has("rng_state"):
		rng.state = int(str(data["rng_state"]))
	history = (data.get("history", [])).duplicate(true)

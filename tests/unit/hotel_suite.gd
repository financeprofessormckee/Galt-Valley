extends RefCounted

const HotelModelScript = preload("res://scripts/HotelModel.gd")


func run(h) -> Dictionary:
	h.begin("hotel")

	# demand_multiplier scales tourism income linearly (Chapter 3 luxury boost / motel slash).
	var base = HotelModelScript.new()
	base.tourism_active = true
	base.demand_multiplier = 1.0
	var r_base: Dictionary = base.update_year(100.0, 0.0, 1.0, 500.0, 1000.0, 500.0, 1000.0)
	var income_base: float = float(r_base["tourism_income"])
	h.assert_gt("hotel income positive at x1.0", income_base, 0.0)

	var motel = HotelModelScript.new()
	motel.tourism_active = true
	motel.demand_multiplier = 0.4
	var r_motel: Dictionary = motel.update_year(100.0, 0.0, 1.0, 500.0, 1000.0, 500.0, 1000.0)
	h.assert_close("motel income = 0.4 x base income", income_base * 0.4, float(r_motel["tourism_income"]))

	var luxury = HotelModelScript.new()
	luxury.tourism_active = true
	luxury.demand_multiplier = 1.25
	var r_lux: Dictionary = luxury.update_year(100.0, 0.0, 1.0, 500.0, 1000.0, 500.0, 1000.0)
	h.assert_close("luxury income = 1.25 x base income", income_base * 1.25, float(r_lux["tourism_income"]))

	# apply_budget_motel force-opens a never-built hotel at a slashed multiplier, and the
	# environmental pressures (fire/illegal) stay active regardless of the downgrade.
	var forced = HotelModelScript.new()
	h.assert_false("fresh hotel not active", forced.tourism_active)
	forced.apply_budget_motel(0.4)
	h.assert_true("apply_budget_motel force-opens", forced.tourism_active)
	h.assert_close("apply_budget_motel sets construction to cost", forced.CONSTRUCTION_COST, forced.construction_progress)
	h.assert_close("apply_budget_motel sets demand_multiplier", 0.4, forced.demand_multiplier)
	var r_forced: Dictionary = forced.update_year(100.0, 0.0, 1.0, 500.0, 1000.0, 500.0, 1000.0)
	h.assert_close("motel fire_pressure still 0.02", 0.02, float(r_forced["fire_pressure"]))
	h.assert_close("motel illegal_pressure still 0.02", 0.02, float(r_forced["illegal_pressure"]))

	# serialize/deserialize round-trips demand_multiplier; missing key defaults to 1.0.
	var src = HotelModelScript.new()
	src.tourism_active = true
	src.demand_multiplier = 1.25
	var dst = HotelModelScript.new()
	dst.deserialize(src.serialize())
	h.assert_close("serialized demand_multiplier round-trips", 1.25, dst.demand_multiplier)
	var legacy = HotelModelScript.new()
	legacy.deserialize({"tourism_active": true, "construction_progress": 100.0, "base_demand": 120.0})
	h.assert_close("legacy save defaults demand_multiplier to 1.0", 1.0, legacy.demand_multiplier)

	return h.end()

extends RefCounted

const MarketScript = preload("res://scripts/MarketModel.gd")
const RandomEventsScript = preload("res://scripts/RandomEventsModel.gd")
const FisheryScript = preload("res://scripts/FisheryModel.gd")
const FarmScript = preload("res://scripts/FarmModel.gd")
const ForestScript = preload("res://scripts/ForestModel.gd")
const MineScript = preload("res://scripts/MineModel.gd")


func run(h) -> Dictionary:
	h.begin("market")
	var m = MarketScript.new()
	for good in MarketScript.GOODS:
		h.assert_close("starts at the usual price: " + good, 1.0, m.price(good))
	m.advance({"fish": 1.0, "timber": -1.0})
	h.assert_close("a full roll up adds the swing", 1.15, m.price("fish"))
	h.assert_close("a full roll down takes it off", 0.85, m.price("timber"))
	h.assert_close("no roll leaves the usual price", 1.0, m.price("ore"))
	h.assert_true("the line names the change", "Fish 115% (up from 100%)" in m.describe() and "Timber 85% (down from 100%)" in m.describe() and "Ore 100% (steady)" in m.describe())
	m.advance({})
	h.assert_close("prices drift back towards usual", 1.105, m.price("fish"))
	for i in range(50):
		m.advance({"fish": 1.0, "timber": -1.0})
	h.assert_close("prices stop at the ceiling", MarketScript.PRICE_MAX, m.price("fish"))
	h.assert_close("prices stop at the floor", MarketScript.PRICE_MIN, m.price("timber"))

	var loaded = MarketScript.new()
	loaded.deserialize(JSON.parse_string(JSON.stringify(m.serialize())))
	h.assert_eq("a save round-trips", m.describe(), loaded.describe())
	loaded.deserialize({})
	h.assert_close("an older save opens at the usual price", 1.0, loaded.price("fish"))

	# Rolls: in range, repeatable, different each season, and no effect on which events come.
	var with_prices = RandomEventsScript.new()
	var without = RandomEventsScript.new()
	with_prices.rng.seed = 7
	without.rng.seed = 7
	var seen: Dictionary = {}
	var sum: float = 0.0
	var in_range: bool = true
	var same_events: bool = true
	var repeatable: bool = true
	for i in range(400):
		var rolls: Dictionary = with_prices.roll_prices(MarketScript.GOODS)
		repeatable = repeatable and rolls == with_prices.roll_prices(MarketScript.GOODS)
		for good in rolls:
			in_range = in_range and absf(rolls[good]) <= 1.0
			sum += rolls[good]
		seen[rolls["fish"]] = true
		same_events = same_events and with_prices.roll_season(i % 4, {})["name"] == without.roll_season(i % 4, {})["name"]
	h.assert_true("rolls run from -1 to 1", in_range)
	h.assert_true("the same position gives the same rolls", repeatable)
	h.assert_eq("each season rolls anew", 400, seen.size())
	h.assert_in_range("rolls favour neither direction", sum / 1600.0, -0.06, 0.06)
	h.assert_true("prices do not change which events come", same_events)

	# What each sector sells follows its price, and nothing else about the season does.
	var usual: Dictionary = _season(1.0)
	var high: Dictionary = _season(1.2)
	for sector in usual:
		h.assert_close(sector + ": income follows the price", float(usual[sector][0]) * 1.2, float(high[sector][0]), 0.0001)
		h.assert_close(sector + ": the stock does not", float(usual[sector][1]), float(high[sector][1]))
	var fishery = FisheryScript.new()
	fishery.fish_price = 1.2
	h.assert_close("a catch sells at the market price", 14.4, float(fishery.apply_player_extract()["income"]))
	var forest = ForestScript.new()
	forest.wood_price = 1.2
	h.assert_close("cut timber sells at the market price", 14.4, float(forest.apply_player_extract()["income"]))
	var mine = MineScript.new()
	mine.is_open = true
	mine.mine_capacity = 50.0
	mine.ore_price = 1.2
	h.assert_close("dug ore sells at the market price", 30.0, float(mine.apply_player_extract()["income"]))
	return h.end()


# One season at a price: sector -> [gross income, stock afterwards].
func _season(price: float) -> Dictionary:
	var fishery = FisheryScript.new()
	fishery.fish_price = price
	var farm = FarmScript.new()
	farm.crop_price = price
	var forest = ForestScript.new()
	forest.wood_price = price
	var mine = MineScript.new()
	mine.is_open = true
	mine.mine_capacity = 90.0
	mine.ore_price = price
	var fish: Dictionary = fishery.update_year(50.0, 50.0, 0.0, 1.0)
	var crop: Dictionary = farm.update_year(0.5, 0.0)
	var wood: Dictionary = forest.update_year(50.0, 50.0, 1.0)
	var ore: Dictionary = mine.update_year(0.0, 1.0)
	return {
		"fishery": [fish["income"], fishery.fish_stock],
		"farm": [crop["income"], farm.soil_fertility],
		"forest": [wood["income"], forest.tree_stock],
		"mine": [float(ore["staple_income"]) + float(ore["premium_income"]), mine.mine_capacity],
	}

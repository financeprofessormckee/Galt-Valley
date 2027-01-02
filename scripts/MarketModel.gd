class_name MarketModel
extends RefCounted

# What the outside world pays for the valley's goods, as a multiple of the usual price.
# A price holds for a whole season, so the player sees it before choosing actions.
# The rolls come from RandomEventsModel.roll_prices(); there is no chance in here.

const GOODS: Array = ["fish", "timber", "ore", "produce"]
const GOOD_NAMES: Dictionary = {"fish": "Fish", "timber": "Timber", "ore": "Ore", "produce": "Produce"}
const PRICE_MIN: float = 0.7
const PRICE_MAX: float = 1.3
const SWING: float = 0.15  # the most one roll can move a price
const PULL:  float = 0.3   # share of the gap back to the usual price closed each season

var prices: Dictionary = {}
var last_prices: Dictionary = {}


func _init() -> void:
	for good in GOODS:
		prices[good] = 1.0
		last_prices[good] = 1.0


func price(good: String) -> float:
	return float(prices[good])


# rolls: good -> a number from -1 to 1.
func advance(rolls: Dictionary) -> Dictionary:
	last_prices = prices.duplicate()
	for good in GOODS:
		var old: float = price(good)
		prices[good] = clampf(old + PULL * (1.0 - old) + SWING * float(rolls.get(good, 0.0)), PRICE_MIN, PRICE_MAX)
	return prices.duplicate()


func describe() -> String:
	var parts: PackedStringArray = []
	for good in GOODS:
		var now: int = roundi(price(good) * 100.0)
		var before: int = roundi(float(last_prices[good]) * 100.0)
		var trend: String = "steady"
		if now > before:
			trend = "up from %d%%" % before
		elif now < before:
			trend = "down from %d%%" % before
		parts.append("%s %d%% (%s)" % [GOOD_NAMES[good], now, trend])
	return "Prices this season: " + "  |  ".join(parts)


func serialize() -> Dictionary:
	return {"prices": prices.duplicate(), "last_prices": last_prices.duplicate()}


# A save from before prices moved has neither key, and opens at the usual prices.
func deserialize(data: Dictionary) -> void:
	var saved: Dictionary = data.get("prices", {})
	var saved_last: Dictionary = data.get("last_prices", {})
	for good in GOODS:
		prices[good] = clampf(float(saved.get(good, 1.0)), PRICE_MIN, PRICE_MAX)
		last_prices[good] = clampf(float(saved_last.get(good, prices[good])), PRICE_MIN, PRICE_MAX)

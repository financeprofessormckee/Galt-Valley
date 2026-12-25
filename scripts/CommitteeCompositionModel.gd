class_name CommitteeCompositionModel
extends RefCounted

const COMMITTEES: Array = ["fishery", "forest", "mine"]
const CHAIR_WEIGHT: float = 2.0
const NORMAL_WEIGHT: float = 1.0

# Seat unlock thresholds. The town-trust gate was removed (2026-06): courting a local to
# affection >= 60 is the earned cost of an appointment, and gating the seat on trust too was
# redundant — worse, it created a chicken-and-egg in Chapter 1 (restoring a seat needs trust,
# but restoring the seat IS the objective). Local seats are now affection-gated only; the
# chair still requires ecological recovery (env >= 60) to model "full home rule once healthy".
const HOME_RULE_ENV: float = 0.60

# Effect-cap clamps (per MVPv6 § Committee Modifier Calculation).
const CAPS: Dictionary = {
	"extraction_bias_pp": Vector2(-12.0, 12.0),
	"resource_stress_restraint_pp": Vector2(0.0, 16.0),
	"income_pressure_response_pp": Vector2(0.0, 12.0),
	"worker_pressure_response_pp": Vector2(0.0, 12.0),
	"trust_restraint_pp": Vector2(0.0, 10.0),
	"trust_delta_per_season": Vector2(-1.0, 1.0),
	"mine_confidence_threshold_delta": Vector2(-10.0, 10.0),
	"mine_risk_delta_pp": Vector2(-10.0, 10.0),
}

var seats: Dictionary = {}  # committee_id -> Array[seat dict]
var _swaps_this_season: Dictionary = {"fishery": false, "forest": false, "mine": false}


func _init(npc_model = null) -> void:
	seats["fishery"] = _make_committee("fishery", "fishery_caretaker_chair", "fishery_caretaker_a", "fishery_caretaker_b")
	seats["forest"] = _make_committee("forest", "forest_caretaker_chair", "forest_caretaker_a", "forest_caretaker_b")
	seats["mine"] = _make_committee("mine", "mine_caretaker_chair", "mine_caretaker_a", "mine_caretaker_b")
	if npc_model != null:
		for cid in COMMITTEES:
			for seat in seats[cid]:
				if seat["occupant_npc_id"] != null:
					npc_model.set_seat(seat["occupant_npc_id"], seat["seat_id"])


func _make_committee(cid: String, chair_id: String, a_id: String, b_id: String) -> Array:
	return [
		{"seat_id": cid + "_chair", "label": "Emergency Chair", "occupant_npc_id": chair_id, "seat_weight": CHAIR_WEIGHT, "legal_owner": "state", "unlock_rule": "home_rule"},
		{"seat_id": cid + "_local_a", "label": "Local Charter Seat A", "occupant_npc_id": a_id, "seat_weight": NORMAL_WEIGHT, "legal_owner": "local", "unlock_rule": "first_local"},
		{"seat_id": cid + "_local_b", "label": "Local Charter Seat B", "occupant_npc_id": b_id, "seat_weight": NORMAL_WEIGHT, "legal_owner": "local", "unlock_rule": "second_local"},
	]


func get_seats(committee_id: String) -> Array:
	return seats.get(committee_id, [])


func get_seated_npc_ids(committee_id: String) -> Array:
	var out: Array = []
	for seat in get_seats(committee_id):
		if seat["occupant_npc_id"] != null:
			out.append(seat["occupant_npc_id"])
	return out


# town_trust is retained in the signature for API stability but no longer gates local seats.
func is_seat_unlocked(seat: Dictionary, _town_trust: float, env_score: float) -> bool:
	match String(seat.get("unlock_rule", "")):
		"first_local":
			return true
		"second_local":
			return true
		"home_rule":
			return env_score >= HOME_RULE_ENV
		_:
			return false


func can_appoint(npc: Dictionary, committee_id: String, seat_id: String, town_trust: float, env_score: float) -> bool:
	if npc.is_empty() or npc.get("npc_type", "") != "local":
		return false
	if float(npc.get("affection", 0.0)) < 60.0:
		return false
	if not (committee_id in npc.get("eligible_committees", [])):
		return false
	if _swaps_this_season.get(committee_id, false):
		return false
	for seat in get_seats(committee_id):
		if seat["seat_id"] == seat_id:
			return is_seat_unlocked(seat, town_trust, env_score)
	return false


func appoint(npc_id: String, committee_id: String, seat_id: String, npc_model) -> bool:
	for seat in get_seats(committee_id):
		if seat["seat_id"] == seat_id:
			var displaced = seat["occupant_npc_id"]
			seat["occupant_npc_id"] = npc_id
			_swaps_this_season[committee_id] = true
			if npc_model != null:
				if displaced != null:
					npc_model.set_seat(displaced, null)
				npc_model.set_seat(npc_id, seat_id)
			return true
	return false


func reset_swaps() -> void:
	_swaps_this_season = {"fishery": false, "forest": false, "mine": false}


func get_effective_affection(committee_id: String, npc_model) -> float:
	if npc_model == null:
		return 0.0
	var total_weight: float = 0.0
	var weighted_sum: float = 0.0
	for seat in get_seats(committee_id):
		var w: float = float(seat["seat_weight"])
		total_weight += w
		var occ = seat["occupant_npc_id"]
		if occ != null:
			weighted_sum += w * npc_model.get_affection(occ)
	return weighted_sum / total_weight if total_weight > 0.0 else 0.0


func get_civic_effective_affection(npc_model) -> float:
	if npc_model == null:
		return 0.0
	var total: float = 0.0
	var n: int = 0
	for npc in npc_model.list_locals():
		if npc.get("sector_affiliation", "") == "civic":
			total += float(npc.get("affection", 0.0))
			n += 1
	return total / float(n) if n > 0 else 0.0


func has_local_on_committee(committee_id: String, npc_model) -> bool:
	if npc_model == null:
		return false
	for seat in get_seats(committee_id):
		var occ = seat["occupant_npc_id"]
		if occ != null and not npc_model.is_caretaker(occ):
			return true
	return false


func count_local_committee_seats(npc_model) -> int:
	if npc_model == null:
		return 0
	var n: int = 0
	for cid in COMMITTEES:
		for seat in get_seats(cid):
			var occ = seat["occupant_npc_id"]
			if occ != null and not npc_model.is_caretaker(occ):
				n += 1
	return n


func env_score(fish_stock: float, fish_capacity: float, tree_stock: float, tree_capacity: float) -> float:
	var f: float = clampf(fish_stock / maxf(1.0, fish_capacity), 0.0, 1.0)
	var t: float = clampf(tree_stock / maxf(1.0, tree_capacity), 0.0, 1.0)
	return 0.5 * (f + t)


func get_committee_profile(committee_id: String, npc_model, trait_model) -> Dictionary:
	var profile: Dictionary = {}
	for key in CAPS:
		profile[key] = 0.0
	if npc_model == null or trait_model == null:
		return profile
	var total_weight: float = 0.0
	for seat in get_seats(committee_id):
		var w: float = float(seat["seat_weight"])
		total_weight += w
		var occ = seat["occupant_npc_id"]
		if occ == null:
			continue
		var npc: Dictionary = npc_model.get_npc(occ)
		for trait_id in npc.get("traits", []):
			var effects: Dictionary = trait_model.get_effects(trait_id)
			for key in effects:
				profile[key] = float(profile.get(key, 0.0)) + w * float(effects[key])
	if total_weight > 0.0:
		for key in profile:
			profile[key] = float(profile[key]) / total_weight
	for key in CAPS:
		var bounds: Vector2 = CAPS[key]
		profile[key] = clampf(float(profile[key]), bounds.x, bounds.y)
	return profile


func serialize() -> Dictionary:
	var occ: Dictionary = {}
	for cid in COMMITTEES:
		var m: Dictionary = {}
		for seat in get_seats(cid):
			m[seat["seat_id"]] = seat["occupant_npc_id"]
		occ[cid] = m
	return {"occupants": occ, "swaps": _swaps_this_season.duplicate(true)}


func deserialize(data: Dictionary) -> void:
	var occ: Dictionary = data.get("occupants", {})
	for cid in COMMITTEES:
		var m: Dictionary = occ.get(cid, {})
		for seat in get_seats(cid):
			if m.has(seat["seat_id"]):
				seat["occupant_npc_id"] = m[seat["seat_id"]]
	var sw: Dictionary = data.get("swaps", {})
	for cid in COMMITTEES:
		_swaps_this_season[cid] = bool(sw.get(cid, false))

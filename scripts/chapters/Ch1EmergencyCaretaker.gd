class_name Ch1EmergencyCaretaker
extends RefCounted

const Thresholds := preload("res://scripts/chapters/ChapterThresholds.gd")

# Chapter 1 — "The Mayor's Charter" (formerly Emergency Caretaker Period)
# Shared thresholds (TRUST_SUCCESS_MIN, WARN_TRUST, WARN_RESOURCE, RESOURCE_MIN,
# STRONG_TRUST_OPTIONAL) live in ChapterThresholds.gd — Ch2/Ch3/Ch4 reuse several of them.
const CHAPTER_1_DEADLINE_SEASONS: int = 10
const TRUST_PARTIAL_MIN: float = 15.0
# Balance pass (2026-06): lowered 20 -> 14. Sector satisfaction equilibrium is trust-gated
# (~17 at trust<40, ~50 at trust 40-60, ~83 at trust>60) and climbs only via slow mean
# reversion (0.03/season), so 20 was unreachable in 10 seasons even with maxed stocks and a
# restored seat. 14 is clearable by a competent restoration+trust-banking run with margin.
const SECTOR_SATISFACTION_MIN: float = 14.0
const LOCAL_APPOINTMENTS_REQUIRED: int = 1
const LOCAL_APPOINTMENTS_OPTIONAL: int = 2
const WARN_SAT: float = 25.0
const WARN_DEADLINE_NO_APPT: int = 3


static func ui_state(model) -> Dictionary:
	var snap: Dictionary = model.last_snapshot
	var eval: Dictionary = model.last_evaluation
	if eval.is_empty():
		eval = evaluate(model, snap, false)
	var warnings: Array = []
	if float(snap.get("trust", 0.0)) < Thresholds.WARN_TRUST:
		warnings.append("Trust is below the chapter viability threshold.")
	if float(snap.get("fish_stock", 0.0)) < Thresholds.WARN_RESOURCE:
		warnings.append("Fish stock is near collapse.")
	if float(snap.get("forest_health", 0.0)) < Thresholds.WARN_RESOURCE:
		warnings.append("Forest health is near collapse.")
	if float(snap.get("fishery_satisfaction", 0.0)) < WARN_SAT:
		warnings.append("Fishery committee satisfaction is shaky.")
	if float(snap.get("forest_satisfaction", 0.0)) < WARN_SAT:
		warnings.append("Forest committee satisfaction is shaky.")
	if float(snap.get("mine_satisfaction", 0.0)) < WARN_SAT:
		warnings.append("Mine committee satisfaction is shaky.")
	var seasons_left: int = model.deadline_seasons - model.elapsed_seasons
	if model.is_active() and seasons_left <= WARN_DEADLINE_NO_APPT and model._local_seats_gained(snap) <= 0:
		warnings.append("Deadline near and no local seat has been restored yet.")
	var message: String = ""
	if not model.is_active():
		match model.status:
			"success": message = "Local restoration is considered viable. The Mayor takes the case to the caretakers."
			"partial": message = "The town has made progress, but emergency oversight remains controversial."
			"failure": message = "Emergency caretaker authority is extended. Locals remain unwilling to fully reclaim governance."
	var outcome_summary: Dictionary = {}
	if not model.is_active() and not model.last_outcome.is_empty():
		outcome_summary = {
			"outcome": String(model.last_outcome.get("outcome", model.status)),
			"trust_delta_applied": float(model.last_outcome.get("trust_delta", 0.0)),
			"stability_pass_count": int(eval.get("stability_pass_count", 0)),
			"stability_total": 6,
			"seats_gained": model._local_seats_gained(snap),
			"seats_required": LOCAL_APPOINTMENTS_REQUIRED,
		}
	var description: String = "You kept the farm. Mayor Ruth Calder is back at your door — this time with a proposal for the caretakers. Restore at least one local committee seat and keep the three sectors from collapsing, and she'll have a case to make for real home rule."
	if bool(model.flags.get("mayor_disappointed", false)):
		description = "Despite the rough start last year, Mayor Ruth Calder still thinks a local can do this. Restore at least one committee seat and keep the three sectors from collapsing."
	return {
		"title": "Chapter 1: The Mayor's Charter",
		"description": description,
		"status": model.status,
		"elapsed_seasons": model.elapsed_seasons,
		"deadline_seasons": model.deadline_seasons,
		"objectives": eval.get("primary", []),
		"optional": eval.get("optional", []),
		"warnings": warnings,
		"message": message,
		"outcome_summary": outcome_summary,
	}


static func evaluate(model, snapshot: Dictionary, deadline_reached: bool) -> Dictionary:
	var trust_v: float = float(snapshot.get("trust", 0.0))
	var fs: float = float(snapshot.get("fishery_satisfaction", 0.0))
	var fos: float = float(snapshot.get("forest_satisfaction", 0.0))
	var ms: float = float(snapshot.get("mine_satisfaction", 0.0))
	var fish: float = float(snapshot.get("fish_stock", 0.0))
	var trees: float = float(snapshot.get("forest_health", 0.0))
	var reserve: float = float(snapshot.get("reserve_fund", 0.0))
	var seats_gained: int = model._local_seats_gained(snapshot)
	var invest_n: int = int(model.event_counts.get("investments_purchased", 0)) + int(model.event_counts.get("public_works_purchased", 0))
	# Balance pass (2026-06): the mine is shut during the caretaker period, so its committee
	# satisfaction can't realistically be raised. Exempt it from the stability check while
	# closed; it counts toward the floor again only once reopened.
	var mine_open: bool = bool(snapshot.get("mine_open", false))
	var mine_pass: bool = (not mine_open) or ms >= SECTOR_SATISFACTION_MIN
	var primary: Array = [
		{"id": "restore_local", "label": "Restore one local charter seat", "current": float(seats_gained), "target": float(LOCAL_APPOINTMENTS_REQUIRED), "status": ("complete" if seats_gained >= LOCAL_APPOINTMENTS_REQUIRED else ("failed" if deadline_reached else "incomplete"))},
		{"id": "trust_min", "label": "Maintain town trust", "current": trust_v, "target": Thresholds.TRUST_SUCCESS_MIN, "status": model._obj_status(trust_v, Thresholds.TRUST_SUCCESS_MIN, Thresholds.WARN_TRUST, deadline_reached)},
		{"id": "fishery_sat", "label": "Keep fishery satisfaction stable", "current": fs, "target": SECTOR_SATISFACTION_MIN, "status": model._obj_status(fs, SECTOR_SATISFACTION_MIN, WARN_SAT, deadline_reached)},
		{"id": "forest_sat", "label": "Keep forest satisfaction stable", "current": fos, "target": SECTOR_SATISFACTION_MIN, "status": model._obj_status(fos, SECTOR_SATISFACTION_MIN, WARN_SAT, deadline_reached)},
		{"id": "mine_sat", "label": ("Mine committee (exempt — mine closed)" if not mine_open else "Keep mine satisfaction stable"), "current": ms, "target": SECTOR_SATISFACTION_MIN, "status": ("complete" if mine_pass else model._obj_status(ms, SECTOR_SATISFACTION_MIN, WARN_SAT, deadline_reached))},
		{"id": "fish_stock", "label": "Avoid fish stock collapse", "current": fish, "target": Thresholds.RESOURCE_MIN, "status": model._obj_status(fish, Thresholds.RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
		{"id": "forest_stock", "label": "Avoid forest collapse", "current": trees, "target": Thresholds.RESOURCE_MIN, "status": model._obj_status(trees, Thresholds.RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
	]
	var optional: Array = [
		{"id": "two_locals", "label": "Appoint two locals", "current": float(seats_gained), "target": float(LOCAL_APPOINTMENTS_OPTIONAL), "status": ("complete" if seats_gained >= LOCAL_APPOINTMENTS_OPTIONAL else "incomplete")},
		{"id": "one_invest", "label": "Complete one investment", "current": float(invest_n), "target": 1.0, "status": ("complete" if invest_n >= 1 else "incomplete")},
		{"id": "strong_trust", "label": "End with strong public confidence", "current": trust_v, "target": Thresholds.STRONG_TRUST_OPTIONAL, "status": ("complete" if trust_v >= Thresholds.STRONG_TRUST_OPTIONAL else "incomplete")},
		{"id": "reserve_nonneg", "label": "Keep reserve non-negative", "current": reserve, "target": 0.0, "status": ("complete" if reserve >= 0.0 else "incomplete")},
	]
	var stability_pass: int = 0
	if trust_v >= Thresholds.TRUST_SUCCESS_MIN: stability_pass += 1
	if fs >= SECTOR_SATISFACTION_MIN: stability_pass += 1
	if fos >= SECTOR_SATISFACTION_MIN: stability_pass += 1
	if mine_pass: stability_pass += 1
	if fish >= Thresholds.RESOURCE_MIN: stability_pass += 1
	if trees >= Thresholds.RESOURCE_MIN: stability_pass += 1
	var all_primary: bool = seats_gained >= LOCAL_APPOINTMENTS_REQUIRED and stability_pass == 6
	var would_partial: bool = seats_gained >= LOCAL_APPOINTMENTS_REQUIRED and trust_v >= TRUST_PARTIAL_MIN and stability_pass >= 4
	return {
		"primary": primary,
		"optional": optional,
		"stability_pass_count": stability_pass,
		"all_primary_pass": all_primary,
		"would_partial": would_partial,
		"would_success": all_primary,
	}


static func outcome(eval: Dictionary) -> Dictionary:
	if bool(eval.get("would_success", false)):
		return {"outcome": "success", "trust_delta": 5.0, "message": "Local restoration is considered viable.", "flags": {"caretaker_restoration_success": true}}
	if bool(eval.get("would_partial", false)):
		return {"outcome": "partial", "trust_delta": -2.0, "message": "The town has made progress, but emergency oversight remains controversial.", "flags": {"caretaker_restoration_partial": true}}
	return {"outcome": "failure", "trust_delta": -8.0, "message": "Emergency caretaker authority is extended. Locals remain unwilling to fully reclaim governance.", "flags": {"caretaker_restoration_failed": true}}

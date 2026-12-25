class_name ActionEconomyModel
extends RefCounted

const WEEKS_PER_SEASON: int = 4
const ACTIONS_PER_WEEK: int = 3

var actions_used: int = 0
var current_week: int = 1
var in_council: bool = false

const SLOT_LABELS: Array = ["Weekday", "Weekend Day", "Weekend Night"]


func advance() -> void:
	if actions_used < ACTIONS_PER_WEEK:
		actions_used += 1


func is_week_complete() -> bool:
	return actions_used >= ACTIONS_PER_WEEK


func is_season_complete() -> bool:
	return current_week >= WEEKS_PER_SEASON and is_week_complete()


func advance_week() -> void:
	current_week += 1
	actions_used = 0


func current_slot_label() -> String:
	if is_week_complete():
		return "—"
	return String(SLOT_LABELS[actions_used])


func slot_progress_label() -> String:
	if is_season_complete():
		return "Week 4 of 4 — season complete"
	if is_week_complete():
		return "Week " + str(current_week) + " of 4 complete"
	return "Week " + str(current_week) + " of 4 — Slot " + str(actions_used + 1) + " of 3"


func enter_council() -> void:
	in_council = true


func is_council_phase() -> bool:
	return in_council


func reset() -> void:
	actions_used = 0
	current_week = 1
	in_council = false

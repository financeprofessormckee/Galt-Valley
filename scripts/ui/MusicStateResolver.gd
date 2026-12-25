class_name MusicStateResolver
extends RefCounted

# Pure choices about what should play. No players, no files, no state.

const SEASON_IDS: Array = ["spring", "summer", "fall", "winter"]
# Most important first. One click can raise several; only one plays.
const CUE_PRIORITY: Array = ["chapter_success", "chapter_setback", "disaster", "recovery", "season_turn", "council"]


static func track_id(season: int, global_tier: String) -> String:
	return String(SEASON_IDS[posmod(season, 4)]) + "__" + ("distressed" if global_tier == "distressed" else "full")


# The other arrangement of the same season, used when only one is installed.
static func alternate_track_id(id: String) -> String:
	if id.ends_with("__full"):
		return id.trim_suffix("__full") + "__distressed"
	if id.ends_with("__distressed"):
		return id.trim_suffix("__distressed") + "__full"
	return ""


static func chapter_cue(outcome: String) -> String:
	return "chapter_success" if outcome == "success" else "chapter_setback"


# One-shot piece for the final verdict; probation uses the ordinary chapter cue.
static func verdict_track(chapter_id: String, outcome: String) -> String:
	if chapter_id != "town_charter":
		return ""
	match outcome:
		"success": return "charter_saved"
		"failure": return "charter_revoked"
		_: return ""


static func by_priority(cues: Array) -> Array:
	return CUE_PRIORITY.filter(func(id): return id in cues)

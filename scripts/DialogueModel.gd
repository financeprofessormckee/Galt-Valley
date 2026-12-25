class_name DialogueModel
extends RefCounted

# Picks written lines from data/dialogue/*.json. Pure and deterministic: no RNG, no node
# references, no saved state. The caller passes everything that matters in `ctx`:
#   affection, affection_before   floats (equal when nothing changed)
#   chapter, chapter_running      current chapter id; false once it has resolved
#   outcome                       how that chapter resolved ("" while it runs)
#   crises                        Array of active crisis ids
#   flags, seated, mine_open, hotel_open, council
#   heard                         line ids already played this episode (override pools only)
#   rotation                      optional index that replaces the visit count
#   season_count                  seasons since the start, picks between council lines
#   turn                          season_count * 4 + week, used once affection is capped
# Rules: Documentation/Dialogue/dialogue_bible.md, "Pools".

const DIALOGUE_DIR: String = "res://data/dialogue/"
const BEATS_FILE: String = "chapter_beats"
const TIER_FLOORS: Array = [0.0, 20.0, 40.0, 60.0]
const AFFECTION_PER_VISIT: float = 5.0  # same step as NPCModel.AFFECTION_PER_VISIT
const GENERIC_TEXT: String = "Good to see you."
# Lines in these pools play once per episode; `ctx.heard` tracks them.
const OVERRIDE_POOLS: Array = ["sector_crisis", "chapter_outcome"]

const LOW_SATISFACTION: float = 25.0  # Chapter 1's WARN_SAT
const HIGH_SATISFACTION: float = 60.0
const SECTOR_CRISES: Dictionary = {
	"fishery": ["fish_disease", "fish_price_down", "fish_collapse"],
	"forest": ["dry_lightning", "forest_fire"],
	"mine": ["mine_cave_in", "legal_setback"],
}

var _files: Dictionary = {}


func get_lines(file_id: String) -> Array:
	if not _files.has(file_id):
		_files[file_id] = _load_lines(file_id)
	return _files[file_id]


func _load_lines(file_id: String) -> Array:
	var path: String = DIALOGUE_DIR + file_id + ".json"
	if not FileAccess.file_exists(path):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DialogueModel: could not parse " + path)
		return []
	return parsed.get("lines", [])


static func tier_for(affection: float) -> int:
	var tier: int = 0
	for i in range(TIER_FLOORS.size()):
		if affection >= float(TIER_FLOORS[i]):
			tier = i
	return tier


static func council_state(satisfaction: float, sector: String, crises: Array) -> String:
	for c in SECTOR_CRISES.get(sector, []):
		if c in crises:
			return "crisis"
	if satisfaction < LOW_SATISFACTION:
		return "low"
	if satisfaction >= HIGH_SATISFACTION:
		return "high"
	return "steady"


func get_visit_line(npc_id: String, ctx: Dictionary) -> Dictionary:
	var lines: Array = get_lines(npc_id)
	var affection: float = float(ctx.get("affection", 0.0))
	var tier: int = tier_for(affection)
	if tier > tier_for(float(ctx.get("affection_before", affection))):
		for line in lines:
			if line["pool"] == "choice" and int(line["tier"]) == tier and _matches(line, ctx):
				return _spoken(line, npc_id)
	var heard: Dictionary = ctx.get("heard", {})
	for pool in OVERRIDE_POOLS:
		for line in lines:
			if line["pool"] == pool and not heard.has(line["id"]) and _matches(line, ctx):
				return _spoken(line, npc_id)
	var rotation: Array = _rotation_lines(lines, tier, ctx)
	if rotation.is_empty():
		return _generic(npc_id)
	return _spoken(rotation[_rotation_index(affection, ctx) % rotation.size()], npc_id)


# Current-tier lines first, then lower tiers. Tier 0 is guarded small talk between
# strangers, so it drops out for good once the player is past it.
func _rotation_lines(lines: Array, tier: int, ctx: Dictionary) -> Array:
	var out: Array = []
	for t in range(tier, mini(tier, 1) - 1, -1):
		for line in lines:
			if line["pool"] == "tier" and int(line["tier"]) == t and _matches(line, ctx):
				out.append(line)
	for line in lines:
		var applies: bool = (line["pool"] == "chapter_active" and bool(ctx.get("chapter_running", false))) \
			or (line["pool"] == "seated" and bool(ctx.get("seated", false)))
		if applies and _matches(line, ctx):
			out.append(line)
	return out


# Affection is already a saved visit count (+5 each), so back-to-back visits always
# advance the rotation. The first visit plays the first line in the file.
func _rotation_index(affection: float, ctx: Dictionary) -> int:
	if ctx.has("rotation"):
		return maxi(0, int(ctx["rotation"]))
	var index: int = maxi(0, int(floor(affection / AFFECTION_PER_VISIT + 0.001)) - 1)
	if affection >= 100.0:
		index += int(ctx.get("turn", 0))
	return index


# Some caretakers have two lines for the same state; the season picks between them.
func get_council_line(npc_id: String, ctx: Dictionary) -> Dictionary:
	var matching: Array = get_lines(npc_id).filter(func(l): return l["pool"] == "council" and _matches(l, ctx))
	if matching.is_empty():
		return _generic(npc_id)
	return _spoken(matching[int(ctx.get("season_count", 0)) % matching.size()], npc_id)


# The chapter's beat, then any cameo that follows it. `after` is "start" or "outcome".
func get_chapter_beats(chapter: String, after: String, outcome: String, flags: Dictionary) -> Array:
	var ctx: Dictionary = {"chapter": chapter, "after": after, "outcome": outcome, "flags": flags}
	var out: Array = []
	var fallback: Dictionary = {}
	var flagged: Dictionary = {}
	for line in get_lines(BEATS_FILE):
		if line["pool"] != "chapter_" + after or not _matches(line, ctx):
			continue
		var req: Dictionary = line.get("requires", {})
		if req.has("flags_any") or req.has("flags_all"):
			if flagged.is_empty():
				flagged = line
		elif fallback.is_empty():
			fallback = line
	var beat: Dictionary = flagged if not flagged.is_empty() else fallback
	if not beat.is_empty():
		out.append(_spoken(beat, "civic_mayor"))
	for line in get_lines("tourism_developer"):
		if line["pool"] == "cameo" and _matches(line, ctx):
			out.append(_spoken(line, "tourism_developer"))
	return out


func _matches(line: Dictionary, ctx: Dictionary) -> bool:
	var req: Dictionary = line.get("requires", {})
	for key in req:
		match key:
			"crisis":
				if not _any_in(req[key], ctx.get("crises", [])):
					return false
			"flags_any":
				if not _any_in(req[key], _set_flags(ctx)):
					return false
			"flags_all":
				var set_flags: Array = _set_flags(ctx)
				for f in req[key]:
					if not f in set_flags:
						return false
			_:
				if ctx.get(key, null) != req[key]:
					return false
	return true


func _any_in(wanted: Array, have: Array) -> bool:
	for w in wanted:
		if w in have:
			return true
	return false


func _set_flags(ctx: Dictionary) -> Array:
	var flags: Dictionary = ctx.get("flags", {})
	return flags.keys().filter(func(k): return bool(flags[k]))


func _spoken(line: Dictionary, default_speaker: String) -> Dictionary:
	var out: Dictionary = line.duplicate(true)
	out["speaker"] = String(line.get("speaker", default_speaker))
	return out


func _generic(npc_id: String) -> Dictionary:
	return {"id": "generic", "pool": "generic", "speaker": npc_id, "expression": "neutral", "text": GENERIC_TEXT}

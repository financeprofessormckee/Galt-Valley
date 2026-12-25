class_name DialogueUI
extends RefCounted

# Shows written lines in the DialogueBox and decides when they play. Cosmetic only:
# nothing here changes the simulation, and no state is saved. The overlay blocks the
# mouse and keyboard focus but never gates main's handlers.

const DialogueModelScript = preload("res://scripts/DialogueModel.gd")
const AssetCatalogScript = preload("res://scripts/ui/AssetCatalog.gd")
const DIALOGUE_BOX_SCENE = preload("res://scenes/DialogueBox.tscn")

const DEVELOPER_ID: String = "tourism_developer"
const DEVELOPER_COUNCIL_INTERVAL: int = 3  # seasons between her pre-opening council visits
const BACKDROP: Color = Color(0.0, 0.0, 0.0, 0.35)
const BOX_WIDTH: float = 980.0
const BOX_BOTTOM_MARGIN: float = 48.0

var main: Control
var model
var overlay: Control
var portrait: TextureRect
var speaker_label: Label
var text_label: RichTextLabel
var choice_column: VBoxContainer
var continue_btn: Button
var skip_btn: Button

var queue: Array = []
var current: Dictionary = {}
var heard: Dictionary = {}            # override line ids already played this episode
var _last_council_state: Dictionary = {}  # committee id -> who last spoke there, and about what
var _motion_tween: Tween


func setup(m: Control) -> void:
	main = m
	model = DialogueModelScript.new()


func build() -> void:
	overlay = Control.new()
	overlay.name = "DialogueOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	var backdrop := ColorRect.new()
	backdrop.color = BACKDROP
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box = DIALOGUE_BOX_SCENE.instantiate()
	overlay.add_child(box)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -BOX_WIDTH * 0.5
	box.offset_right = BOX_WIDTH * 0.5
	box.offset_bottom = -BOX_BOTTOM_MARGIN
	box.offset_top = -BOX_BOTTOM_MARGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	portrait = box.get_node("MarginContainer/HBoxContainer/PortraitFrame/Portrait")
	var content: String = "MarginContainer/HBoxContainer/Content/"
	speaker_label = box.get_node(content + "SpeakerLabel")
	text_label = box.get_node(content + "DialogueText")
	choice_column = box.get_node(content + "ChoiceColumn")
	continue_btn = box.get_node(content + "ButtonRow/ContinueButton")
	skip_btn = box.get_node(content + "ButtonRow/SkipButton")
	continue_btn.pressed.connect(advance)
	skip_btn.pressed.connect(clear)
	main.add_child(overlay)


# --- Queue ---

func is_open() -> bool:
	return not current.is_empty()


func enqueue(lines: Array) -> void:
	queue.append_array(lines)
	if is_open():
		skip_btn.visible = not queue.is_empty()
	elif not queue.is_empty():
		advance()


func advance() -> void:
	if queue.is_empty():
		clear()
		return
	_show(queue.pop_front())


func clear() -> void:
	queue.clear()
	current = {}
	if overlay == null:
		return
	overlay.visible = false
	main.get_node("VBoxContainer").focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED


# After a load, forget what was said in the session being replaced.
func reset() -> void:
	clear()
	heard.clear()
	_last_council_state.clear()


func _show(line: Dictionary) -> void:
	current = line
	var speaker: String = String(line.get("speaker", ""))
	portrait.texture = AssetCatalogScript.get_portrait(speaker, String(line.get("expression", "neutral")))
	speaker_label.text = String(main.npc.get_npc(speaker).get("display_name", speaker))
	text_label.text = String(line.get("text", ""))
	for child in choice_column.get_children():
		choice_column.remove_child(child)
		child.queue_free()
	var choices: Array = line.get("choices", [])
	for i in range(choices.size()):
		var btn := Button.new()
		btn.text = String(choices[i]["text"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 44)
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(choose.bind(i))
		choice_column.add_child(btn)
	choice_column.visible = not choices.is_empty()
	continue_btn.visible = choices.is_empty()
	(continue_btn.get_parent() as Control).visible = choices.is_empty()
	skip_btn.visible = not queue.is_empty()
	overlay.visible = true
	main.get_node("VBoxContainer").focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if choices.is_empty():
		continue_btn.grab_focus()
	else:
		(choice_column.get_child(0) as Button).grab_focus()
	_play_motion(String(line.get("motion", "")))


# `affection_delta` is deliberately ignored until a balance-gated step turns it on.
func choose(index: int) -> void:
	var choices: Array = current.get("choices", [])
	if index < 0 or index >= choices.size():
		return
	var choice: Dictionary = choices[index]
	_show({
		"id": String(current["id"]) + "_reply", "pool": "reply",
		"speaker": current["speaker"], "expression": current.get("expression", "neutral"),
		"text": choice["reply"], "motion": choice.get("motion", ""),
	})


# Short portrait moves. Each one starts from rest; "hold" moves rest at their end point
# until the next line resets them.
func _play_motion(motion: String) -> void:
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	portrait.position = Vector2.ZERO
	portrait.scale = Vector2.ONE
	portrait.pivot_offset = portrait.size * 0.5
	if motion == "":
		return
	_motion_tween = portrait.create_tween()
	match motion:
		"nod": _move_through([Vector2(0, 7), Vector2.ZERO, Vector2(0, 5), Vector2.ZERO], 0.09)
		"shake": _move_through([Vector2(-5, 0), Vector2(5, 0), Vector2(-3, 0), Vector2.ZERO], 0.08)
		"laugh": _move_through([Vector2(0, -5), Vector2.ZERO, Vector2(0, -5), Vector2.ZERO, Vector2(0, -3), Vector2.ZERO], 0.06)
		"startle": _move_through([Vector2(0, -10), Vector2.ZERO], 0.07)
		"look_away": _move_through([Vector2(9, 0)], 0.3)
		"lean_in": _motion_tween.tween_property(portrait, "scale", Vector2(1.04, 1.04), 0.3)
		"slump":
			_motion_tween.tween_property(portrait, "position", Vector2(0, 7), 0.35)
			_motion_tween.parallel().tween_property(portrait, "scale", Vector2(0.98, 0.98), 0.35)
		_:
			_motion_tween.kill()


func _move_through(points: Array, step: float) -> void:
	for p in points:
		_motion_tween.tween_property(portrait, "position", p, step)


# --- What plays when ---

func on_chapter_start() -> void:
	enqueue(model.get_chapter_beats(main.chapter.current_chapter_id, "start", "", main.chapter.flags))


func on_chapter_outcome(result: Dictionary) -> void:
	enqueue(model.get_chapter_beats(String(result.get("chapter_id", "")), "outcome", String(result.get("outcome", "")), main.chapter.flags))


func on_visit(npc_id: String, affection_before: float) -> void:
	var ctx: Dictionary = build_context(npc_id)
	ctx["affection_before"] = affection_before
	_enqueue_spoken(model.get_visit_line(npc_id, ctx))


# One caretaker per committee that still has one, and only when they have something new
# to say: the speaker or the committee's state changed since they last spoke.
func on_council() -> void:
	var sats: Dictionary = {
		"fishery": main.satisfaction.fish_satisfaction,
		"forest": main.satisfaction.forest_satisfaction,
		"mine": main.satisfaction.mine_satisfaction,
	}
	for cid in main.composition.COMMITTEES:
		var speaker: String = _council_speaker(cid)
		if speaker == "":
			continue
		var ctx: Dictionary = build_context(speaker)
		ctx["council"] = DialogueModelScript.council_state(float(sats[cid]), cid, ctx["crises"])
		var state: Array = [speaker, ctx["council"], ctx["mine_open"] if cid == "mine" else false]
		if _last_council_state.get(cid, []) != state:
			_last_council_state[cid] = state
			enqueue([model.get_council_line(speaker, ctx)])
	_developer_at_council()


# Visit Hotel only works once the hotel is open, so during her own chapter Vivian comes to
# council until then: after a construction setback, and otherwise every third season.
func _developer_at_council() -> void:
	if main.chapter.current_chapter_id != "hotel_resort" or not main.chapter.is_active() or main.hotel.tourism_active:
		return
	var elapsed: int = int(main.chapter.elapsed_seasons)
	var ctx: Dictionary = build_context(DEVELOPER_ID)
	var due: bool = elapsed > 0 and elapsed % DEVELOPER_COUNCIL_INTERVAL == 0
	if not due and not "resort_setback" in ctx["crises"]:
		return
	ctx["rotation"] = int(elapsed / float(DEVELOPER_COUNCIL_INTERVAL)) - 1
	var line: Dictionary = model.get_visit_line(DEVELOPER_ID, ctx)
	if due or line["pool"] == "sector_crisis":
		_enqueue_spoken(line)


# A crisis that has ended may be spoken about again if it comes back.
func on_new_season() -> void:
	var crises: Array = active_crises()
	for id in heard.keys():
		var wanted: Array = heard[id]
		if not wanted.is_empty() and not wanted.any(func(c): return c in crises):
			heard.erase(id)


func _enqueue_spoken(line: Dictionary) -> void:
	if line["pool"] in DialogueModelScript.OVERRIDE_POOLS:
		heard[line["id"]] = line.get("requires", {}).get("crisis", [])
	enqueue([line])


func _council_speaker(committee_id: String) -> String:
	# Seat order is chair first, so the first caretaker found is the senior one.
	for npc_id in main.composition.get_seated_npc_ids(committee_id):
		if main.npc.is_caretaker(npc_id):
			return npc_id
	return ""


func active_crises() -> Array:
	var out: Array = []
	if bool(main.last_event.get("active", false)):
		for ev in main.random_events.EVENTS:
			if ev["name"] == main.last_event.get("name", ""):
				out.append(String(ev["id"]))
	if main.fishery.fish_stock <= main.fishery.carrying_capacity * 0.05:
		out.append("fish_collapse")
	if main.prev_fire_event:
		out.append("forest_fire")
	return out


func build_context(npc_id: String) -> Dictionary:
	var affection: float = main.npc.get_affection(npc_id)
	var running: bool = main.chapter.is_active()
	var season_count: int = (main.year - 1) * 4 + main.season
	return {
		"affection": affection,
		"affection_before": affection,
		"chapter": main.chapter.current_chapter_id,
		"chapter_running": running,
		"outcome": "" if running else String(main.chapter.last_outcome.get("outcome", "")),
		"crises": active_crises(),
		"flags": main.chapter.flags,
		"seated": main.npc.get_npc(npc_id).get("current_seat_id", null) != null,
		"mine_open": bool(main.mine.is_open),
		"hotel_open": bool(main.hotel.tourism_active),
		"heard": heard,
		"season_count": season_count,
		"turn": season_count * 4 + main.action_economy.current_week,
	}

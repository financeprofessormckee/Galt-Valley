extends RefCounted

# Scene-level integration: instantiates main.tscn and drives the real End Week /
# Convene Council / Begin Next Season handlers through the full Ch0 -> Ch4 arc on
# a passive (farm-labor-only) line. Guards the main.gd wiring the model suites
# never touch: _pending_chapter_start handoffs, carry flags, _apply_chapter_result
# levers, the terminal branch, and a mid-arc _serialize_game/_deserialize_game.

const SEED: int = 12345
const SEASON_CAP: int = 80
const EXPECTED_ORDER: Array = ["farm_solvency", "emergency_caretaker", "mine_reopening", "hotel_resort", "town_charter"]
const DIALOGUE_BOX_SCENE = preload("res://scenes/DialogueBox.tscn")


func run(h) -> Dictionary:
	h.begin("main_loop")
	var m = _spawn()
	_case_presentation_boot(h, m)
	h.assert_eq("boot: chapter is farm_solvency", "farm_solvency", String(m.chapter.current_chapter_id))
	h.assert_close("boot: farm_savings seeded at -40", -40.0, float(m.savings.farm_savings))
	h.assert_close("boot: the chapter snapshot shows the debt", -40.0, float(m.chapter.last_snapshot.farm_savings))
	h.assert_eq("boot: the debt objective starts as a warning", "warning", String(m.chapter.get_ui_state().objectives[0].status))
	_case_dialogue(h)
	_case_prices(h)
	var order: Array = [String(m.chapter.current_chapter_id)]
	var resolved: Dictionary = {}
	var saveload_done: bool = false
	var seasons: int = 0
	while seasons < SEASON_CAP and not resolved.has("town_charter"):
		var before_id: String = String(m.chapter.current_chapter_id)
		var pending_before: String = String(m._pending_chapter_start)
		var twin = null
		if before_id == "mine_reopening" and not saveload_done and m._at_season_boundary():
			twin = _case_saveload(h, m)
			saveload_done = true
		_play_season(m)
		h.assert_true("music follows the season (season %d)" % seasons, m.music_manager._season == m.season)
		if twin != null:
			_check_loaded_twin(h, m, twin)
		seasons += 1
		var id: String = String(m.chapter.current_chapter_id)
		if id != before_id:
			order.append(id)
			h.assert_eq("handoff to %s came via _pending_chapter_start" % id, id, pending_before)
			h.assert_eq("handoff to %s consumed pending" % id, "", String(m._pending_chapter_start))
		elif not m.chapter.is_active() and not resolved.has(id):
			resolved[id] = String(m.chapter.last_outcome.get("outcome", ""))
			print("  main_loop: %s -> %s (season %d)" % [id, resolved[id], seasons])
			_check_levers(h, m, id)
	h.assert_true("arc finished within %d seasons" % SEASON_CAP, resolved.has("town_charter"))
	h.assert_eq("chapter order", EXPECTED_ORDER, order)
	for id in EXPECTED_ORDER:
		h.assert_eq("passive line fails %s (exercises every lever)" % id, "failure", resolved.get(id, ""))
	h.assert_true("mid-arc save/load ran", saveload_done)
	_case_flags_carry(h, m, resolved)
	h.assert_eq("terminal: nothing pending after Ch4", "", String(m._pending_chapter_start))
	for i in range(4):
		_play_season(m)
	h.assert_eq("terminal: still nothing pending after endless seasons", "", String(m._pending_chapter_start))
	_case_finite(h, m)
	m.free()
	return h.end()


func _case_presentation_boot(h, m) -> void:
	var background = m.get_node("BackgroundTexture") as TextureRect
	var next_background = m.get_node("BackgroundTextureNext") as TextureRect
	h.assert_true("presentation: background texture loaded", background.texture is Texture2D)
	h.assert_eq("presentation: background ignores mouse", Control.MOUSE_FILTER_IGNORE, background.mouse_filter)
	h.assert_eq("presentation: next background ignores mouse", Control.MOUSE_FILTER_IGNORE, next_background.mouse_filter)
	h.assert_eq("presentation: boot context is global", "global", String(m.background_manager.current_context))
	h.assert_eq("presentation: boot state is distressed", "distressed", String(m.background_manager.current_tier))
	h.assert_false("presentation: tier is not serialized", m._serialize_game().has("background_tier"))
	var expected_contexts: Dictionary = {
		"Summary": "global", "Farm": "farm", "Fishery": "fishery",
		"Forest": "forest", "Mine": "mine", "Tourism": "tourism",
		"TownBudget": "town", "PublicWorks": "town", "Trust": "town",
		"Satisfaction": "town", "Events": "town", "NPCs": "town",
		"Committees": "town", "Chapter": "town",
	}
	var tabs = m.get_node("VBoxContainer/TabContainer") as TabContainer
	for index in range(tabs.get_tab_count()):
		var title: String = tabs.get_tab_title(index)
		h.assert_eq("presentation: tab context " + title, expected_contexts.get(title, "town"), m.background_manager._context_for_tab(index))
	m.background_manager.set_contextual_background("farm", 0.0)
	h.assert_eq("presentation: context switches immediately", "farm", String(m.background_manager.current_context))
	h.assert_true("presentation: replacement texture loaded", background.texture is Texture2D)
	m.background_manager.set_contextual_background("fishery", 1.0)
	m.background_manager.set_contextual_background("mine", 1.0)
	h.assert_eq("presentation: rapid tab transition keeps latest context", "mine", String(m.background_manager.current_context))
	h.assert_true("presentation: replacement tween remains valid", m.background_manager._fade_tween != null and m.background_manager._fade_tween.is_valid())
	var old_soil: float = m.farm.soil_fertility
	var old_savings: float = m.savings.farm_savings
	var old_expanded: bool = m.savings.farm_expanded_1
	m.background_manager.set_contextual_background("farm", 0.0)
	m.farm.soil_fertility = 60.0
	m.savings.farm_savings = 1.0
	m.savings.farm_expanded_1 = true
	m.background_manager.refresh_for_state(1.0)
	h.assert_eq("presentation: season promotion targets flourishing", "flourishing", String(m.background_manager.current_tier))
	m.savings.farm_savings = -1.0
	m.background_manager.refresh_for_state(1.0)
	h.assert_eq("presentation: season regression replaces active tween", "distressed", String(m.background_manager.current_tier))
	m.farm.soil_fertility = old_soil
	m.savings.farm_savings = old_savings
	m.savings.farm_expanded_1 = old_expanded
	m.background_manager.refresh_for_state(0.0)
	m.background_manager.show_global(0.0)
	var old_fish: float = m.fishery.fish_stock
	var old_hab: int = m.savings.fishery_hab_level
	var old_construction: float = m.hotel.construction_progress
	var old_active: bool = m.hotel.tourism_active
	var overall_tier: String = m.background_manager.current_tier
	var scene_before: String = m.background_manager.current_scene_key
	m.fishery.fish_stock = m.fishery.carrying_capacity * 0.70
	m.savings.fishery_hab_level = 2
	m._refresh_after_purchase()
	h.assert_eq("presentation: fishery can change without global tier", overall_tier, m.background_manager.current_tier)
	h.assert_true("presentation: independent fishery changes scene", m.background_manager.current_scene_key != scene_before)
	m.hotel.construction_progress = 0.0
	m.background_manager.refresh_for_state(0.0)
	h.assert_true("presentation: vacant hotel in scene key", m.background_manager.current_scene_key.ends_with(":vacant"))
	m.hotel.construction_progress = 10.0
	m.background_manager.refresh_for_state(0.0)
	h.assert_true("presentation: hotel construction changes scene", m.background_manager.current_scene_key.ends_with(":building"))
	m.hotel.tourism_active = true
	m.background_manager.refresh_for_state(0.0)
	h.assert_true("presentation: open hotel changes scene", m.background_manager.current_scene_key.ends_with(":complete"))
	m.fishery.fish_stock = old_fish
	m.savings.fishery_hab_level = old_hab
	m.hotel.construction_progress = old_construction
	m.hotel.tourism_active = old_active
	m.background_manager.refresh_for_state(0.0)
	var stack = m.get_node("VBoxContainer/TabContainer/NPCs/NpcDirectoryScroll/NpcDirectoryStack") as VBoxContainer
	var card_count: int = 0
	for section in stack.get_children():
		if section is GridContainer:
			card_count += section.get_child_count()
			for card in section.get_children():
				h.assert_true("presentation: NPC card portrait loaded", card.get_node("MarginContainer/VBoxContainer/Portrait").texture is Texture2D)
	h.assert_eq("presentation: all 17 NPC cards created", 17, card_count)
	var seat_rows = m.get_node("VBoxContainer/TabContainer/Committees/CommitteeSeatRows") as VBoxContainer
	var row_count: int = 0
	for child in seat_rows.get_children():
		if child is HBoxContainer:
			var seat_portrait = child.get_node_or_null("Portrait") as TextureRect
			if seat_portrait != null:
				row_count += 1
				h.assert_true("presentation: committee seat portrait loaded", seat_portrait.texture is Texture2D)
	h.assert_eq("presentation: all nine committee seat rows created", 9, row_count)
	var dialogue_box = DIALOGUE_BOX_SCENE.instantiate()
	h.assert_true("presentation: dialogue scaffold instantiates", dialogue_box != null)
	dialogue_box.free()


# Dialogue hooks on a throwaway instance, driven through the real handlers.
func _case_dialogue(h) -> void:
	var m = _spawn()
	var ui = m.dialogue_ui
	h.assert_eq("dialogue: Chapter 0 beat opens at boot", "beat_ch0_start", String(ui.current.get("id", "")))
	h.assert_true("dialogue: overlay visible at boot", ui.overlay.visible)
	ui.advance()
	h.assert_false("dialogue: overlay closes after the last line", ui.overlay.visible)
	var clara: String = "fishery_local_steward"
	var menu_id: int = hash(clara) & 0x7fffffff
	m.prev_fire_event = false
	m.npc.apply_affection_delta(clara, 15.0)
	m.npc_tab_ui.on_visit_menu_id_pressed(menu_id)
	h.assert_eq("dialogue: visit shows the person visited", clara, String(ui.current.get("speaker", "")))
	h.assert_eq("dialogue: crossing 20 opens Clara's choice", "clara_choice_t1", String(ui.current.get("id", "")))
	h.assert_eq("dialogue: one button per reply", ui.current["choices"].size(), ui.choice_column.get_child_count())
	h.assert_false("dialogue: no Continue while a choice waits", ui.continue_btn.visible)
	var before: Dictionary = _json(m)
	ui.choose(0)
	h.assert_eq("dialogue: choosing shows the reply", "clara_choice_t1_reply", String(ui.current.get("id", "")))
	h.assert_eq("dialogue: choosing changes no game state", [], _diff(before, _json(m), ""))
	ui.advance()
	# The valley starts at the fishery's collapse threshold, so that line plays once, then stops.
	m.npc_tab_ui.on_visit_menu_id_pressed(menu_id)
	h.assert_eq("dialogue: crisis line plays first", "clara_crisis_collapse", String(ui.current.get("id", "")))
	ui.advance()
	m.npc_tab_ui.on_visit_menu_id_pressed(menu_id)
	h.assert_eq("dialogue: crisis line does not repeat", "tier", String(ui.current.get("pool", "")))
	ui.advance()
	m.dialogue_ui.on_new_season()
	h.assert_true("dialogue: still heard while the crisis lasts", ui.heard.has("clara_crisis_collapse"))
	m.fishery.fish_stock = 500.0
	m.dialogue_ui.on_new_season()
	h.assert_false("dialogue: forgotten once the crisis ends", ui.heard.has("clara_crisis_collapse"))
	ui.on_council()
	var speakers: Array = [ui.current["speaker"]] + ui.queue.map(func(l): return l["speaker"])
	h.assert_eq("dialogue: each caretaker chair speaks at first council", ["fishery_caretaker_chair", "forest_caretaker_chair", "mine_caretaker_chair"], speakers)
	h.assert_true("dialogue: Skip offered when lines are waiting", ui.skip_btn.visible)
	ui.clear()
	ui.on_council()
	h.assert_false("dialogue: council stays quiet when nothing changed", ui.is_open())
	m.chapter.start_chapter("hotel_resort", {})
	for elapsed in range(1, 7):
		m.chapter.elapsed_seasons = elapsed
		ui.on_council()
		h.assert_eq("dialogue: Vivian at council, season %d of Ch3" % elapsed, elapsed % 3 == 0, ui.is_open())
		ui.clear()
	m.action_economy.reset()
	m.hotel.tourism_active = true
	m.savings.farm_savings = 100.0
	m._on_visit_hotel_pressed()
	h.assert_close("dialogue: a hotel visit raises Vivian by 5", 5.0, m.npc.get_affection("tourism_developer"))
	h.assert_eq("dialogue: Vivian greets a hotel visit", "tourism_developer", String(ui.current.get("speaker", "")))
	m._deserialize_game(_json(m))
	h.assert_false("dialogue: loading closes the box", ui.is_open())
	h.assert_true("dialogue: loading forgets what was said", ui.heard.is_empty())
	h.assert_false("dialogue: nothing is saved", m._serialize_game().has("dialogue"))
	m.free()


# Prices change when a season begins, hold through it, reach every model, and survive a load.
func _case_prices(h) -> void:
	var m = _spawn()
	h.assert_eq("prices: the first season is at the usual price", "Extract Fishery ($12)", String(m.extract_fishery_btn.text))
	_play_season(m)
	var fish: float = m.market.price("fish")
	h.assert_true("prices: a new season moves them", absf(fish - 1.0) > 0.0001)
	h.assert_close("prices: fishery is paid the market price", fish, m.fishery.fish_price)
	h.assert_close("prices: forest is paid the market price", m.market.price("timber"), m.forest.wood_price)
	h.assert_close("prices: mine is paid the market price", m.market.price("ore"), m.mine.ore_price)
	h.assert_close("prices: farm is paid the market price", m.market.price("produce"), m.farm.crop_price)
	h.assert_eq("prices: the screen shows them", m.market.describe(), String(m.market_label.text))
	h.assert_eq("prices: the button shows what a catch earns", "Extract Fishery ($%d)" % roundi(12.0 * fish), String(m.extract_fishery_btn.text))
	var m2 = _spawn()
	m2._deserialize_game(_json(m))
	h.assert_close("prices: a load restores them to the models", fish, m2.fishery.fish_price)
	m2.free()
	for i in range(3):
		m._on_work_on_farm_pressed()
	m._on_button_pressed()
	h.assert_close("prices: they hold for the whole season", fish, m.fishery.fish_price)
	var old_save: Dictionary = _json(m)
	old_save["models"].erase("market")
	m._deserialize_game(old_save)
	h.assert_close("prices: an older save opens at the usual price", 1.0, m.fishery.fish_price)
	m.free()


func _spawn():
	var tree := Engine.get_main_loop() as SceneTree
	var m = load("res://main.tscn").instantiate()
	tree.root.add_child(m)
	m.random_events.rng.seed = SEED
	return m


# One full season: 4 weeks x 3 farm-labor actions, Convene Council, Begin Next Season.
func _play_season(m) -> void:
	for week in range(4):
		for slot in range(3):
			m._on_work_on_farm_pressed()
		m._on_button_pressed()
	m._on_button_pressed()


func _check_levers(h, m, id: String) -> void:
	var o: Dictionary = m.chapter.last_outcome
	match id:
		"mine_reopening":
			var ceiling: float = float(o.get("mine_ceiling", 0.0))
			h.assert_gt("ch2 passive line yields a mine ceiling", ceiling, 0.0)
			h.assert_close("ch2 lever: mine.capacity_ceiling applied", ceiling, float(m.mine.capacity_ceiling))
		"hotel_resort":
			var mult: float = float(o.get("hotel_demand_multiplier", 0.0))
			h.assert_gt("ch3 passive line yields a demand multiplier", mult, 0.0)
			h.assert_close("ch3 lever: hotel.demand_multiplier applied", mult, float(m.hotel.demand_multiplier))
			if bool(o.get("hotel_force_open", false)):
				h.assert_true("ch3 lever: force-open opened the hotel", bool(m.hotel.tourism_active))
		"town_charter":
			var cm: float = float(o.get("charter_income_multiplier", 1.0))
			h.assert_close("ch4 lever: charter_income_multiplier applied", cm, float(m.charter_income_multiplier))
			if bool(o.get("charter_reserve_wipe", false)):
				h.assert_close("ch4 lever: reserve wiped", 0.0, float(m.surplus_allocation.reserve_fund))


# Serialize at a clean boundary mid-Ch2, load into a fresh scene, and confirm both
# the state and one further season (rng state + lagged prev_* values) match.
func _case_saveload(h, m):
	var m2 = _spawn()
	m2._deserialize_game(_json(m))
	h.assert_eq("saveload: state round-trips (differing paths)", [], _diff(_json(m), _json(m2), ""))
	return m2


# The loaded copy plays the same season as the original run; states must stay identical.
func _check_loaded_twin(h, m, m2) -> void:
	_play_season(m2)
	h.assert_eq("saveload: next season identical to original run", [], _diff(_json(m), _json(m2), ""))
	m2.free()


func _json(m):
	return JSON.parse_string(JSON.stringify(m._serialize_game()))


# Leaf paths where two JSON-parsed values differ (readable failure instead of a 30KB string).
func _diff(a, b, path: String) -> Array:
	var out: Array = []
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		for k in a:
			out.append_array(_diff(a[k], b.get(k), path + "/" + str(k)) if b.has(k) else [path + "/" + str(k) + " (missing)"])
		for k in b:
			if not a.has(k):
				out.append(path + "/" + str(k) + " (extra)")
	elif typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY and a.size() == b.size():
		for i in range(a.size()):
			out.append_array(_diff(a[i], b[i], path + "[%d]" % i))
	elif typeof(a) == TYPE_FLOAT and typeof(b) == TYPE_FLOAT:
		# JSON.stringify keeps ~15 significant digits, so a loaded run drifts ~1e-14.
		if absf(a - b) > 1e-9 * maxf(1.0, absf(a)):
			out.append("%s: %s != %s" % [path, str(a), str(b)])
	elif a != b:
		out.append("%s: %s != %s" % [path, str(a), str(b)])
	return out


func _case_flags_carry(h, m, resolved: Dictionary) -> void:
	h.assert_true("flags: chapter_flags non-empty by Ch4", not m.chapter_flags.is_empty())
	for k in m.chapter_flags:
		h.assert_true("flags: %s carried into Ch4 chapter.flags" % k, m.chapter.flags.has(k))


func _case_finite(h, m) -> void:
	var vals: Dictionary = {
		"trust": m.trust.trust, "reserve": m.surplus_allocation.reserve_fund,
		"fish": m.fishery.fish_stock, "trees": m.forest.tree_stock, "soil": m.farm.soil_fertility,
		"farm_sav": m.savings.farm_savings, "fish_sav": m.savings.fishery_savings,
		"forest_sav": m.savings.forest_savings, "mine_sav": m.savings.mine_savings,
	}
	for k in vals:
		var v: float = float(vals[k])
		h.assert_true("finite after endless seasons: " + k, not is_nan(v) and not is_inf(v))

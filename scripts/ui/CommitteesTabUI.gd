class_name CommitteesTabUI
extends RefCounted

const AssetCatalogScript = preload("res://scripts/ui/AssetCatalog.gd")

var main: Control
var seat_rows_box: VBoxContainer

func setup(m: Control) -> void:
	main = m

func build_tab() -> void:
	var tab_container := main.get_node("VBoxContainer/TabContainer")
	var page := VBoxContainer.new()
	page.name = "Committees"
	tab_container.add_child(page)
	main.committees_label = Label.new()
	main.committees_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(main.committees_label)
	seat_rows_box = VBoxContainer.new()
	seat_rows_box.name = "CommitteeSeatRows"
	seat_rows_box.add_theme_constant_override("separation", 8)
	page.add_child(seat_rows_box)
	var pickers := HBoxContainer.new()
	page.add_child(pickers)
	main.candidate_option = OptionButton.new()
	main.candidate_option.item_selected.connect(on_appoint_picker_changed)
	pickers.add_child(main.candidate_option)
	main.seat_option = OptionButton.new()
	main.seat_option.item_selected.connect(on_appoint_picker_changed)
	pickers.add_child(main.seat_option)
	main.appoint_btn = Button.new()
	main.appoint_btn.text = "Appoint (Council only)"
	main.appoint_btn.pressed.connect(on_appoint_pressed)
	pickers.add_child(main.appoint_btn)
	main.committees_status_label = Label.new()
	page.add_child(main.committees_status_label)
	# Decision Breakdown labels live inside the existing Fishery/Forest tabs.
	main.fish_breakdown_label = Label.new()
	main.fish_breakdown_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	main.get_node("VBoxContainer/TabContainer/Fishery").add_child(main.fish_breakdown_label)
	main.forest_breakdown_label = Label.new()
	main.forest_breakdown_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	main.get_node("VBoxContainer/TabContainer/Forest").add_child(main.forest_breakdown_label)

func env_score() -> float:
	return main.composition.env_score(main.fishery.fish_stock, main.fishery.carrying_capacity, main.forest.tree_stock, main.forest.carrying_capacity)

func seat_status_text(seat: Dictionary, t: float, env: float) -> String:
	var unlocked: bool = main.composition.is_seat_unlocked(seat, t, env)
	match String(seat.get("unlock_rule", "")):
		"first_local": return "Replaceable (appoint a local, aff ≥ 60)"
		"second_local": return "Replaceable (appoint a local, aff ≥ 60)"
		"home_rule": return "Replaceable (Home Rule restored)" if unlocked else "Locked: need env ≥ 60"
		_: return ""

func refresh() -> void:
	if main.committees_label == null:
		return
	var t: float = main.trust.trust
	var env: float = env_score()
	var lines: Array = ["Town Trust: %s | Env Score: %s%%  (Home Rule chair: env ≥ 60)" % [str(snapped(t, 0.1)), str(snapped(env * 100.0, 0.1))], ""]
	for cid in main.composition.COMMITTEES:
		lines.append("%s Committee   (Effective affection: %s)" % [cid.capitalize(), str(snapped(main.composition.get_effective_affection(cid, main.npc), 0.1))])
		for seat in main.composition.get_seats(cid):
			var occ_id = seat["occupant_npc_id"]
			var occ_name: String = "(vacant)" if occ_id == null else String(main.npc.get_npc(occ_id).get("display_name", occ_id))
			var occ_type: String = ""
			if occ_id != null:
				occ_type = "Govt Appointee" if main.npc.is_caretaker(occ_id) else "Local"
			lines.append("  %s — %s (%s) — %s" % [seat["label"], occ_name, occ_type, seat_status_text(seat, t, env)])
		var swap_used: bool = bool(main.composition._swaps_this_season.get(cid, false))
		if swap_used:
			lines.append("  (appointment this season already used)")
		lines.append("")
	main.committees_label.text = "\n".join(lines)
	_refresh_seat_rows(t, env)
	_refresh_appoint_pickers(t, env)

func _refresh_seat_rows(t: float, env: float) -> void:
	if seat_rows_box == null:
		return
	for child in seat_rows_box.get_children():
		child.free()
	for cid in main.composition.COMMITTEES:
		var heading := Label.new()
		heading.text = "%s Committee Seats" % cid.capitalize()
		heading.add_theme_font_size_override("font_size", 16)
		seat_rows_box.add_child(heading)
		for seat in main.composition.get_seats(cid):
			var row := HBoxContainer.new()
			row.name = String(seat.get("seat_id", "Seat"))
			row.custom_minimum_size = Vector2(0, 72)
			row.add_theme_constant_override("separation", 10)
			var portrait := TextureRect.new()
			portrait.name = "Portrait"
			portrait.custom_minimum_size = Vector2(64, 64)
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var occ_id = seat.get("occupant_npc_id", null)
			portrait.texture = AssetCatalogScript.get_portrait("") if occ_id == null else AssetCatalogScript.get_portrait(String(occ_id))
			row.add_child(portrait)
			var details := VBoxContainer.new()
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var occupant := Label.new()
			var occ_name: String = "(vacant)" if occ_id == null else String(main.npc.get_npc(String(occ_id)).get("display_name", occ_id))
			occupant.text = "%s — %s" % [String(seat.get("label", "Seat")), occ_name]
			details.add_child(occupant)
			var status := Label.new()
			var occ_type: String = "" if occ_id == null else ("Govt Appointee" if main.npc.is_caretaker(String(occ_id)) else "Local")
			status.text = "%s%s" % [occ_type + " — " if occ_type != "" else "", seat_status_text(seat, t, env)]
			status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			details.add_child(status)
			row.add_child(details)
			seat_rows_box.add_child(row)

func _refresh_appoint_pickers(t: float, env: float) -> void:
	main.candidate_option.clear()
	main.candidate_option.add_item("— pick candidate —", -1)
	main.candidate_option.set_item_disabled(0, true)
	for n in main.npc.list_locals():
		if float(n.get("affection", 0.0)) >= 60.0:
			main.candidate_option.add_item("%s  (%s)" % [n["display_name"], ", ".join(main.npc_tab_ui.trait_names(n.get("traits", [])))])
			main.candidate_option.set_item_metadata(main.candidate_option.item_count - 1, String(n["id"]))
	main.seat_option.clear()
	main.seat_option.add_item("— pick seat —", -1)
	main.seat_option.set_item_disabled(0, true)
	for cid in main.composition.COMMITTEES:
		for seat in main.composition.get_seats(cid):
			if not main.composition.is_seat_unlocked(seat, t, env):
				continue
			if bool(main.composition._swaps_this_season.get(cid, false)):
				continue
			main.seat_option.add_item("%s / %s" % [cid.capitalize(), seat["label"]])
			main.seat_option.set_item_metadata(main.seat_option.item_count - 1, {"committee": cid, "seat_id": seat["seat_id"]})
	var council: bool = main.action_economy.is_council_phase()
	var civic_locked: bool = main._civic_locked()
	main.appoint_btn.disabled = not council or civic_locked or main.candidate_option.item_count <= 1 or main.seat_option.item_count <= 1
	if civic_locked:
		main.committees_status_label.text = "Appointments unlock after Chapter 0 — focus on the farm first."
	elif not council:
		main.committees_status_label.text = "Appointments occur during the Council Phase (between seasons)."
	else:
		main.committees_status_label.text = "Pick a candidate (aff ≥ 60) and an unlocked seat, then Appoint."

func on_appoint_picker_changed(_idx: int) -> void:
	pass

func on_appoint_pressed() -> void:
	if not main.action_economy.is_council_phase() or main._civic_locked():
		return
	var c_idx: int = main.candidate_option.selected
	var s_idx: int = main.seat_option.selected
	if c_idx <= 0 or s_idx <= 0:
		return
	var npc_id: String = String(main.candidate_option.get_item_metadata(c_idx))
	var seat_meta: Dictionary = main.seat_option.get_item_metadata(s_idx)
	var committee_id: String = String(seat_meta["committee"])
	var seat_id: String = String(seat_meta["seat_id"])
	var n: Dictionary = main.npc.get_npc(npc_id)
	var t: float = main.trust.trust
	var env: float = env_score()
	if not main.composition.can_appoint(n, committee_id, seat_id, t, env):
		main.committees_status_label.text = "Cannot appoint: candidate not eligible for this seat."
		return
	main.composition.appoint(npc_id, committee_id, seat_id, main.npc)
	main.chapter.record_event("appointment", {"npc_id": npc_id, "committee_id": committee_id})
	main.committees_status_label.text = "Appointed %s to %s / %s." % [n["display_name"], committee_id.capitalize(), seat_id]
	refresh()
	main.npc_tab_ui.refresh()
	main.chapter_tab_ui.refresh_tab()

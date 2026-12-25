class_name BackgroundManager
extends RefCounted

const AssetCatalogScript = preload("res://scripts/ui/AssetCatalog.gd")
const StateResolverScript = preload("res://scripts/ui/BackgroundStateResolver.gd")
const SEASON_FADE_SECONDS: float = 2.0
const TAB_FADE_SECONDS: float = 0.35
const BACKGROUND_TINT: Color = Color(0.72, 0.76, 0.76, 1.0)
const TAB_CONTEXTS: Dictionary = {
	"Summary": "global",
	"Farm": "farm",
	"Fishery": "fishery",
	"Forest": "forest",
	"Mine": "mine",
	"Tourism": "tourism",
}

var main: Control
var background_texture: TextureRect
var next_background_texture: TextureRect
var tab_container: TabContainer
var current_context: String = "global"
var current_tier: String = "recovering"
var current_scene_key: String = ""
var resolved_tiers: Dictionary = {}
var _fade_tween: Tween


func setup(root: Control) -> void:
	main = root
	background_texture = main.get_node("BackgroundTexture") as TextureRect
	next_background_texture = main.get_node("BackgroundTextureNext") as TextureRect
	tab_container = main.get_node("VBoxContainer/TabContainer") as TabContainer
	if not tab_container.tab_changed.is_connected(_on_tab_changed):
		tab_container.tab_changed.connect(_on_tab_changed)
	_recompute_tiers()
	current_context = _context_for_tab(tab_container.current_tab)
	current_tier = String(resolved_tiers.get(current_context, "recovering"))
	_set_immediate(current_context, current_tier)


func refresh_for_state(duration: float = SEASON_FADE_SECONDS) -> void:
	_recompute_tiers()
	var next_tier: String = String(resolved_tiers.get(current_context, "recovering"))
	if current_context == "global" and not AssetCatalogScript.has_layered_global() and next_tier == current_tier:
		current_scene_key = _scene_key(current_context, next_tier)
		return
	if _scene_key(current_context, next_tier) != current_scene_key:
		_transition_to(current_context, next_tier, duration)


func show_global(duration: float = TAB_FADE_SECONDS) -> void:
	var tier: String = String(resolved_tiers.get("global", "recovering"))
	_transition_to("global", tier, duration)


func set_contextual_background(context_id: String, duration: float = TAB_FADE_SECONDS) -> void:
	var tier: String = String(resolved_tiers.get(context_id, "recovering"))
	_transition_to(context_id, tier, duration)


func clear_contextual_background(duration: float = TAB_FADE_SECONDS) -> void:
	show_global(duration)


func _on_tab_changed(tab_index: int) -> void:
	var context_id: String = _context_for_tab(tab_index)
	var tier: String = String(resolved_tiers.get(context_id, "recovering"))
	_transition_to(context_id, tier, TAB_FADE_SECONDS)


func _context_for_tab(tab_index: int) -> String:
	if tab_container == null or tab_index < 0 or tab_index >= tab_container.get_tab_count():
		return "global"
	var title: String = tab_container.get_tab_title(tab_index)
	return String(TAB_CONTEXTS.get(title, "town"))


func _recompute_tiers() -> void:
	var snapshot: Dictionary = _build_state_snapshot()
	for context_id in StateResolverScript.CONTEXTS:
		resolved_tiers[context_id] = StateResolverScript.resolve(String(context_id), snapshot)
	resolved_tiers["hotel_phase"] = StateResolverScript.hotel_phase(snapshot)


func _scene_key(context_id: String, tier: String) -> String:
	var layered: bool = AssetCatalogScript.has_layered_global()
	if context_id != "global" and (not layered or AssetCatalogScript.has_context_background(context_id, tier)):
		return context_id + ":" + tier
	var key: String = context_id + (":layered:" if layered else ":flat:") + String(resolved_tiers.get("global", tier))
	for sector in ["farm", "fishery", "forest", "mine", "town"]:
		key += ":" + String(resolved_tiers.get(sector, "recovering"))
	return key + ":" + String(resolved_tiers.get("hotel_phase", "vacant"))


func _texture_for(context_id: String, tier: String) -> Texture2D:
	if AssetCatalogScript.has_layered_global() and (context_id == "global" \
			or not AssetCatalogScript.has_context_background(context_id, tier)):
		return AssetCatalogScript.get_global_scene(resolved_tiers)
	return AssetCatalogScript.get_background(context_id, tier)


func _build_state_snapshot() -> Dictionary:
	var fish_ratio: float = _ratio(main.fishery.fish_stock, main.fishery.carrying_capacity)
	var forest_ratio: float = _ratio(main.forest.tree_stock, main.forest.carrying_capacity)
	var all_savings_nonneg: bool = main.savings.farm_savings >= 0.0 \
		and main.savings.fishery_savings >= 0.0 and main.savings.forest_savings >= 0.0 \
		and main.savings.mine_savings >= 0.0 and main.savings.hotel_savings >= 0.0
	var works_built: int = 0
	for built in main.public_works.is_built.values():
		if bool(built):
			works_built += 1
	return {
		"trust": main.trust.trust,
		"fish_ratio": fish_ratio,
		"forest_ratio": forest_ratio,
		"all_savings_nonneg": all_savings_nonneg,
		"public_works_built": works_built,
		"soil_fertility": main.farm.soil_fertility,
		"farm_savings": main.savings.farm_savings,
		"farm_expanded": main.savings.farm_expanded_1 or main.savings.farm_expanded_2,
		"specialty_crop": main.savings.specialty_crop_unlocked,
		"fishery_upgrade_levels": main.savings.fishery_hab_level + main.savings.fishery_enf_level + main.savings.fishery_gear_level,
		"fishery_hatchery": main.savings.fishery_hatchery,
		"forest_upgrade_levels": main.savings.forest_fire_level + main.savings.forest_seed_level + main.savings.forest_eff_level,
		"forest_lookout": main.savings.forest_lookout,
		"fire_last_season": main.prev_fire_event,
		"mine_open": main.mine.is_open,
		"mine_repair": main.mine.repair_progress,
		"mine_capacity": main.mine.mine_capacity,
		"mine_shoestring": bool(main.chapter_flags.get("mine_shoestring", false)),
		"mine_scaled_back": bool(main.chapter_flags.get("mine_scaled_back", false)),
		"charter_revoked": bool(main.chapter_flags.get("charter_revoked", false)),
		"hotel_active": main.hotel.tourism_active,
		"hotel_construction": main.hotel.construction_progress,
		"env_quality": 0.6 * forest_ratio + 0.4 * fish_ratio,
		"hotel_budget_motel": bool(main.chapter_flags.get("hotel_budget_motel", false)),
		"hotel_eco_resort": bool(main.chapter_flags.get("hotel_eco_resort", false)),
		"visitor_centre": bool(main.public_works.is_built.get("visitor_centre", false)),
	}


func _ratio(value: float, capacity: float) -> float:
	return clampf(value / maxf(1.0, capacity), 0.0, 1.0)


func _transition_to(context_id: String, tier: String, duration: float) -> void:
	var scene_key: String = _scene_key(context_id, tier)
	if scene_key == current_scene_key and _fade_tween == null:
		return
	if duration <= 0.0:
		_set_immediate(context_id, tier)
		return
	_cancel_fade()
	current_context = context_id
	current_tier = tier
	current_scene_key = scene_key
	next_background_texture.texture = _texture_for(context_id, tier)
	next_background_texture.modulate = Color(BACKGROUND_TINT.r, BACKGROUND_TINT.g, BACKGROUND_TINT.b, 0.0)
	_fade_tween = main.create_tween().set_parallel(true)
	_fade_tween.tween_property(background_texture, "modulate:a", 0.0, duration)
	_fade_tween.tween_property(next_background_texture, "modulate:a", 1.0, duration)
	_fade_tween.finished.connect(_finish_fade, CONNECT_ONE_SHOT)


func _cancel_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	if next_background_texture.modulate.a > background_texture.modulate.a:
		var previous: TextureRect = background_texture
		background_texture = next_background_texture
		next_background_texture = previous
	background_texture.modulate = BACKGROUND_TINT
	next_background_texture.modulate = Color(BACKGROUND_TINT.r, BACKGROUND_TINT.g, BACKGROUND_TINT.b, 0.0)


func _finish_fade() -> void:
	var previous: TextureRect = background_texture
	background_texture = next_background_texture
	next_background_texture = previous
	background_texture.modulate = BACKGROUND_TINT
	next_background_texture.modulate = Color(BACKGROUND_TINT.r, BACKGROUND_TINT.g, BACKGROUND_TINT.b, 0.0)
	next_background_texture.texture = null
	_fade_tween = null


func _set_immediate(context_id: String, tier: String) -> void:
	_cancel_fade()
	current_context = context_id
	current_tier = tier
	current_scene_key = _scene_key(context_id, tier)
	background_texture.texture = _texture_for(context_id, tier)
	background_texture.modulate = BACKGROUND_TINT
	next_background_texture.texture = null
	next_background_texture.modulate = Color(BACKGROUND_TINT.r, BACKGROUND_TINT.g, BACKGROUND_TINT.b, 0.0)

class_name AssetCatalog
extends RefCounted

const PORTRAIT_DIR: String = "res://assets/portraits/"
const PORTRAIT_PLACEHOLDER: String = "res://assets/portraits/_placeholder.png"
const PORTRAIT_PLACEHOLDER_SOURCE: String = "res://assets/portraits/_placeholder.svg"
const BACKGROUND_DIR: String = "res://assets/backgrounds/"
const SETTINGS_DIR: String = "res://assets/settings/"
const MUSIC_DIR: String = "res://assets/music/"
const BACKGROUND_PLACEHOLDER: String = "res://assets/backgrounds/_placeholder.png"
const BACKGROUND_PLACEHOLDER_SOURCE: String = "res://assets/backgrounds/_placeholder.svg"
const PORTRAIT_EXPRESSIONS: Array = ["neutral", "warm", "concerned", "firm"]
const BACKGROUND_TIERS: Array = ["distressed", "recovering", "flourishing"]
const GLOBAL_SECTORS: Array = ["forest", "mine", "town", "fishery", "farm"]

static var _portrait_cache: Dictionary = {}
static var _background_cache: Dictionary = {}
static var _audio_cache: Dictionary = {}


static func get_portrait(npc_id: String, expression: String = "neutral") -> Texture2D:
	var safe_expression: String = expression if expression in PORTRAIT_EXPRESSIONS else "neutral"
	var key: String = "%s::%s" % [npc_id if npc_id != "" else "_placeholder", safe_expression]
	if _portrait_cache.has(key):
		return _portrait_cache[key]
	var candidates: Array = []
	if npc_id != "":
		if safe_expression != "neutral":
			candidates.append(PORTRAIT_DIR + npc_id + "__" + safe_expression + ".png")
		candidates.append(PORTRAIT_DIR + npc_id + ".png")
	var texture: Texture2D = _load_first_texture(candidates, PORTRAIT_PLACEHOLDER, PORTRAIT_PLACEHOLDER_SOURCE)
	_portrait_cache[key] = texture
	return texture


static func get_background(context_id: String = "global", tier: String = "recovering") -> Texture2D:
	var safe_context: String = context_id if context_id != "" else "global"
	var safe_tier: String = tier if tier in BACKGROUND_TIERS else "recovering"
	var key: String = "%s::%s" % [safe_context, safe_tier]
	if _background_cache.has(key):
		return _background_cache[key]
	var candidates: Array = []
	if safe_context == "global":
		candidates.append(BACKGROUND_DIR + "global__" + safe_tier + ".png")
	else:
		candidates.append(SETTINGS_DIR + safe_context + "__" + safe_tier + ".png")
		candidates.append(BACKGROUND_DIR + "global__" + safe_tier + ".png")
	# Phase 5 compatibility: a single global.png remains a valid fallback.
	candidates.append(BACKGROUND_DIR + "global.png")
	var texture: Texture2D = _load_first_texture(candidates, BACKGROUND_PLACEHOLDER, BACKGROUND_PLACEHOLDER_SOURCE)
	_background_cache[key] = texture
	return texture


static func has_layered_global() -> bool:
	for tier in BACKGROUND_TIERS:
		if not _asset_exists(BACKGROUND_DIR + "global_base__" + String(tier) + ".png"):
			return false
	for sector in GLOBAL_SECTORS:
		for tier in BACKGROUND_TIERS:
			if not _asset_exists(BACKGROUND_DIR + "global_" + String(sector) + "__" + String(tier) + ".png"):
				return false
	return _asset_exists(BACKGROUND_DIR + "global_hotel__recovering.png") \
		and _asset_exists(BACKGROUND_DIR + "global_hotel__flourishing.png")


static func has_context_background(context_id: String, tier: String) -> bool:
	return _asset_exists(SETTINGS_DIR + context_id + "__" + tier + ".png")


static func get_global_scene(tiers: Dictionary) -> Texture2D:
	var overall: String = String(tiers.get("global", "recovering"))
	var base: Texture2D = _load_texture(BACKGROUND_DIR + "global_base__" + overall + ".png", "", "")
	if base == null:
		return get_background("global", overall)
	var scene: Image = base.get_image()
	scene.convert(Image.FORMAT_RGBA8)
	for sector in GLOBAL_SECTORS:
		var tier: String = String(tiers.get(sector, "recovering"))
		_blend_global_layer(scene, "global_" + String(sector) + "__" + tier + ".png")
	match String(tiers.get("hotel_phase", "vacant")):
		"building": _blend_global_layer(scene, "global_hotel__recovering.png")
		"complete": _blend_global_layer(scene, "global_hotel__flourishing.png")
	return ImageTexture.create_from_image(scene)


static func _blend_global_layer(scene: Image, name: String) -> void:
	var layer: Texture2D = _load_texture(BACKGROUND_DIR + name, "", "")
	if layer == null:
		return
	var pixels: Image = layer.get_image()
	pixels.convert(Image.FORMAT_RGBA8)
	scene.blend_rect(pixels, Rect2i(Vector2i.ZERO, pixels.get_size()), Vector2i.ZERO)


static func _asset_exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(ProjectSettings.globalize_path(path))


# Null when the file is absent: missing audio is silence, never an error.
static func get_music(track_id: String) -> AudioStream:
	if track_id == "":
		return null
	if not _audio_cache.has(track_id):
		_audio_cache[track_id] = _load_audio(MUSIC_DIR + track_id + ".ogg")
	return _audio_cache[track_id]


static func get_cue(cue_id: String) -> AudioStream:
	return get_music("cue_" + cue_id)


static func _load_audio(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	var absolute_path: String = ProjectSettings.globalize_path(path)
	return AudioStreamOggVorbis.load_from_file(absolute_path) if FileAccess.file_exists(absolute_path) else null


static func clear_caches() -> void:
	_portrait_cache.clear()
	_background_cache.clear()
	_audio_cache.clear()


static func _load_first_texture(candidates: Array, fallback: String, source_fallback: String) -> Texture2D:
	for candidate in candidates:
		var texture: Texture2D = _load_texture(String(candidate), "", "")
		if texture != null:
			return texture
	return _load_texture("", fallback, source_fallback)


static func _load_texture(candidate: String, fallback: String, source_fallback: String) -> Texture2D:
	if candidate != "" and ResourceLoader.exists(candidate):
		var loaded = load(candidate)
		if loaded is Texture2D:
			return loaded
	if candidate != "" and FileAccess.file_exists(ProjectSettings.globalize_path(candidate)):
		var direct_candidate: Texture2D = _load_image_texture(candidate)
		if direct_candidate != null:
			return direct_candidate
	if fallback != "" and ResourceLoader.exists(fallback):
		var fallback_loaded = load(fallback)
		if fallback_loaded is Texture2D:
			return fallback_loaded
	var direct_fallback: Texture2D = _load_image_texture(fallback) if fallback != "" else null
	if direct_fallback != null:
		return direct_fallback
	if source_fallback != "" and ResourceLoader.exists(source_fallback):
		var source_loaded = load(source_fallback)
		if source_loaded is Texture2D:
			return source_loaded
	return _load_image_texture(source_fallback) if source_fallback != "" else null


static func _load_image_texture(path: String) -> Texture2D:
	if path == "" or not path.begins_with("res://"):
		return null
	var absolute_path: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(absolute_path):
		return null
	var image := Image.new()
	if image.load(absolute_path) != OK:
		return null
	return ImageTexture.create_from_image(image)

class_name MusicManager
extends RefCounted

# Plays the season's music and short cues. Presentation only: nothing here is
# saved with the game, and missing audio means silence.

const AssetCatalogScript = preload("res://scripts/ui/AssetCatalog.gd")
const ResolverScript = preload("res://scripts/ui/MusicStateResolver.gd")
const SETTINGS_PATH: String = "user://settings.cfg"
const DEFAULT_VOLUME: float = 0.7
const FADE_SECONDS: float = 2.5
const TURN_FADE_SECONDS: float = 4.0
const PAGE_DELAY_SECONDS: float = 3.0
const NEXT_SEASON_SECONDS: float = 5.535
const REPLAY_GAP_SECONDS: float = 20.0
const CUE_OVERLAP_SECONDS: float = 1.0
const SILENT_DB: float = -60.0

var main: Control
var active_player: AudioStreamPlayer
var idle_player: AudioStreamPlayer
var cue_player: AudioStreamPlayer
var volume_slider: HSlider
var current_id: String = ""  # track playing, about to play, or resting before a repeat
var last_cue: String = ""
var _wanted_id: String = ""  # what the next play should be
var _season: int = -1
var _distressed_starts: int = 0
var _cues: Array = []
var _verdict: String = ""
var _collapsed_before: bool = false
var _fade_tween: Tween
var _start_tween: Tween
var _page_tween: Tween


func setup(root: Control) -> void:
	main = root
	active_player = main.get_node("MusicPlayer") as AudioStreamPlayer
	idle_player = main.get_node("MusicPlayerNext") as AudioStreamPlayer
	cue_player = main.get_node("CuePlayer") as AudioStreamPlayer
	for player in [active_player, idle_player]:
		player.finished.connect(_on_music_finished.bind(player))


func add_volume_control(header: Control) -> void:
	var label := Label.new()
	label.text = "Sound"
	header.add_child(label)
	volume_slider = HSlider.new()
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.custom_minimum_size = Vector2(110, 0)
	volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_slider.tooltip_text = "Music and cues. All the way left is off."
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	volume_slider.value = clampf(float(config.get_value("audio", "volume", DEFAULT_VOLUME)), 0.0, 1.0)
	_apply_volume(volume_slider.value)
	volume_slider.value_changed.connect(_on_volume_changed)
	header.add_child(volume_slider)


func offer_cue(id: String) -> void:
	_cues.append(id)


# Only the first season of a run of fires or collapses is announced.
func note_disasters(fire_now: bool, fire_before: bool, collapsed_now: bool) -> void:
	if (fire_now and not fire_before) or (collapsed_now and not _collapsed_before):
		offer_cue("disaster")
	_collapsed_before = collapsed_now


func on_chapter_outcome(result: Dictionary) -> void:
	var outcome: String = String(result.get("outcome", ""))
	offer_cue(ResolverScript.chapter_cue(outcome))
	_verdict = ResolverScript.verdict_track(String(result.get("chapter_id", "")), outcome)


# Call before refreshing a loaded game.
func reset() -> void:
	_kill(_page_tween)
	cue_player.stop()
	_season = -1
	_distressed_starts = 0
	_cues.clear()
	_verdict = ""
	_collapsed_before = main.fishery.fish_stock <= main.fishery.carrying_capacity * 0.05


# Call once per click, after the season and the background tiers are settled.
func refresh() -> void:
	var tier := String(main.background_manager.resolved_tiers.get("global", "recovering"))
	_wanted_id = ResolverScript.track_id(main.season, tier)
	# Count settled season starts only. Consume the run even if a verdict or
	# higher-priority cue wins, so a skipped recovery never plays later.
	if main.season != _season:
		if tier == "distressed":
			_distressed_starts += 1
		else:
			if _distressed_starts >= 2 and tier in ["recovering", "flourishing"]:
				offer_cue("recovery")
			_distressed_starts = 0
	var verdict_stream: AudioStream = AssetCatalogScript.get_music(_verdict)
	var verdict_id: String = _verdict
	_verdict = ""
	if verdict_stream != null:
		_kill(_page_tween)
		_cues.clear()
		_season = main.season
		_switch_to(verdict_id, 0.0)
		return
	if main.season != _season:
		_kill(_page_tween)
	var delay: float = _play_best_cue()
	# Within a season the music carries on; a new arrangement waits for the next play.
	if main.season == _season:
		return
	_season = main.season
	_switch_to(_wanted_id, delay, delay > 0.0 and last_cue == "season_turn")


func _play_best_cue() -> float:
	var candidates: Array = ResolverScript.by_priority(_cues)
	_cues.clear()
	for id in candidates:
		var stream: AudioStream = AssetCatalogScript.get_cue(String(id))
		if stream != null:
			_kill(_page_tween)
			last_cue = String(id)
			if id == "season_turn":
				_page_tween = main.create_tween()
				_page_tween.tween_interval(PAGE_DELAY_SECONDS)
				_page_tween.tween_callback(_play_page.bind(stream))
				return NEXT_SEASON_SECONDS
			cue_player.stream = stream
			cue_player.play()
			return maxf(0.0, stream.get_length() - CUE_OVERLAP_SECONDS)
	return 0.0


func _play_page(stream: AudioStream) -> void:
	cue_player.stream = stream
	cue_player.play()


func _stream_for(id: String) -> AudioStream:
	var stream: AudioStream = AssetCatalogScript.get_music(id)
	return stream if stream != null else AssetCatalogScript.get_music(ResolverScript.alternate_track_id(id))


func _switch_to(id: String, delay: float, page_turn: bool = false) -> void:
	_kill(_start_tween)
	_kill(_fade_tween)
	idle_player.stop()
	var leaving: AudioStreamPlayer = active_player
	active_player = idle_player
	idle_player = leaving
	if leaving.playing:
		_fade_tween = main.create_tween()
		if page_turn:
			# Match the audition's raised cosine in amplitude, not decibels.
			var fade := _fade_tween.tween_property(leaving, "volume_linear", 0.0, TURN_FADE_SECONDS)
			fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		else:
			_fade_tween.tween_property(leaving, "volume_db", SILENT_DB, FADE_SECONDS)
		_fade_tween.tween_callback(leaving.stop)
	current_id = id
	if delay > 0.0:
		_start_after(delay)
	else:
		_start()


func _start_after(seconds: float) -> void:
	_start_tween = main.create_tween()
	_start_tween.tween_interval(seconds)
	_start_tween.tween_callback(_start)


func _start() -> void:
	active_player.stream = _stream_for(current_id)
	if active_player.stream == null:
		return
	active_player.volume_db = 0.0
	active_player.play()


func _on_music_finished(player: AudioStreamPlayer) -> void:
	if player != active_player:
		return
	current_id = _wanted_id
	_start_after(REPLAY_GAP_SECONDS)


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


func _on_volume_changed(value: float) -> void:
	_apply_volume(value)
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("audio", "volume", value)
	config.save(SETTINGS_PATH)


func _apply_volume(value: float) -> void:
	AudioServer.set_bus_mute(0, value <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001)))

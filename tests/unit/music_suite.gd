extends RefCounted

# Music selection and playback rules. Streams are injected into the catalog
# cache, so the suite passes with assets/music empty or full.

const ResolverScript = preload("res://scripts/ui/MusicStateResolver.gd")
const AssetCatalogScript = preload("res://scripts/ui/AssetCatalog.gd")
const MusicManagerScript = preload("res://scripts/ui/MusicManager.gd")
const MAIN_SCENE: String = "res://main.tscn"


func run(h) -> Dictionary:
	h.begin("music")
	_case_resolver(h)
	_case_catalog(h)
	_case_manager(h)
	_case_recovery(h)
	AssetCatalogScript.clear_caches()
	return h.end()


func _case_resolver(h) -> void:
	var names: Array = ["spring", "summer", "fall", "winter"]
	for i in range(4):
		h.assert_eq("track: distressed " + names[i], names[i] + "__distressed", ResolverScript.track_id(i, "distressed"))
		for tier in ["recovering", "flourishing", "unknown"]:
			h.assert_eq("track: %s %s" % [tier, names[i]], names[i] + "__full", ResolverScript.track_id(i, tier))
	h.assert_eq("alternate of full", "fall__distressed", ResolverScript.alternate_track_id("fall__full"))
	h.assert_eq("alternate of distressed", "fall__full", ResolverScript.alternate_track_id("fall__distressed"))
	h.assert_eq("verdict has no alternate", "", ResolverScript.alternate_track_id("charter_saved"))
	h.assert_eq("cue: partial is a setback", "chapter_setback", ResolverScript.chapter_cue("partial"))
	h.assert_eq("cue: success", "chapter_success", ResolverScript.chapter_cue("success"))
	h.assert_eq("verdict: saved", "charter_saved", ResolverScript.verdict_track("town_charter", "success"))
	h.assert_eq("verdict: revoked", "charter_revoked", ResolverScript.verdict_track("town_charter", "failure"))
	h.assert_eq("verdict: probation has none", "", ResolverScript.verdict_track("town_charter", "partial"))
	h.assert_eq("verdict: only the last chapter", "", ResolverScript.verdict_track("hotel_resort", "success"))
	h.assert_eq("cue priority", ["chapter_setback", "disaster", "recovery", "season_turn"],
		ResolverScript.by_priority(["season_turn", "recovery", "disaster", "nonsense", "chapter_setback"]))


func _case_catalog(h) -> void:
	h.assert_true("catalog: missing track is null", AssetCatalogScript.get_music("no_such_track") == null)
	h.assert_true("catalog: missing cue is null", AssetCatalogScript.get_cue("no_such_cue") == null)
	h.assert_true("catalog: empty id is null", AssetCatalogScript.get_music("") == null)


func _case_manager(h) -> void:
	_install({})
	var m = load(MAIN_SCENE).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	var music = m.music_manager
	h.assert_eq("boot: distressed spring is selected", "spring__distressed", music.current_id)
	h.assert_false("boot: no audio means silence", music.active_player.playing)
	h.assert_false("music state is not saved", m._serialize_game().has("music"))

	_install({"spring__full": 30.0, "summer__full": 30.0, "cue_season_turn": 1.0, "cue_council": 2.0})
	music._season = -1
	music.refresh()
	h.assert_true("one arrangement stands in for the other", music.active_player.playing)
	var player = music.active_player
	var stream = player.stream
	for i in range(3):
		music.refresh()
	h.assert_true("refresh in the same season keeps the same player", music.active_player == player and player.stream == stream)
	h.assert_eq("no cue offered, none played", "", music.last_cue)

	m.background_manager.resolved_tiers["global"] = "recovering"
	music.refresh()
	h.assert_eq("a new arrangement waits for the next play", "spring__distressed", music.current_id)
	music._on_music_finished(music.active_player)
	h.assert_eq("the repeat uses the new arrangement", "spring__full", music.current_id)

	music.offer_cue("council")
	music.offer_cue("chapter_success")
	music.refresh()
	h.assert_eq("a cue without audio gives way to one that has it", "council", music.last_cue)
	m.season = 1
	music.offer_cue("season_turn")
	music.refresh()
	h.assert_eq("a new season changes track", "summer__full", music.current_id)
	h.assert_false("the new track waits for the cue", music.active_player.playing)
	music._fade_tween.custom_step(2.0)
	h.assert_true("half amplitude after two seconds", is_equal_approx(player.volume_linear, 0.5))
	music._page_tween.custom_step(2.95)
	h.assert_true("page waits for the fade", music.cue_player.stream == AssetCatalogScript.get_cue("council"))
	music._page_tween.custom_step(0.1)
	h.assert_true("page at three seconds", music.cue_player.stream == AssetCatalogScript.get_cue("season_turn"))
	music._fade_tween.custom_step(2.01)
	h.assert_false("old track stops after four seconds", player.playing)
	music._start_tween.custom_step(5.53)
	h.assert_false("space after the page", music.active_player.playing)
	music._start_tween.custom_step(0.01)
	h.assert_true("then plays", music.active_player.playing)
	m.season = 2
	music.refresh()
	h.assert_eq("a season without audio is still selected", "fall__full", music.current_id)
	h.assert_false("and is silent", music.active_player.playing)
	h.assert_true("while the old track fades", music.idle_player.playing)

	_install({"charter_saved": 50.0, "cue_chapter_success": 4.0})
	music.last_cue = ""
	music.on_chapter_outcome({"chapter_id": "town_charter", "outcome": "success"})
	m.season = 3
	music.refresh()
	h.assert_eq("the verdict piece replaces the season track", "charter_saved", music.current_id)
	h.assert_eq("and the chapter cue", "", music.last_cue)
	music._on_music_finished(music.active_player)
	h.assert_eq("then the season returns", "winter__full", music.current_id)

	music._cues.clear()
	music._collapsed_before = false
	music.note_disasters(true, false, false)
	h.assert_eq("first fire is announced", ["disaster"], music._cues)
	music.note_disasters(true, true, false)
	h.assert_eq("a second fire in a row is not", 1, music._cues.size())
	music.note_disasters(false, true, true)
	music.note_disasters(false, false, true)
	h.assert_eq("a collapse is announced once", 2, music._cues.size())
	music.reset()
	h.assert_true("reset drops waiting cues", music._cues.is_empty())
	m.free()


func _turn(m, tier: String) -> String:
	m.background_manager.resolved_tiers["global"] = tier
	m.season = (m.season + 1) % 4
	m.music_manager.offer_cue("season_turn")
	m.music_manager.refresh()
	return m.music_manager.last_cue


func _case_recovery(h) -> void:
	_install({"cue_recovery": 5.25, "cue_season_turn": 1.0, "cue_disaster": 4.0})
	var m = load(MAIN_SCENE).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	var music = m.music_manager
	var saved = m._serialize_game()
	music.refresh()
	m.background_manager.resolved_tiers["farm"] = "flourishing"
	music.refresh()
	h.assert_eq("same-season refreshes do not count", "season_turn", _turn(m, "recovering"))
	_turn(m, "distressed")
	_turn(m, "distressed")
	h.assert_eq("two distressed starts earn recovery", "recovery", _turn(m, "recovering"))
	h.assert_true("recovery plays in place of paper", music.cue_player.stream == AssetCatalogScript.get_cue("recovery"))
	_turn(m, "distressed")
	h.assert_eq("one fresh start is insufficient", "season_turn", _turn(m, "flourishing"))
	_turn(m, "distressed")
	_turn(m, "distressed")
	music.offer_cue("disaster")
	h.assert_eq("disaster wins", "disaster", _turn(m, "recovering"))
	h.assert_eq("skipped recovery expires", "season_turn", _turn(m, "recovering"))
	_turn(m, "distressed")
	_turn(m, "distressed")
	m._deserialize_game(saved)
	h.assert_false("load is silent on cue player", music.cue_player.playing)
	h.assert_eq("load forgets prior distress", "season_turn", _turn(m, "recovering"))
	m._deserialize_game(saved)
	_turn(m, "distressed")
	h.assert_eq("load counts as first start", "recovery", _turn(m, "flourishing"))
	_install({"cue_season_turn": 1.0})
	_turn(m, "distressed")
	_turn(m, "distressed")
	h.assert_eq("missing recovery falls back to paper", "season_turn", _turn(m, "recovering"))
	m.free()


# Replace every known id, so installed files never leak into the checks.
func _install(lengths: Dictionary) -> void:
	AssetCatalogScript.clear_caches()
	var ids: Array = ["charter_saved", "charter_revoked"]
	for season in ResolverScript.SEASON_IDS:
		ids.append_array([season + "__full", season + "__distressed"])
	for cue in ResolverScript.CUE_PRIORITY:
		ids.append("cue_" + cue)
	for id in ids:
		AssetCatalogScript._audio_cache[id] = _silence(float(lengths[id])) if lengths.has(id) else null


func _silence(seconds: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(int(seconds * 8000))
	stream.data = data
	return stream

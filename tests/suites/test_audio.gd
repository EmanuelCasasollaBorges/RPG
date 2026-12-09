extends TestSuite
## Motor de áudio: catálogo, limites, passagens da música, ambiente e volumes.

const _FILE := "effects/interface/confirm_1.wav"
const _MISSING := "effects/interface/nothing_here.wav"

var _cache: StreamCache
var _sounds: SoundPlayer


func test_every_sound_of_the_catalogue_opens() -> void:
	var content := {}
	for folder: String in AudioLibrary._SPECS:
		content[folder] = AudioLibrary._get_all(folder)
		check(not content[folder].is_empty(), "há algo em %s" % folder)
	check(AudioLibrary.find_problems(content).is_empty(), "catálogo sem problemas")
	for sound: Dictionary in content.sounds.values():
		for file in AudioLibrary.get_files(sound):
			var stream := load(StreamCache.get_path_of(file)) as AudioStreamWAV
			check(stream != null and stream.get_length() > 0.04, "%s abre" % file)
			var is_loop := stream != null and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
			check(is_loop == sound.loop, "%s repete só se for contínuo" % file)
	for track: Dictionary in content.tracks.values():
		var stream := load(StreamCache.get_path_of(track.file)) as AudioStream
		check(stream != null and stream.get_length() > 20.0, "%s abre" % track.id)


func test_catalogue_explains_its_mistakes() -> void:
	var sound: Dictionary = SchemaReader.new().read(
		{"id": "a", "file": "nothing_#.wav", "count": 2}, AudioSchema.SOUND, ""
	)
	var content := {
		"sounds": {"a": sound},
		"sets": {"s": {"id": "s", "sounds": {"hit": "ghost"}}},
		"tracks": {},
		"playlists": {"p": {"id": "p", "tracks": ["lost"], "pause": [9, 2]}},
		"ambiences": {"m": {"id": "m", "beds": [{"sound": "a"}], "calls": []}},
		"scenes": {"n": {"id": "n", "music": "none", "ambience": ""}},
		"cues": {"c": {
			"id": "c", "sound": "", "music": "", "until": [{"event": "sang"}],
			"on": {"event": "map_entered", "color": "red"},
		}},
	}
	var text := "\n".join(AudioLibrary.find_problems(content))
	for expected: String in [
		"a: não existe o arquivo 'nothing_1.wav'", "a: não existe o arquivo 'nothing_2.wav'",
		"s: 'ghost' não existe", "p: 'lost' não existe", "p: o intervalo [9, 2] está invertido",
		"m: 'a' deveria ser contínuo", "n: 'none' não existe", "c: o evento 'sang' não existe",
		"c: o evento 'map_entered' não tem 'color'",
	]:
		check(expected in text, expected)


func test_every_scene_has_music_and_ambience() -> void:
	for setting: String in CampaignSchema.SETTINGS + [CampaignSchema.CAMP_SETTING]:
		for mood in CampaignSchema.MOODS:
			for period in CampaignSchema.PERIODS:
				for kind in CampaignSchema.SOUND_KINDS:
					check(
						not AudioLibrary.choose(kind, setting, mood, period).is_empty(),
						"%s em %s, %s, %s" % [kind, setting, mood, period]
					)
	var expected := {
		["menu", "", ""]: "menu", ["creation", "", ""]: "creation",
		["village", "calm", "morning"]: "village_day", ["village", "calm", "night"]: "village_night",
		["house", "cheerful", "afternoon"]: "village_day", ["tavern", "cheerful", "night"]: "tavern",
		["forest", "mysterious", "morning"]: "forest", ["forest", "mysterious", "night"]: "mystery",
		["cave", "tense", "morning"]: "cave", ["camp", "calm", "night"]: "camp",
		["village", "tense", "morning"]: "mystery", ["village", "triumphant", "dusk"]: "triumph",
		["house", "sad", "morning"]: "sorrow", ["battle", "tense", "night"]: "battle",
	}
	for scene: Array in expected:
		var found := AudioLibrary.choose("music", scene[0], scene[1], scene[2])
		check(found == expected[scene], "%s toca %s, não %s" % [scene, expected[scene], found])
	for scene: Dictionary in AudioLibrary._get_all("scenes").values():
		var known_settings: Array = CampaignSchema.SETTINGS + AudioSchema.SCREENS \
				+ [CampaignSchema.CAMP_SETTING, CampaignSchema.BATTLE_SETTING]
		check(scene.when.setting.all(known_settings.has), "%s: lugares" % scene.id)
		check(scene.when.mood.all(CampaignSchema.MOODS.has), "%s: climas" % scene.id)
		check(scene.when.period.all(CampaignSchema.PERIODS.has), "%s: horas" % scene.id)


func test_repeated_sounds_do_not_pile_up() -> void:
	_create_sounds()
	var step := _create_sound("step", {"voices": 3, "gap": 60})
	check(_sounds.play(step), "toca")
	check(not _sounds.play(step), "dois no mesmo instante são um só")
	for _time in 6:
		await wait_frames(5)
		_sounds.play(step)
	check(_sounds.get_voice_count() <= 3, "no máximo três iguais juntos")
	_sounds.queue_free()


func test_important_sounds_take_the_place_of_others() -> void:
	_create_sounds()
	for index in SoundPlayer.MAX_VOICES + 10:
		_sounds.play(_create_sound("low_%d" % index, {"priority": "low"}))
	check(_sounds.get_voice_count() == SoundPlayer.MAX_VOICES, "há um limite para tudo")
	check(_sounds.play(_create_sound("high", {"priority": "high"})), "o importante entra")
	check(_sounds.get_voice_count() == SoundPlayer.MAX_VOICES, "no lugar de outro")
	for index in SoundPlayer.MAX_VOICES:
		_sounds.play(_create_sound("top_%d" % index, {"priority": "top"}))
	check(not _sounds.is_playing("high"), "o mais importante fica")
	check(not _sounds.play(_create_sound("late", {"priority": "low"})), "o menos importante espera")
	_sounds.queue_free()


func test_notices_of_a_group_never_overlap() -> void:
	_create_sounds()
	_sounds.play(_create_sound("updated", {"group": "notice", "ducks": true}))
	check(_sounds.is_ducking(), "um aviso abaixa a música")
	check(not _sounds.play(_create_sound("other", {"group": "notice"})), "o igual não entra")
	check(_sounds.play(_create_sound("done", {"group": "notice", "priority": "top"})), "o maior entra")
	check(not _sounds.is_playing("updated"), "e o menor se cala")
	check(not _sounds.is_ducking(), "a música volta")
	_sounds.queue_free()


func test_the_same_variation_never_repeats_at_once() -> void:
	_create_sounds()
	var sound := AudioLibrary.find_sound("step_grass")
	var last := -1
	for _time in 200:
		var variation := _sounds._pick_variation(sound)
		check(variation != last and variation >= 0 and variation < sound.count, "outra variação")
		_sounds._last_variations[sound.id] = variation
		last = variation
	_sounds.queue_free()


func test_missing_and_invalid_files_are_silent() -> void:
	_create_sounds()
	check(not _sounds.play(_create_sound("gone", {"file": _MISSING})), "ausente não toca")
	check(_cache.is_broken(_MISSING), "e não é tentado de novo")
	# Existe, mas não é um som.
	check(not _sounds.play(_create_sound("image", {"file": "../ui/village.png"})), "inválido não toca")
	_cache.request_music(_MISSING)
	check(not _cache.is_loading(_MISSING) and _cache.take_music(_MISSING) == null, "música ausente")
	check(_sounds.get_voice_count() == 0, "nada ficou aberto")
	AudioManager.play("does_not_exist")
	AudioManager.play("")
	AudioManager.play_from("no_set", "hit", Vector2.ZERO)
	_sounds.queue_free()


func test_the_world_stops_with_the_game_and_menus_do_not() -> void:
	_create_sounds()
	_sounds.play(_create_sound("world", {}), Vector2.ZERO)
	_sounds.play(_create_sound("menu", {"channel": "interface"}))
	get_tree().paused = true
	await wait_frames(2)
	var world := _find_voice("world")
	var menu := _find_voice("menu")
	check(not world.can_process() and menu.can_process(), "só o mundo para")
	get_tree().paused = false
	_sounds.stop_world()
	check(not _sounds.is_playing("world") and _sounds.is_playing("menu"), "o mundo fechou")
	_sounds.queue_free()


func test_music_does_not_restart_and_crosses_smoothly() -> void:
	var music := _create_music()
	music.play("village_day")
	await _wait_music(music)
	var deck := music._decks[music._current]
	var track := music.track_id
	music.play("village_day")
	check(music.track_id == track and music._decks[music._current] == deck, "o mesmo pedido não muda nada")
	await wait_frames(240)
	check(is_equal_approx(deck.level, 1.0), "entrou por inteiro")

	music.play("forest")
	await _wait_music(music)
	await wait_frames(30)
	check(music.get_open_count() == 2, "as duas soam durante a passagem")
	check(deck.level > 0.5 and deck.level < 1.0, "a antiga sai aos poucos")
	await wait_frames(300)
	check(music.get_open_count() == 1, "só uma fica na memória")
	check(not deck.player.playing and deck.player.stream == null, "a antiga foi liberada")
	music.queue_free()


func test_music_returns_to_where_it_stopped() -> void:
	var music := _create_music()
	music.play("forest", 0.0)
	await _wait_music(music)
	var track := music.track_id
	music._decks[music._current].player.seek(40.0)
	await _wait_real(0.1)
	music.play("battle")
	await _wait_music(music)
	check(music.track_id in AudioLibrary.find_playlist("battle").tracks, "a luta tem a dela")
	music.play("forest")
	await _wait_music(music)
	await _wait_real(0.1)
	check(music.track_id == track, "a mesma faixa")
	check(music.get_position() >= 39.0, "de onde parou: %.1f" % music.get_position())
	music.queue_free()


func test_playlist_moves_on_after_a_pause() -> void:
	var music := _create_music()
	music.play("village_day", 0.0)
	await _wait_music(music)
	var first := music.track_id
	music._decks[music._current].player.finished.emit()
	check(not music.is_sounding() and music._wait >= 15.0, "há um silêncio entre as faixas")
	await wait_frames(60 * 36)
	await _wait_music(music)
	check(music.is_sounding() and music.track_id != first, "a seguinte é outra")

	music.play("victory", 0.0)
	await _wait_music(music)
	music._decks[music._current].player.finished.emit()
	await wait_frames(120)
	check(not music.is_sounding() and music.playlist_id == "victory", "uma vez só")
	music.play("")
	check(music.playlist_id.is_empty(), "silêncio")
	music.queue_free()


func test_broken_tracks_are_skipped() -> void:
	var music := _create_music()
	var files: Array = AudioLibrary.find_playlist("tavern").tracks.map(
		func(id: String) -> String: return AudioLibrary.find_track(id).file
	)
	_cache._broken[files[0]] = true
	_cache._broken[files[1]] = true
	music.play("tavern")
	await _wait_music(music)
	check(AudioLibrary.find_track(music.track_id).file == files[2], "toca a que abre")
	_cache._broken[files[2]] = true
	music.play("")
	await wait_frames(200)
	music.play("tavern")
	await wait_frames(10)
	check(music.track_id.is_empty() and not music.is_sounding(), "sem nenhuma, silêncio e nada trava")
	music.queue_free()


func test_fast_changes_leave_only_the_last_music() -> void:
	var music := _create_music()
	for id: String in ["menu", "creation", "village_day", "battle", "forest", "camp"]:
		music.play(id)
		await wait_frames(2)
	await _wait_music(music)
	await wait_frames(300)
	check(music.playlist_id == "camp" and music.get_open_count() == 1, "só a última toca")
	check(music.track_id in AudioLibrary.find_playlist("camp").tracks, "e é dela")
	music.queue_free()


func test_shared_layers_continue_between_places() -> void:
	_create_sounds()
	var ambience := AmbiencePlayer.new(_cache, _sounds)
	add_child(ambience)
	ambience.play("forest_day", 0.5)
	await wait_frames(60)
	var wind: Node = ambience._beds["wind_bed"].player
	check(ambience.get_playing_beds().size() == 2, "as camadas da floresta")
	ambience.play("forest_night", 0.5)
	await wait_frames(60)
	check(ambience._beds["wind_bed"].player == wind, "o vento não recomeça")
	check("crickets_bed" in ambience.get_playing_beds(), "chegam os grilos")
	check("forest_bed" not in ambience.get_playing_beds(), "saem os pássaros")
	ambience.play("", 0.2)
	await wait_frames(60)
	check(ambience.get_layer_count() == 0, "silêncio libera tudo")
	ambience.queue_free()
	_sounds.queue_free()


func test_many_equal_sources_sound_like_the_nearest() -> void:
	_create_sounds()
	var ambience := AmbiencePlayer.new(_cache, _sounds)
	add_child(ambience)
	var fires: Array[SoundSource] = []
	for distance: float in [100.0, 110.0, 120.0, 900.0]:
		fires.append(_create_source("fire", Vector2(distance, 0)))
	await wait_frames(90)
	var alone := fires[0].get_level(Vector2.ZERO)
	check(is_equal_approx(ambience.get_source_level("fire"), alone), "quatro fogos, a força de um")
	check(ambience.get_layer_count() == 1, "e um som só")
	fires[0].hide()
	await wait_frames(90)
	check(ambience.get_source_level("fire") < alone, "o apagado se cala")
	_sounds.listening_point = Vector2(5000, 0)
	await wait_frames(90)
	check(ambience.get_layer_count() == 0, "longe de todos, nada toca")
	for fire in fires:
		fire.queue_free()
	ambience.queue_free()
	_sounds.queue_free()


func test_sources_fade_with_the_distance() -> void:
	var previous := 2.0
	for distance: float in [0.0, 100.0, 200.0, 300.0, 400.0, 420.0]:
		var level := SoundSource.get_level_at(distance, 420.0)
		check(level < previous, "mais longe, mais fraco")
		previous = level
	check(is_zero_approx(previous), "some no limite")


func test_ducking_never_accumulates_nor_sticks() -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	var normal := AudioServer.get_bus_volume_db(bus)
	for _time in 5:
		AudioManager.duck("test", {AudioSettings.MUSIC: -12.0})
	await wait_frames(60)
	var lowered := AudioServer.get_bus_volume_db(bus)
	check(is_equal_approx(normal - lowered, 12.0), "cinco pedidos, uma redução: %.2f" % [normal - lowered])
	get_tree().paused = true
	await wait_frames(30)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), lowered), "vale só a maior")
	AudioManager.release("test")
	await wait_frames(90)
	check(is_equal_approx(normal - AudioServer.get_bus_volume_db(bus), 8.0), "resta a da pausa")
	get_tree().paused = false
	await wait_frames(90)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), normal), "e tudo volta")


func test_volumes_are_saved() -> void:
	AudioManager.set_volume(AudioSettings.MUSIC, 35)
	AudioManager.set_volume(AudioSettings.VOICE, 140)
	AudioManager.set_muted(true)
	DifficultySetting.save_preference(Difficulty.STORY)
	var bus := AudioServer.get_bus_index(&"Master")
	check(AudioServer.is_bus_mute(bus), "silêncio geral")
	AudioManager._volumes = AudioSettings.DEFAULTS.duplicate()
	AudioManager._is_muted = false
	AudioManager.reload_settings()
	check(AudioManager.get_volume(AudioSettings.MUSIC) == 35, "volume lido de volta")
	check(AudioManager.get_volume(AudioSettings.VOICE) == 100, "dentro dos limites")
	check(AudioManager.is_muted() and AudioServer.is_bus_mute(bus), "silêncio lido de volta")
	AudioManager.restore_default_volumes()
	check(AudioSettings.load_volumes() == AudioSettings.DEFAULTS, "padrões gravados")
	check(not AudioManager.is_muted() and not AudioSettings.load_muted(), "com som")
	check(DifficultySetting.load_preference() == Difficulty.STORY, "as outras preferências ficam")


func test_damaged_settings_fall_back_to_the_defaults() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music", "alto")
	config.set_value("audio", "effects", -50)
	config.set_value("audio", "ambience", NAN)
	config.set_value("audio", "muted", "sim")
	config.save(DisplaySettings.file_path)
	AudioManager.reload_settings()
	check(AudioManager.get_volume(AudioSettings.MUSIC) == 80, "texto")
	check(AudioManager.get_volume(AudioSettings.EFFECTS) == 0, "fora do limite")
	check(AudioManager.get_volume(AudioSettings.AMBIENCE) == 80, "sem valor")
	check(not AudioManager.is_muted(), "silêncio inválido")


func test_victory_music_waits_for_the_group() -> void:
	AudioManager.set_scene(_create_scene({"setting": "battle", "place": "forest"}))
	check(AudioManager.music.playlist_id == "battle", "luta")
	check(AudioManager.ambience.ambience_id == "forest_day", "o lugar continua o mesmo")
	GameEvents.publish(
		GameEvent.BATTLE_ENDED, {"encounter": "wolves", "outcome": "victory", "rounds": 2}
	)
	AudioManager.set_scene(_create_scene({"setting": "forest", "place": "forest"}))
	check(AudioManager.music.playlist_id == "victory", "a vitória toca durante o resumo")
	GameEvents.publish(GameEvent.ENCOUNTER_RESOLVED, {"encounter": "wolves", "outcome": "won"})
	check(AudioManager.music.playlist_id == "forest", "depois volta a do lugar")
	GameEvents.publish(
		GameEvent.BATTLE_ENDED, {"encounter": "wolves", "outcome": "retreat", "rounds": 2}
	)
	check(AudioManager.music.playlist_id == "forest", "a fuga não tem festa")
	AudioManager.begin_flourish("defeat")
	AudioManager.set_screen("menu")
	check(AudioManager.music.playlist_id == "menu", "o menu não herda a derrota")


func test_campaign_choices_replace_the_scene() -> void:
	AudioManager.set_scene(_create_scene({"music": "mystery", "ambience": "storm"}))
	check(AudioManager.music.playlist_id == "mystery", "música pedida")
	check(AudioManager.ambience.ambience_id == "storm", "ambiente pedido")
	AudioManager.set_scene(_create_scene({"music": "silence", "ambience": "silence"}))
	check(AudioManager.music.playlist_id.is_empty(), "silêncio pedido")
	check(AudioManager.ambience.ambience_id.is_empty(), "sem ambiente")
	AudioManager.set_scene(_create_scene({"setting": "cave", "place": "cave"}))
	check(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Effects"), 0), "a caverna ecoa")
	AudioManager.set_scene(_create_scene({}))
	check(
		not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Effects"), 0), "a vila não"
	)
	check(AudioManager.music.playlist_id == "village_day", "volta a da cena")


func _create_sounds() -> void:
	_cache = StreamCache.new()
	_sounds = SoundPlayer.new(_cache)
	add_child(_sounds)


func _create_music() -> MusicPlayer:
	_cache = StreamCache.new()
	var music := MusicPlayer.new(_cache)
	add_child(music)
	return music


func _create_sound(id: String, fields: Dictionary) -> Dictionary:
	return SchemaReader.new().read(
		{"id": id, "file": _FILE}.merged(fields, true), AudioSchema.SOUND, id
	)


func _create_source(sound: String, position: Vector2) -> SoundSource:
	var source := SoundSource.new()
	source.sound = sound
	source.position = position
	add_child(source)
	return source


func _create_scene(fields: Dictionary) -> Dictionary:
	return {
		"setting": "village", "place": "village", "mood": "calm", "period": "morning", "music": "",
		"ambience": "", "transition": "smooth",
	}.merged(fields, true)


func _find_voice(id: String) -> Node:
	for voice: Object in _sounds._voices:
		if voice.id == id:
			return voice.player
	return null


## Espera a faixa pedida abrir, o que depende do disco.
func _wait_music(music: MusicPlayer) -> void:
	for _time in 2000:
		if music._loading_file.is_empty():
			return
		await get_tree().process_frame
		OS.delay_msec(1)
	check(false, "a música não abriu")


## O som anda no tempo do relógio, e não no dos quadros dos testes.
func _wait_real(seconds: float) -> void:
	var limit := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		await get_tree().process_frame

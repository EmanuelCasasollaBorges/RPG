extends TestSuite
## O player das amostras da voz: lista, legenda, grave, sequência, música, eco e índice estragado.

const _SCENE := preload("res://demos/voice_samples/voice_samples.tscn")
const _DIRECTORY := "user://tests/voice_samples"
const _CALM := "O sol encosta na serra. Marta acende dois lampiões."
const _SHARED := "A estrada sobe a serra. Lá no alto, uma luz acende."


func test_samples_play_like_the_game() -> void:
	var player := await _open(_write_samples())
	check(player.get_samples().size() == 3, "três amostras")
	var unused := _find_buttons(player, "Não usado")
	var disabled := unused.filter(func(one: Button) -> bool: return one.disabled)
	check(unused.size() == 13 and disabled.size() == 13, "vazios")
	check(player.get_tone().id == "grave", "começa no grave da voz do jogo")
	var calm: Dictionary = player.get_samples()[0]
	player.play(calm)
	await wait_frames(6)
	check(NarrationManager.is_speaking(), "fala")
	check(player.get_subtitle() == "O sol encosta na serra.", "legenda: %s" % player.get_subtitle())
	check(AudioManager.get_duck(AudioSettings.MUSIC) < 0.0, "a música abaixa")
	check(_find_buttons(player, "Tocando").size() == 1, "a amostra no ar aparece")
	await wait_frames(60)
	check(player.get_subtitle() == "Marta acende dois lampiões.", "a legenda segue as marcas")

	# Trocar o grave recomeça a mesma amostra no outro arquivo.
	player.change_tone()
	await wait_frames(3)
	check(player.get_tone().id == "natural" and NarrationManager.is_speaking(), "outro grave")
	check(player.get_subtitle() == "O sol encosta na serra.", "do começo")
	player.stop()
	await wait_frames(3)
	check(not NarrationManager.is_speaking() and player.get_subtitle().is_empty(), "parou")
	player.queue_free()


func test_a_column_plays_in_sequence() -> void:
	var player := await _open(_write_samples())
	player.play_all("shared")
	await wait_frames(3)
	check(player.get_subtitle() == "A estrada sobe a serra.", "o primeiro estilo")
	check(_get_playing(player).style == "calm", "o calmo")
	for _frame in 600:
		if _get_playing(player).get("style") == "mystery":
			break
		await wait_frames(1)
	check(_get_playing(player).get("style") == "mystery", "depois o mistério")
	check(player.get_subtitle() == "A estrada sobe a serra.", "do começo")
	press_key(KEY_ESCAPE)
	await wait_frames(3)
	check(not NarrationManager.is_speaking(), "Esc para tudo")
	player.queue_free()


func test_music_and_echo_leave_with_the_player() -> void:
	var player := await _open(_write_samples())
	var bus := AudioServer.get_bus_index(AudioSchema.BUSES[AudioSettings.VOICE])
	var effects := AudioServer.get_bus_effect_count(bus)
	check(player.has_echo() and AudioServer.get_bus_effect(bus, 0) is AudioEffectReverb, "o eco do jogo")
	player.toggle_echo()
	check(not player.has_echo() and not AudioServer.is_bus_effect_enabled(bus, 0), "desligado")
	player.toggle_echo()
	check(player.has_echo(), "e de novo")
	player.toggle_echo()
	player.toggle_music()
	await wait_frames(3)
	var playlist: Array = AudioLibrary.find_playlist(player.MUSIC).tracks
	check(AudioManager.music.track_id in playlist, "música de mistério por baixo")
	player.queue_free()
	await wait_frames(3)
	check(AudioServer.get_bus_effect_count(bus) == effects, "nenhum efeito a mais")
	check(AudioServer.is_bus_effect_enabled(bus, 0), "o eco do jogo volta como estava")
	check(AudioManager.music.track_id not in playlist, "nem a música")


func test_missing_or_broken_index() -> void:
	DirAccess.make_dir_recursive_absolute(_DIRECTORY.path_join("broken"))
	var file := FileAccess.open(_DIRECTORY.path_join("broken/samples.json"), FileAccess.WRITE)
	file.store_string("{\"format\": 1, \"tones\": [], \"samples\": [3]}")
	file.close()
	for folder: String in ["missing", "broken"]:
		var player := await _open(_DIRECTORY.path_join(folder))
		check(player.get_samples().is_empty(), "%s: nada para tocar" % folder)
		check(_find_buttons(player, "Tocar").is_empty(), "%s: sem botões" % folder)
		player.queue_free()
		await wait_frames(1)


func _open(folder: String) -> Control:
	var player: Control = _SCENE.instantiate()
	player.folder = folder
	add_child(player)
	await wait_frames(2)
	return player


## Grava amostras de mentira, como o gerador faria: dois graves, e uma fala de campanha só no calmo.
func _write_samples() -> String:
	var folder := ProjectSettings.globalize_path(_DIRECTORY.path_join("good"))
	DirAccess.make_dir_recursive_absolute(folder)
	var samples := []
	for entry: Array in [
		["calm", "campaign", _CALM], ["calm", "shared", _SHARED], ["mystery", "shared", _SHARED]
	]:
		var files := {}
		for tone: String in ["natural", "grave"]:
			var name := "%s_%s_%s.wav" % [entry[0], entry[1], tone]
			VoiceFixture.write_sound(folder.path_join(name), 2.0)
			files[tone] = {"file": name, "duration": 2000, "subtitles": [
				{"at": 0, "text": entry[2].get_slice(". ", 0) + "."},
				{"at": 800, "text": entry[2].get_slice(". ", 1)},
			]}
		samples.append({
			"style": entry[0], "kind": entry[1], "line": "", "text": entry[2], "files": files,
		})
	var file := FileAccess.open(folder.path_join("samples.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"format": 1, "voice": "test", "campaign": "test", "default_tone": "grave",
		"tones": [
			{"id": "natural", "name": "Natural", "tone": 1.0},
			{"id": "grave", "name": "Grave", "tone": 0.94},
		],
		"samples": samples,
	}))
	file.close()
	return folder


func _find_buttons(node: Node, prefix: String) -> Array[Button]:
	var found: Array[Button] = []
	for child in node.find_children("*", "Button", true, false):
		if (child as Button).text.begins_with(prefix):
			found.append(child)
	return found


## Amostra do botão que diz "Tocando", ou vazio.
func _get_playing(player: Control) -> Dictionary:
	var buttons := _find_buttons(player, "Tocando")
	return {} if buttons.is_empty() else player.get("_sample_buttons").get(buttons[0], {})

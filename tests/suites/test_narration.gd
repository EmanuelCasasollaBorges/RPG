extends TestSuite
## A voz do mestre: arquivos, frases, fila, prioridades, pausa, música e preferências.

const _DIRECTORY := "user://tests/voices"
const _SHORT := "O sino toca."
const _OTHER := "Um lobo uiva."
const _LONG := "Cai a noite. A vila apaga as luzes! Só uma janela fica acesa."
const _LONG_MARKS := [[0, 0], [1000, 13], [2500, 36]]


func test_paths_stay_inside_the_folder() -> void:
	for path: String in ["a.png", "images/road_1.png", "images/old-mill.v2.webp"]:
		check(ContentFiles.find_path_problem(path, ContentFiles.IMAGES).is_empty(), path)
	for path: String in [
		"", "../a.png", "images/../../a.png", "/etc/a.png", "res://a.png", "user://a.png", "C:/a.png",
		"images\\a.png", "images//a.png", ".hidden.png", "images/.a.png", "a b.png", "ação.png",
		"a.png\n", "a.exe", "a", "a.png.exe", "a..png", "x".repeat(130) + ".png",
	]:
		check(not ContentFiles.find_path_problem(path, ContentFiles.IMAGES).is_empty(), "recusado: %s" % path)
	check(not ContentFiles.find_path_problem("a.png", ContentFiles.SOUNDS).is_empty(), "outro tipo")


func test_files_from_outside_are_opened_with_care() -> void:
	VoiceFixture.write_image(_DIRECTORY.path_join("good.png"))
	VoiceFixture.write_sound(_DIRECTORY.path_join("good.wav"), 0.5)
	_write("text.png", "isto não é uma imagem")
	_write("text.wav", "isto não é um som")
	_write("text.ogg", "isto não é um som")
	_write("text.mp3", "isto não é um som")
	_write("empty.png", "")
	DirAccess.copy_absolute(_DIRECTORY.path_join("good.png"), _DIRECTORY.path_join("false.jpg"))
	var image := ContentFiles.open_image(_DIRECTORY, "good.png")
	check(image != null and image.get_size() == Vector2(64, 36), "imagem")
	var sound := ContentFiles.open_sound(_DIRECTORY, "good.wav")
	check(sound != null and is_equal_approx(sound.get_length(), 0.5), "som")
	for path: String in ["text.png", "empty.png", "false.jpg", "missing.png", "good.wav", "../a.png"]:
		check(ContentFiles.open_image(_DIRECTORY, path) == null, "não abre %s" % path)
	for path: String in ["text.wav", "text.ogg", "text.mp3", "missing.wav", "good.png"]:
		check(ContentFiles.open_sound(_DIRECTORY, path) == null, "não abre %s" % path)


func test_text_is_split_into_phrases() -> void:
	for example: Array in [
		[_SHORT, [_SHORT]],
		[_LONG, ["Cai a noite.", "A vila apaga as luzes!", "Só uma janela fica acesa."]],
		["Um.\n\nDois… Três", ["Um.", "Dois…", "Três"]],
		["\"Quem vem lá?\" Ninguém responde.", ["\"Quem vem lá?\"", "Ninguém responde."]],
		["São 3.5 léguas, talvez 4.", ["São 3.5 léguas, talvez 4."]],
		["  Com espaços.  ", ["Com espaços."]],
	]:
		var speech := Speech.new(example[0], 3.0)
		var phrases := range(speech.get_phrase_count()).map(speech.get_phrase_text)
		check(phrases == example[1], "%s: %s" % [example[0], phrases])


func test_voice_is_found_by_its_text() -> void:
	_begin({_LONG: 4.0}, {_LONG: _LONG_MARKS})
	var speech := NarrationManager.say(_LONG)
	check(speech.has_voice() and NarrationManager.is_speaking(), "há voz")
	check(is_equal_approx(speech.duration, 4.0), "com a duração do som")
	check(speech.get_phrase_time(1) == 1.0 and speech.get_phrase_time(2) == 2.5, "e as marcas")
	NarrationManager.stop(speech)

	var changed := NarrationManager.say(_LONG + " E outra.")
	check(not changed.has_voice(), "um texto mudado não usa a voz antiga")
	check(changed.duration > 4.0, "fica o tempo de leitura: %s" % changed.duration)
	NarrationManager.stop(changed)

	var refused := NarrationManager.say(_LONG, {"off": true})
	check(not refused.has_voice(), "a campanha pode querer silêncio")


func test_phrases_follow_the_voice() -> void:
	_begin({_LONG: 4.0}, {_LONG: _LONG_MARKS})
	var speech := NarrationManager.say(_LONG)
	for expected: Array in [[0.5, 0], [0.7, 1], [1.5, 2]]:
		await wait_frames(int(expected[0] * 60.0))
		check(speech.get_phrase() == expected[1], "aos %.2f s, frase %d" % [speech.position, speech.get_phrase()])
	check(speech.get_letter() > 36 and speech.get_letter() < _LONG.length(), "letra %d" % speech.get_letter())
	await _finish(speech)
	check(speech.is_over() and not NarrationManager.is_speaking(), "acabou")


func test_bad_marks_become_an_estimate() -> void:
	for marks: Array in [[], [[0, 0], [1000, 900]], [[0, 0], [9000, 13]], [["a", "b"]], [[500, 3]], [3]]:
		_begin({_LONG: 4.0}, {_LONG: marks})
		var speech := NarrationManager.say(_LONG)
		check(speech.has_voice() and speech.get_phrase_count() == 3, "%s: três frases" % [marks])
		check(speech.get_phrase_time(2) > speech.get_phrase_time(1), "em ordem")


func test_missing_or_broken_voices_leave_the_text() -> void:
	_begin({_SHORT: 1.0})
	DirAccess.remove_absolute(_DIRECTORY.path_join("voice/pt_BR/line_0.wav"))
	check(not NarrationManager.say(_SHORT).has_voice(), "sem o arquivo")
	for content: Variant in [
		"nada", "[]", {"format": 99, "lines": {}}, {"format": 1}, {"format": 1, "lines": {
			VoiceBook.get_key(_SHORT): {"file": "../../../line_0.wav", "marks": []},
		}}, {"format": 1, "lines": {VoiceBook.get_key(_SHORT): "line_0.wav"}},
	]:
		VoiceFixture.write_index(_DIRECTORY, content)
		NarrationManager.open(_DIRECTORY)
		var speech := NarrationManager.say(_SHORT)
		check(not speech.has_voice(), "com o índice %s" % [content])
		await _finish(speech)
		check(speech.is_over(), "a fala corre até o fim")


func test_one_voice_at_a_time() -> void:
	_begin({_SHORT: 1.0, _OTHER: 1.0, _LONG: 2.0})
	var first := NarrationManager.say(_SHORT)
	var second := NarrationManager.say(_OTHER, {"priority": "low"})
	var third := NarrationManager.say(_LONG)
	check(_list_states([first, second, third]) == [1, 0, 0], "uma fala, as outras esperam")
	check(NarrationManager.say(_SHORT) == first and NarrationManager.say(_LONG) == third, "sem repetir")
	await _finish(first)
	check(_list_states([first, second, third]) == [3, 0, 1], "a mais importante passa à frente")
	await _finish(third)
	check(second.state == Speech.State.SPEAKING, "a última")
	NarrationManager.stop(second)
	check(second.is_over() and not NarrationManager.is_speaking(), "interrompida")


func test_important_speech_interrupts_and_gives_back() -> void:
	_begin({_LONG: 4.0, _SHORT: 1.0}, {_LONG: _LONG_MARKS})
	var long := NarrationManager.say(_LONG)
	await wait_frames(90)
	check(long.get_phrase() == 1 and long.position > 1.3, "no meio da segunda frase")
	var urgent := NarrationManager.say(_SHORT, {"priority": "high"})
	check(urgent.state == Speech.State.SPEAKING and long.state == Speech.State.WAITING, "interrompida")
	await _finish(urgent)
	check(long.state == Speech.State.SPEAKING, "volta a falar")
	check(long.position >= 1.0 and long.position < 1.1, "do começo da frase: %.2f" % long.position)


func test_paused_speech_gives_the_turn() -> void:
	_begin({_LONG: 4.0, _SHORT: 1.0}, {_LONG: _LONG_MARKS})
	var long := NarrationManager.say(_LONG)
	await wait_frames(80)
	NarrationManager.pause(long)
	check(not NarrationManager.is_speaking(), "calada")
	var short := NarrationManager.say(_SHORT)
	check(short.state == Speech.State.SPEAKING, "outra fala")
	NarrationManager.resume(long)
	check(long.state == Speech.State.WAITING, "espera a vez")
	await _finish(short)
	check(long.state == Speech.State.SPEAKING and long.get_phrase() == 1, "e continua")
	NarrationManager.jump(long, 2)
	check(long.position == 2.5, "vai para uma frase")
	NarrationManager.stop(long)
	NarrationManager.resume(long)
	check(long.is_over(), "o que acabou não volta")


func test_game_pause_stops_voice_and_clock() -> void:
	_begin({_LONG: 4.0})
	var voiced := NarrationManager.say(_LONG)
	var silent := NarrationManager.say("Sem voz.")
	await wait_frames(30)
	get_tree().paused = true
	var before := [voiced.position, silent.position]
	await wait_frames(60)
	check([voiced.position, silent.position] == before, "parados")
	get_tree().paused = false
	await wait_frames(30)
	check(voiced.position > before[0] + 0.4, "continuam")


func test_music_lowers_and_always_returns() -> void:
	_begin({_LONG: 4.0, _SHORT: 1.0})
	var music := AudioSettings.MUSIC
	var track := AudioManager.music.track_id
	for duck: String in NarrationSchema.DUCKS:
		var speech := NarrationManager.say(_SHORT, {"duck": duck})
		var expected: float = NarrationSchema.DUCKS[duck].get(music, 0.0)
		check(AudioManager.get_duck(music) == expected, "%s: %s" % [duck, AudioManager.get_duck(music)])
		NarrationManager.stop(speech)
		check(AudioManager.get_duck(music) == 0.0, "%s: volta" % duck)

	var first := NarrationManager.say(_LONG, {"duck": "silence"})
	var second := NarrationManager.say(_SHORT, {"duck": "soft", "priority": "high"})
	check(AudioManager.get_duck(music) == -6.0, "vale a da fala no ar")
	NarrationManager.stop(second)
	check(AudioManager.get_duck(music) == -60.0, "e a da seguinte")
	NarrationManager.pause(first)
	await wait_frames(2)
	check(AudioManager.get_duck(music) == 0.0, "calada, a música volta")
	NarrationManager.resume(first)
	NarrationManager.close()
	check(AudioManager.get_duck(music) == 0.0 and first.is_over(), "fechar devolve a música")
	check(AudioManager.music.track_id == track, "que é a mesma")

	var silent := NarrationManager.say(_LONG)
	check(not silent.has_voice() and AudioManager.get_duck(music) == 0.0, "sem voz, nada abaixa")


func test_first_syllable_waits_for_the_music() -> void:
	_begin({_SHORT: 1.0, _OTHER: 1.0})
	AudioManager.set_screen("menu")
	# A faixa abre em segundo plano, no tempo do relógio.
	for _frame in 3000:
		if AudioManager.music.is_sounding():
			break
		await get_tree().process_frame
		OS.delay_msec(1)
	check(AudioManager.music.is_sounding(), "a música toca")
	# A fala do teste anterior pode ter deixado a música ainda subindo.
	for _frame in 120:
		if AudioManager._duck_levels.values().all(func(level: float) -> bool: return level == 0.0):
			break
		await wait_frames(1)
	var bus := AudioServer.get_bus_index(&"Music")
	var normal := AudioServer.get_bus_volume_db(bus)
	var speech := NarrationManager.say(_SHORT)
	await wait_frames(2)
	check(not NarrationManager._player.playing and speech.position == 0.0, "a voz espera, e a legenda")
	var frames := 2
	while not NarrationManager._player.playing and frames < 60:
		await wait_frames(1)
		frames += 1
	check(frames <= 24, "no máximo 0,4 s: %d quadros" % frames)
	var lowered := normal - AudioServer.get_bus_volume_db(bus)
	check(lowered > 11.4, "a primeira sílaba já sai com a música baixa: %.1f dB" % lowered)
	NarrationManager.stop(speech)
	var next := NarrationManager.say(_OTHER)
	check(NarrationManager._player.playing, "com a música ainda baixa, a seguinte não espera")
	NarrationManager.stop(next)
	AudioManager.set_volume(AudioSettings.MUSIC, 0)
	AudioManager.set_volume(AudioSettings.AMBIENCE, 0)
	await wait_frames(60)
	var unheard := NarrationManager.say(_SHORT)
	check(NarrationManager._player.playing, "sem música para ouvir, também não")
	NarrationManager.stop(unheard)
	AudioManager.reload_settings()


func test_voice_respects_the_volumes() -> void:
	_begin({_LONG: 4.0})
	var speech := NarrationManager.say(_LONG)
	check(NarrationManager.is_audible(speech), "dá para ouvir")
	AudioManager.set_volume(AudioSettings.VOICE, 0)
	await wait_frames(2)
	check(not NarrationManager.is_audible(speech), "sem volume, não")
	check(AudioManager.get_duck(AudioSettings.MUSIC) == 0.0, "e a música não abaixa por nada")
	AudioManager.set_volume(AudioSettings.VOICE, 60)
	AudioManager.set_muted(true)
	check(not NarrationManager.is_audible(speech), "nem no mudo")
	AudioManager.restore_default_volumes()


func test_narrator_can_be_turned_off() -> void:
	_begin({_LONG: 4.0, _SHORT: 1.0}, {_LONG: _LONG_MARKS})
	var long := NarrationManager.say(_LONG)
	var short := NarrationManager.say(_SHORT)
	await wait_frames(80)
	NarrationManager.set_setting(NarrationSettings.VOICE, 0)
	check(not long.has_voice() and long.state == Speech.State.SPEAKING, "continua por escrito")
	check(long.get_phrase() == 1 and not NarrationManager.is_speaking(), "do mesmo ponto")
	await _finish(long)
	check(long.is_over() and short.is_over(), "até o fim")
	check(not NarrationManager.say(_LONG).has_voice(), "e as próximas também")
	NarrationManager.stop_all()
	NarrationManager.set_setting(NarrationSettings.VOICE, 1)
	check(NarrationManager.say(_LONG).has_voice(), "ligado de novo")


func test_settings_are_kept() -> void:
	NarrationManager.set_setting(NarrationSettings.SIZE, 2)
	NarrationManager.set_setting(NarrationSettings.SUBTITLES, 0)
	NarrationManager.reload_settings()
	check(NarrationManager.get_setting(NarrationSettings.SIZE) == 2, "tamanho")
	check(NarrationManager.get_setting(NarrationSettings.SUBTITLES) == 0, "legendas")
	var config := ConfigFile.new()
	config.load(DisplaySettings.file_path)
	for value: Variant in [9, -1, "grande", 1.5]:
		config.set_value("narration", NarrationSettings.SIZE, value)
		config.save(DisplaySettings.file_path)
		NarrationManager.reload_settings()
		check(NarrationManager.get_setting(NarrationSettings.SIZE) == 1, "%s vira o padrão" % [value])


func test_own_recording_with_subtitles() -> void:
	_begin({})
	VoiceFixture.write_sound(_DIRECTORY.path_join("mine.wav"), 3.0)
	var speech := NarrationManager.say(_LONG, {"file": "mine.wav", "subtitles": [
		{"at": 200, "text": "Cai a noite."}, {"at": 1400, "text": "A vila apaga as luzes! Só uma janela fica acesa."},
	]})
	check(speech.has_voice() and speech.get_phrase_count() == 2, "gravação própria")
	check(speech.get_phrase_time(1) == 1.4, "com as marcas dela")
	NarrationManager.stop(speech)
	check(NarrationManager.say(_LONG, {"file": "mine.wav"}).get_phrase_count() == 3, "sem marcas, estimado")
	NarrationManager.stop_all()
	check(not NarrationManager.say(_LONG, {"file": "lost.wav"}).has_voice(), "sem o arquivo, só o texto")


func _begin(lines: Dictionary[String, float], marks := {}) -> void:
	VoiceFixture.write(_DIRECTORY, lines, marks)
	NarrationManager.open(_DIRECTORY)


## Espera a fala acabar. Com o jogo acelerado, o som fica para trás, e ela espera a folga do fim.
func _finish(speech: Speech) -> void:
	for _frame in 1200:
		if speech.is_over():
			return
		await wait_frames(1)


func _list_states(speeches: Array) -> Array:
	return speeches.map(func(speech: Speech) -> int: return speech.state)


func _write(file_name: String, content: String) -> void:
	DirAccess.make_dir_recursive_absolute(_DIRECTORY)
	FileAccess.open(_DIRECTORY.path_join(file_name), FileAccess.WRITE).store_string(content)

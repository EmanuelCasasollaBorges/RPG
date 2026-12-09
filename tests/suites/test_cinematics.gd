extends TestSuite
## Cenas, encerramento e tudo que o mestre fala durante a aventura.

const _TEXTS: Array[String] = ["A estrada acaba aqui.", "O portão range. Alguém espera.", "Fim da noite."]


func test_campaign_accepts_a_scene() -> void:
	var campaign := CampaignFixture.load_changed(_add_scene)
	check(campaign != null, "campanha aceita")
	if campaign == null:
		return
	var scene: Dictionary = campaign.narrations.scene
	check(scene.text == "\n\n".join(_TEXTS), "o texto é o das tomadas: %s" % scene.text)
	check(scene.wait, "e para o grupo")
	check(scene.shots[1].voice.duck == "deep" and scene.shots[0].voice.style == "calm", "vozes")


## Um parágrafo pode passar por várias imagens e continuar inteiro no diário.
func test_paragraph_may_cross_shots() -> void:
	var campaign := CampaignFixture.load_changed(func(files: Dictionary) -> void:
		_add_scene(files)
		files["narrations/all.json"][-1].shots[1].continues = true
	)
	check(campaign != null, "campanha aceita")
	if campaign != null:
		var expected := "%s %s\n\n%s" % _TEXTS
		check(campaign.narrations.scene.text == expected, campaign.narrations.scene.text)


func test_campaign_explains_its_mistakes() -> void:
	for mistake: Array in [
		[{"text": "Texto."}, "o texto fica em cada tomada"],
		[{"repeat": true}, "não pode ter 'repeat'"],
		[{"music": "ghost"}, "'ghost' não existe"],
		[{"shots": [{}]}, "precisa de 'image'"],
		[{"shots": [{"chapter": "nine"}]}, "o capítulo 'nine' não existe"],
		[{"shots": [{"chapter": "one", "title": "Um"}]}, "'chapter' já traz o título"],
		[{"shots": [{"text": "Oi.", "subtitle": "Nada"}]}, "'subtitle' precisa de 'title'"],
		[{"shots": [{"image": "../secret.png"}]}, "ficar dentro da pasta"],
		[{"shots": [{"image": "/etc/passwd.png"}]}, "ficar dentro da pasta"],
		[{"shots": [{"image": "run.sh"}]}, "deve terminar em"],
		[{"shots": [{"text": "Oi.", "voice": {"file": "res://a.ogg"}}]}, "ficar dentro da pasta"],
		[{"shots": [{"text": "Oi.", "voice": {"style": "loud"}}]}, "style"],
		[{"shots": [{"text": "Oi.", "voice": {"language": "pt-BR!"}}]}, "deve ser um idioma"],
		[{"shots": [{"text": "Oi. Tchau.", "voice": {
			"file": "a.ogg", "subtitles": [{"at": 0, "text": "Oi."}],
		}}]}, "não chega ao fim do texto"],
		[{"shots": [{"text": "Oi. Tchau.", "voice": {
			"file": "a.ogg", "subtitles": [{"at": 900, "text": "Oi."}, {"at": 100, "text": "Tchau."}],
		}}]}, "na ordem em que é dito"],
		[{"shots": range(4).map(func(_i: int) -> Dictionary: return {"text": "x".repeat(390)})},
			"as tomadas somam"],
		[{"closing": {"consequences": [{"text": "Oi.", "if": [{"race": "elf"}]}]}}, "não podem citar"],
	]:
		var problems := _find_problems(func(files: Dictionary) -> void:
			_add_scene(files)
			files["narrations/all.json"][-1].merge(mistake[0], true)
		)
		check(mistake[1] in problems, "%s: %s" % [mistake[1], problems])
	var loose := _find_problems(func(files: Dictionary) -> void:
		files["narrations/all.json"][0].merge({"then": "everyone", "music": "mystery"})
	)
	check("'then' só vale com" in loose and "'music' só vale com" in loose, "só com a aventura parada")


func test_missing_files_are_only_notices() -> void:
	CampaignFixture.load_changed(_add_scene)
	var loader := CampaignLoader.new()
	check(loader.load_from(CampaignFixture.DIRECTORY) != null, "a campanha abre")
	check(loader.notices.size() == 1 and "images/road.png" in loader.notices[0], "%s" % [loader.notices])
	VoiceFixture.write_image(CampaignFixture.DIRECTORY.path_join("images/road.png"))
	loader.load_from(CampaignFixture.DIRECTORY)
	check(loader.notices.is_empty(), "com o arquivo, nenhum aviso")
	DirAccess.remove_absolute(CampaignFixture.DIRECTORY.path_join("images/road.png"))


func test_scene_plays_by_itself() -> void:
	var events := _watch_events()
	var world := await _start_scene([0])
	var window := _get_cinematic(world)
	check(window.visible and not _is_map_visible(world), "a cena abre antes de o mapa aparecer")
	var subtitles: Array[String] = []
	var boxes: SubtitleBox = window.get_node("%SubtitleBox")
	for _frame in 2400:
		if not window.visible:
			break
		if not boxes.get_text().is_empty() and (subtitles.is_empty() or subtitles[-1] != boxes.get_text()):
			subtitles.append(boxes.get_text())
		await wait_frames(1)
	check(not window.visible, "acaba sem ninguém apertar nada")
	check(subtitles == [
		_TEXTS[0], "O portão range.", "Alguém espera.", _TEXTS[2]
	], "uma frase por vez: %s" % [subtitles])
	await wait_frames(30)
	check(not world.get_node("Party").is_frozen, "o grupo está livre")
	check(events == ["narration_started:scene", "narration_ended:scene"], "%s" % [events])
	check(_get_voice_duck() == 0.0, "a música volta")


func test_scene_follows_the_voice() -> void:
	VoiceFixture.write(CampaignFixture.DIRECTORY, {_TEXTS[0]: 1.0, _TEXTS[1]: 4.0, _TEXTS[2]: 1.0}, {
		_TEXTS[1]: [[0, 0], [3000, 16]],
	})
	var world := await _start_scene([0])
	var window := _get_cinematic(world)
	var box: SubtitleBox = window.get_node("%SubtitleBox")
	await _wait_until(func() -> bool: return NarrationManager.is_speaking())
	check(box.get_text() == _TEXTS[0], "a legenda vem com a voz")
	check(_get_voice_duck() == -12.0, "a música abaixa")
	await _wait_until(func() -> bool: return box.get_text() == "O portão range.")
	check(_get_voice_duck() == -20.0, "cada tomada com a sua redução")
	await wait_frames(120)
	check(box.get_text() == "O portão range.", "a marca diz quando a frase muda")
	await _wait_until(func() -> bool: return box.get_text() == "Alguém espera.")
	var speech := box.speech
	check(speech.position >= 3.0 and speech.position < 3.1, "aos três segundos: %.2f" % speech.position)

	NarrationManager.set_setting(NarrationSettings.SUBTITLES, 0)
	await wait_frames(1)
	check(box.get_text().is_empty(), "legendas desligadas")
	AudioManager.set_volume(AudioSettings.VOICE, 0)
	await wait_frames(1)
	check(box.get_text() == "Alguém espera.", "sem voz para ouvir, voltam")
	AudioManager.restore_default_volumes()
	get_tree().unload_current_scene()
	await wait_frames(2)
	check(not NarrationManager.is_speaking() and speech.is_over(), "sair cala a voz")
	check(_get_voice_duck() == 0.0, "e devolve a música")
	_clear_voices()


func test_confirming_passes_one_shot() -> void:
	var world := await _start_scene([0, 1])
	var window := _get_cinematic(world)
	await _wait_until(func() -> bool: return window._index == 0)
	await wait_frames(30)
	for device in 2:
		Input.parse_input_event(_create_press(device, JOY_BUTTON_A))
	await wait_frames(5)
	check(window._index == 1, "dois jogadores juntos passam uma tomada: %d" % window._index)
	await wait_frames(30)
	await press(1, JOY_BUTTON_A)
	await wait_frames(35)
	check(window._index == 2, "qualquer um passa, aqui pelo preto")
	await wait_frames(30)
	await press(0, JOY_BUTTON_A)
	await wait_frames(60)
	check(not window.visible, "a última fecha a cena")


func test_skipping_is_for_everyone() -> void:
	var world := await _start_scene([0, 1, 2])
	var window := _get_cinematic(world)
	var hint: Label = window.get_node("%HintLabel")
	await _wait_until(func() -> bool: return window._index == 0)
	await press(0, JOY_BUTTON_Y, 3)
	check(window._index == 0 and "Faltam J2 e J3" in hint.text, "falta gente: %s" % hint.text)
	await press(2, JOY_BUTTON_Y)
	check("Falta J2" in hint.text, "falta um: %s" % hint.text)
	Input.joy_connection_changed.emit(1, false)
	await wait_frames(60)
	check(not window.visible, "quem perdeu o controle não é esperado")


func test_alone_skipping_asks_twice() -> void:
	var world := await _start_scene([InputDevice.KEYBOARD])
	var window := _get_cinematic(world)
	await _wait_until(func() -> bool: return window._index == 0)
	await press_key(KEY_J)
	await wait_frames(10)
	check(window._stage == CinematicWindow._Stage.SHOWING, "uma vez só avisa")
	await wait_frames(260)
	await press_key(KEY_J)
	await wait_frames(10)
	check(window._stage == CinematicWindow._Stage.SHOWING, "o aviso vence")
	await press_key(KEY_J)
	await wait_frames(60)
	check(not window.visible, "duas vezes seguidas pulam")


func test_scene_may_refuse_to_be_skipped() -> void:
	var world := await _start_scene([0], {"skip": false})
	var window := _get_cinematic(world)
	await _wait_until(func() -> bool: return window._index == 0)
	await wait_frames(30)
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_Y, 2)
	check(window._index == 0 and window._stage == CinematicWindow._Stage.SHOWING, "continua")


func test_scene_may_wait_for_everyone() -> void:
	var world := await _start_scene([0, 1], {"then": "everyone"})
	var window := _get_cinematic(world)
	await _pass_shots(window, 0)
	check(window._stage == CinematicWindow._Stage.WAITING, "espera o grupo")
	await wait_frames(600)
	check(window.visible, "por quanto tempo for")
	await press(0, JOY_BUTTON_A, 3)
	await wait_frames(40)
	check(window.visible, "um só não basta")
	await press(1, JOY_BUTTON_A)
	await wait_frames(40)
	check(not window.visible, "todos confirmaram")


func test_lost_controller_does_not_hold_the_group() -> void:
	var world := await _start_scene([0, 1], {"then": "everyone"})
	var window := _get_cinematic(world)
	await _pass_shots(window, 0)
	await wait_frames(30)
	await press(0, JOY_BUTTON_A)
	Input.joy_connection_changed.emit(1, false)
	await wait_frames(40)
	check(not window.visible, "quem ficou já tinha confirmado")

	var ui: AdventureUi = world.get_node("AdventureUi")
	check(not ui.has_window(), "e o grupo está livre")


func test_pause_stops_the_scene() -> void:
	var world := await _start_scene([0])
	var window := _get_cinematic(world)
	await _wait_until(func() -> bool: return window._index == 0)
	await wait_frames(60)
	await press(0, JOY_BUTTON_START)
	check(get_tree().paused, "pausado")
	var before: float = window._time
	await wait_frames(400)
	check(window._time == before and window._index == 0, "a cena espera")
	check("janela" in world.find_save_problem(), "e não dá para salvar")
	await press(0, JOY_BUTTON_START)
	await wait_frames(10)
	check(window._time > before, "e continua de onde estava")


func test_images_change_and_leave_the_memory() -> void:
	var world := await _start_scene([0], {}, true)
	var window := _get_cinematic(world)
	await _wait_until(func() -> bool: return window._index == 0)
	var texture: WeakRef = weakref(window._images.get("images/road.png"))
	check(texture.get_ref() != null, "a imagem abriu")
	await _pass_shots(window, 0)
	await wait_frames(60)
	check(not window.visible and window._images.is_empty(), "a cena acabou")
	check(texture.get_ref() == null, "e a imagem saiu da memória")


func test_picture_never_shows_its_borders() -> void:
	var picture := ShotPicture.new()
	add_child(picture)
	picture.size = Vector2(1280, 720)
	var image := ImageTexture.create_from_image(Image.create(100, 100, false, Image.FORMAT_RGB8))
	for framing: Dictionary in [
		{"x": 0, "y": 0, "zoom": 100}, {"x": 100, "y": 100, "zoom": 300}, {"x": 50, "y": 50, "zoom": 140},
	]:
		picture.display(image, framing, null)
		var area := picture.get_shown_area()
		check(area.encloses(Rect2(Vector2.ZERO, picture.size)), "%s cobre a tela: %s" % [framing, area])
	picture.queue_free()


func test_music_changes_and_returns() -> void:
	var world := await _start_scene([0], {"music": "mystery"})
	var window := _get_cinematic(world)
	await _wait_until(func() -> bool: return window._index == 0)
	check(AudioManager.music.playlist_id == "mystery", "a da cena")
	await _pass_shots(window, 1)
	check(AudioManager.music.playlist_id.is_empty(), "o silêncio pedido em uma tomada")
	await _pass_shots(window, 0)
	await wait_frames(60)
	check(AudioManager.music.playlist_id not in ["", "mystery"], "depois, a do lugar")
	check(not world.get_node("AdventureUi").has_window(), "cena fechada")


func test_journal_tells_again_without_changing_the_story() -> void:
	var world := await _start_scene([0])
	await finish_narrations(world)
	var story: Story = world.get_node("Story")
	var before := story.save()
	var events := _watch_events()
	var journal: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	await press(0, JOY_BUTTON_Y)
	await press(0, JOY_BUTTON_DPAD_RIGHT, 3)
	check(journal._tab == JournalWindow.Tab.TALES, "aba das narrações")
	await press(0, JOY_BUTTON_A)
	var window := _get_cinematic(world)
	check(window.visible and not journal.visible, "a cena de novo")
	await _wait_until(func() -> bool: return window._index == 0)
	await _pass_shots(window, 0)
	await wait_frames(60)
	check(journal.visible and not window.visible, "volta ao diário")
	await press(0, JOY_BUTTON_Y)
	check(not journal.visible and events.is_empty(), "sem nenhum acontecimento: %s" % [events])
	check(story.save() == before, "e a história é a mesma")


func test_campaign_ends_with_a_summary() -> void:
	var events := _watch_events()
	var world := await _start_scene([0, 1], {"closing": {
		"title": "Acabou",
		"consequences": [
			{"text": "A chave ficou.", "if": [{"flag": "has_key"}]},
			{"text": "Ninguém achou a chave.", "if": [{"flag": "has_key", "is": false}]},
		],
		"credits": ["Escrita nos testes"],
	}})
	var story: Story = world.get_node("Story")
	var scene := _get_cinematic(world)
	await _wait_until(func() -> bool: return scene._index == 0)
	await _pass_shots(scene, 0)
	await wait_frames(60)
	var ending: EndingWindow = world.get_node("AdventureUi/EndingWindow")
	check(ending.visible, "o resumo vem depois da cena")
	check("campaign_ended:scene" in events, "o fim é um fato")
	var texts: Array[String] = []
	for page: Dictionary in ending._pages:
		for line: Array in page.lines:
			texts.append(line[0])
	var all := "\n".join(texts)
	check("Ninguém achou a chave." in all and "A chave ficou." not in all, "só o que aconteceu: %s" % all)
	check("Resgate" not in all, "missão que ninguém aceitou não aparece")
	check("Tempo de jogo" in all and "Escrita nos testes" in all, "tempo e créditos")
	for _page in ending._pages.size() - 1:
		await wait_frames(45)
		await press(0, JOY_BUTTON_A)
	await wait_frames(45)
	await press(0, JOY_BUTTON_A)
	check(ending.visible, "a última página espera todos")
	await press(1, JOY_BUTTON_A)
	check(not ending.visible, "e fecha")

	check(story.get_ending() == "scene", "a história sabe como acabou")
	var chronicle := story.get_chronicle()
	check(chronicle.campaign == "test" and chronicle.ending == "scene", "crônica")
	check(chronicle.heroes.size() == 2 and PlainData.is_plain(chronicle), "com os heróis, em dados simples")


func test_loading_does_not_tell_again() -> void:
	SaveKeeper.is_automatic = true
	VoiceFixture.write(CampaignFixture.DIRECTORY, {_TEXTS[0]: 60.0})
	var world := await _start_scene([0], {"closing": {}})
	await finish_narrations(world)
	check(world._saves.save().is_empty(), "salvo")
	NarrationManager.say(_TEXTS[0])
	check(NarrationManager.is_speaking(), "uma voz ainda no ar")
	var resumed := await resume_adventure({0: 0})
	await wait_frames(60)
	check(not NarrationManager.is_speaking(), "a aventura carregada começa calada")
	check(not _get_cinematic(resumed).visible, "a cena não se repete")
	var story: Story = resumed.get_node("Story")
	check(story.has_told("scene") and story.get_ending() == "scene", "mas foi contada")
	check("scene" in story.get_told(), "e está no diário")
	_clear_voices()


func test_closing_during_a_scene_keeps_the_older_save() -> void:
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		_add_scene(files)
		files["narrations/all.json"][-1].when = {"event": "flag_changed", "flag": "has_key", "value": true}
	)
	var story: Story = world.get_node("Story")
	check(world._saves.save().is_empty(), "salvo antes")
	story.apply([{"set_flag": "has_key"}])
	await wait_frames(40)
	check(_get_cinematic(world).visible, "a cena está na tela")
	world._saves.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var resumed := await resume_adventure({0: 0})
	await wait_frames(40)
	story = resumed.get_node("Story")
	check(not story.has_flag("has_key") and not story.has_told("scene"), "volta a antes do acontecimento")
	story.apply([{"set_flag": "has_key"}])
	await wait_frames(40)
	check(_get_cinematic(resumed).visible, "e a cena acontece de novo")


func test_windows_turn_pages_with_the_voice() -> void:
	var text := "%s %s" % ["Primeira parte, bem comprida. ".repeat(14).strip_edges(), "Última parte."]
	VoiceFixture.write(CampaignFixture.DIRECTORY, {text: 30.0})
	var world := await _open_with_window(text)
	var window: NarrationWindow = world.get_node("AdventureUi/NarrationWindow")
	check(window.visible and window._pages.size() > 1, "mais de uma página")
	check(NarrationManager.is_speaking(), "com voz")
	NarrationManager.jump(window._voice.speech, window._voice.speech.get_phrase_count() - 1)
	await wait_frames(2)
	check(window._page == window._pages.size() - 1, "a página vira sozinha")
	await wait_frames(25)
	await press(0, JOY_BUTTON_DPAD_LEFT)
	await wait_frames(2)
	check(window._page == 0 and window._voice.speech.position < 1.0, "voltar repete a página")

	NarrationManager.set_setting(NarrationSettings.AUTOMATIC, 0)
	NarrationManager.jump(window._voice.speech, window._voice.speech.get_phrase_count() - 1)
	await wait_frames(30)
	check(window._page == 0 and not NarrationManager.is_speaking(), "desligado, a voz espera")
	await press(0, JOY_BUTTON_A)
	check(window._page == 1 and NarrationManager.is_speaking(), "virou, continua")
	await wait_frames(30)
	await press(0, JOY_BUTTON_A)
	check(not window.visible and not NarrationManager.is_speaking(), "fechar cala")
	_clear_voices()


func test_banner_follows_the_voice_and_waits() -> void:
	VoiceFixture.write(CampaignFixture.DIRECTORY, {"O baú range.": 12.0})
	var world := await open_fixture([0])
	var banner: NarrationBanner = world.get_node("AdventureUi/NarrationBanner")
	await _wait_until(func() -> bool: return not banner.visible)
	GameEvents.publish(GameEvent.NARRATION_REQUESTED, {
		"narration": "box", "title": "", "text": "O baú range.", "wait": false, "voice": {},
	})
	await wait_frames(400)
	check(banner.visible and NarrationManager.is_speaking(), "a faixa dura o que a voz durar")
	await press(0, JOY_BUTTON_Y)
	check(not banner.visible and not NarrationManager.is_speaking(), "com o diário aberto, espera")
	await press(0, JOY_BUTTON_Y)
	check(banner.visible and NarrationManager.is_speaking(), "e continua")
	_clear_voices()


## A descrição de um encontro é dita uma vez, sobre a batalha, e não volta em uma nova tentativa.
func test_encounter_is_described_once() -> void:
	BattleStage.is_instant = false
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["encounters/wolves.json"].description = _TEXTS[0]
	)
	VoiceFixture.write(CampaignFixture.DIRECTORY, {_TEXTS[0]: 1.5})
	NarrationManager.open(CampaignFixture.DIRECTORY, VoiceFixture.LANGUAGE)
	var keeper: EncounterKeeper = world.get_node("EncounterKeeper")
	var hud := keeper.get_stage().get_hud()
	var box: SubtitleBox = hud.get_node("%SubtitleBox")
	check((world.get_node("Story") as Story).request_encounter("wolves"), "o encontro começa")
	await _wait_until(func() -> bool: return box.get_text() == _TEXTS[0])
	check(NarrationManager.is_speaking(), "com a voz do mestre")
	check(_get_voice_duck() < 0.0, "e a música baixa")
	await _wait_until(func() -> bool: return box.speech == null)
	check(not box.visible and _get_voice_duck() == 0.0, "depois, tudo volta")
	check(keeper.get_stage()._described.has("wolves"), "e fica anotado")
	await _wait_until(func() -> bool: return hud.is_asking() or not keeper.is_fighting)
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	check(not NarrationManager.is_speaking(), "ao sair, silêncio")
	_clear_voices()
	BattleStage.is_instant = true


func test_long_subtitles_are_balanced() -> void:
	var row := HBoxContainer.new()
	var box := SubtitleBox.new()
	row.add_child(box)
	add_child(row)
	var text := "Os moradores cochicham um nome, Téo, e olham para o portão leste, trancado há dias."
	for size in NarrationSettings.SIZES.size():
		NarrationManager.set_setting(NarrationSettings.SIZE, size)
		box.speech = NarrationManager.say(text, NarrationSchema.DEFAULT_VOICE)
		await wait_frames(3)
		check(box.size.x <= 1184.0, "dentro da área segura")
		var label: Label = box._label
		check(label.get_line_count() <= 2, "no máximo duas linhas")
		var lines := TextParagraph.new()
		lines.width = label.size.x
		lines.add_string(
			label.text, label.get_theme_font("font"), label.get_theme_font_size("font_size")
		)
		if lines.get_line_count() > 1:
			var share := lines.get_line_width(1) / lines.get_line_width(0)
			check(share > 0.6, "linhas parecidas na letra %d: %.2f" % [size, share])
		NarrationManager.stop(box.speech)
	row.queue_free()


func test_settings_from_both_menus() -> void:
	SceneRouter.go_to_settings()
	await wait_frames(3)
	var menu: NarrationMenu = current_screen().get_node("NarrationMenu")
	await click(current_screen().get_node("%NarrationButton"))
	check(menu.visible, "pelas configurações")
	await click(menu.get_node("%SizeButton"))
	check(NarrationManager.get_setting(NarrationSettings.SIZE) == 2, "letra grande")
	await click(menu.get_node("%VoiceButton"))
	check(not NarrationManager.is_enabled() and "desligada" in menu.get_node("%VoiceButton").text, "sem voz")
	await press_key(KEY_ESCAPE)
	check(not menu.visible and current_screen() is SettingsScreen, "Esc fecha só o menu")

	var world := await open_adventure([0])
	await press(0, JOY_BUTTON_START)
	var pause: PauseMenu = world.get_node("PauseMenu")
	await click(pause.get_node("%NarrationButton"))
	menu = pause.get_node("NarrationMenu")
	check(menu.visible and "grande" in menu.get_node("%SizeButton").text, "pela pausa, com o que foi gravado")
	await press(0, JOY_BUTTON_B)
	check(not menu.visible and pause.visible, "e volta à pausa")


## Uma cena de três tomadas no começo da aventura, com a imagem da primeira em `images/road.png`.
static func _add_scene(files: Dictionary) -> void:
	files["narrations/all.json"].append({
		"id": "scene", "title": "Cena", "when": {"event": "adventure_started"},
		"shots": [
			{
				"image": "images/road.png", "text": _TEXTS[0], "title": "Teste", "subtitle": "Uma cena",
				"to": {"x": 80, "zoom": 130},
			},
			{"text": _TEXTS[1], "fade": "cut", "voice": {"duck": "deep", "style": "mystery"}},
			{"text": _TEXTS[2], "fade": "black", "chapter": "one", "music": "silence"},
		],
	})


func _find_problems(change: Callable) -> String:
	var files := CampaignFixture.create_files()
	change.call(files)
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	check(loader.load_from(CampaignFixture.DIRECTORY) == null, "recusada")
	return "\n".join(loader.problems)


## Começa uma aventura pela cena, alterada por `changes`. A imagem só existe com `has_image`.
func _start_scene(devices: Array[int], changes := {}, has_image := false) -> World:
	var campaign := CampaignFixture.load_changed(func(files: Dictionary) -> void:
		_add_scene(files)
		files["narrations/all.json"][-1].merge(changes, true)
		# A faixa da abertura não interessa aqui.
		files["narrations/all.json"].pop_front()
	)
	check(campaign != null, "campanha válida")
	var image := CampaignFixture.DIRECTORY.path_join("images/road.png")
	if has_image:
		VoiceFixture.write_image(image)
	elif FileAccess.file_exists(image):
		DirAccess.remove_absolute(image)
	NextAdventure.campaign_directory = CampaignFixture.DIRECTORY
	return await start_adventure(devices)


func _open_with_window(text: String) -> World:
	CampaignFixture.load_changed(func(files: Dictionary) -> void:
		files["narrations/all.json"][0].merge({"text": text, "wait": true}, true)
	)
	NextAdventure.campaign_directory = CampaignFixture.DIRECTORY
	var world := await start_adventure([0])
	await _wait_until(func() -> bool:
		return world.get_node("AdventureUi/NarrationWindow").visible
	)
	return world


func _get_cinematic(world: World) -> CinematicWindow:
	return world.get_node("AdventureUi/CinematicWindow")


## Redução da música por causa da voz. Um aviso do jogo pode pedir outra.
func _get_voice_duck() -> float:
	return AudioManager._ducks.get("voice", {}).get(AudioSettings.MUSIC, 0.0)


func _is_map_visible(world: World) -> bool:
	var curtain: ColorRect = world.get_node("ScreenFade/Curtain")
	var window := _get_cinematic(world)
	return not curtain.visible and window._curtain.modulate.a < 1.0 and not window._scene.visible


## Confirma até a cena mostrar a tomada `last`, contada do fim, ou até acabarem todas com 0.
func _pass_shots(window: CinematicWindow, last: int) -> void:
	for _frame in 600:
		var is_there: bool = (
			window._stage in [CinematicWindow._Stage.WAITING, CinematicWindow._Stage.LEAVING]
			if last == 0 else window._index >= window._narration.shots.size() - last
		)
		if is_there or not window.visible:
			return
		await press(0, JOY_BUTTON_A)


func _wait_until(condition: Callable) -> void:
	for _frame in 1800:
		if condition.call():
			return
		await wait_frames(1)
	check(false, "esperou demais")


func _create_press(device: int, button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = true
	return event


## Anota as narrações e o fim da campanha, na ordem.
func _watch_events() -> Array[String]:
	var events: Array[String] = []
	var watch := func(event: GameEvent) -> void:
		if event.type in [
			GameEvent.NARRATION_STARTED, GameEvent.NARRATION_ENDED, GameEvent.CAMPAIGN_ENDED,
		]:
			events.append("%s:%s" % [event.type, event.data.narration])
	GameEvents.published.connect(watch)
	tree_exiting.connect(func() -> void: GameEvents.published.disconnect(watch), CONNECT_ONE_SHOT)
	return events


func _clear_voices() -> void:
	VoiceFixture.write_index(CampaignFixture.DIRECTORY, {"format": VoiceBook.FORMAT, "lines": {}})

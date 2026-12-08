extends TestSuite
## Objetos da campanha: regras na história, aparência no mapa e janela de leitura.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
const _SAFE_AREA := Rect2(48.0, 28.0, 1184.0, 664.0)
## Entidades da campanha de teste que os testes daqui substituem.
const _NPC := {"kind": "npc", "spot": "plaza_center", "npc": "ana"}
const _GATE := {
	"kind": "door", "spot": "forest_gate", "id": "gate", "name": "Portão", "pages": ["Abriu."],
	"locked": {"if": [{"flag": "has_key", "is": false}], "text": "Trancado."},
}
const _BOX := {
	"kind": "chest", "spot": "plaza_corner", "id": "box", "name": "Baú", "pages": ["Uma chave."],
	"effects": [{"set_flag": "has_key"}],
	"loot": {"gold": 10, "items": [{"id": "key"}]},
}

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	CampaignFixture.clear()


func test_chest_gives_its_content_once() -> void:
	_begin([_BOX])
	check(_story.get_object_state("box") == "closed", "começa fechado")
	_story.use_object("box", 0, null)
	_story.use_object("box", 1, null)
	check(_story.get_object_state("box") == "open", "aberto")
	check(_get_readings() == [["Uma chave."], ["Está vazio."]], "leituras: %s" % [_get_readings()])
	check(_count(GameEvent.FLAG_CHANGED) == 1, "efeitos uma só vez")
	check(_count(GameEvent.OBJECT_STATE_CHANGED) == 1, "abre uma só vez")
	check(_count(GameEvent.OBJECT_USED) == 2, "os dois usos são contados")
	check(_story.get_rewards() == [{
		"source": "box", "text": "", "gold": 10, "experience": 0,
		"items": [{"id": "key", "count": 1}],
	}], "recompensa: %s" % [_story.get_rewards()])
	check(_count(GameEvent.REWARD_GRANTED) == 1, "recompensa uma só vez")


func test_chest_opened_by_the_story_is_empty() -> void:
	_begin([_BOX])
	_story.apply([{"set_object": "box", "to": "open"}])
	_story.use_object("box", 0, null)
	check(_get_readings() == [["Está vazio."]], "o conteúdo já foi levado")
	check(_story.get_rewards().is_empty() and not _story.has_flag("has_key"), "nada é entregue")
	_story.apply([{"set_object": "box", "to": "closed"}])
	_story.use_object("box", 0, null)
	check(not _story.has_flag("has_key"), "fechar de novo não devolve o conteúdo")


func test_lock_depends_on_the_story_and_on_who_tries() -> void:
	var gate := _GATE.duplicate(true)
	gate.locked["if"].append({"not": {"class": "rogue"}})
	_begin([_BOX, gate])
	var sheet := create_sheet("Teste")
	check(_story.is_object_locked("gate", sheet), "trancado")
	_story.use_object("gate", 0, sheet)
	check(_get_readings() == [["Trancado."]], "explica por quê")
	check(_count(GameEvent.OBJECT_REFUSED) == 1 and _count(GameEvent.OBJECT_USED) == 0, "recusado")
	check(_story.get_object_state("gate") == "closed", "continua fechado")

	sheet.character_class = CharacterCatalog.find_class("rogue")
	check(not _story.is_object_locked("gate", sheet), "o ladino passa")
	_story.use_object("box", 0, null)
	check(not _story.is_object_locked("gate"), "a chave serve a todos")
	_story.use_object("gate", 0, null)
	check(_story.get_object_state("gate") == "open", "aberto")
	check(_get_readings()[-1] == ["Abriu."], "conta o que aconteceu")
	_story.apply([{"clear_flag": "has_key"}])
	check(not _story.is_object_locked("gate"), "o que está aberto não volta a trancar")
	_events.clear()
	_story.use_object("gate", 0, null)
	check(_events.is_empty() and not _story.can_use_object("gate"), "nada mais a fazer")


func test_signs_and_clues_can_be_read_again() -> void:
	for kind: String in ["sign", "book", "clue"]:
		_begin([{
			"kind": kind, "spot": "plaza_corner", "id": "thing", "name": "Coisa",
			"pages": ["Um.", "Dois."], "effects": [{"journal": "Lido."}],
		}])
		_story.use_object("thing", 0, null)
		_story.use_object("thing", 1, null)
		check(_get_readings() == [["Um.", "Dois."], ["Um.", "Dois."]], "%s: relido" % kind)
		check(_story.get_journal() == ["Lido."], "%s: efeitos uma só vez" % kind)
		var read: String = CampaignSchema.OBJECT_STATES[kind][1]
		check(_story.get_object_state("thing") == read, "%s: marcado como visto" % kind)


func test_lever_moves_a_mechanism() -> void:
	var lever := {
		"kind": "lever", "spot": "plaza_corner", "id": "lever", "name": "Alavanca",
		"effects": [{"set_object": "grate", "to": "open"}],
	}
	var grate := {
		"kind": "door", "look": "grate", "spot": "forest_gate", "id": "grate", "name": "Grade",
		"locked": {"text": "Não se move."},
	}
	_begin([lever, grate])
	_story.use_object("lever", 0, null)
	check(_story.get_object_state("grate") == "open", "a grade abre")
	check(not _story.can_use_object("lever"), "sem volta, fica acionada")

	lever.effects_off = [{"set_object": "grate", "to": "closed"}]
	_begin([lever, grate])
	for state: String in ["open", "closed", "open"]:
		_story.use_object("lever", 0, null)
		check(_story.get_object_state("grate") == state, "a grade acompanha: %s" % state)


func test_campfire_prepares_the_rest() -> void:
	_begin([{
		"kind": "campfire", "spot": "plaza_corner", "id": "fire", "name": "Fogueira",
		"pages": ["O fogo pega."], "rest_text": "Descansam.",
	}])
	_story.use_object("fire", 0, null)
	check(_story.get_object_state("fire") == "lit", "acesa")
	check(_count(GameEvent.REST_REQUESTED) == 0, "acender não é descansar")
	_story.use_object("fire", 2, null)
	check(_get_readings() == [["O fogo pega."], ["Descansam."]], "leituras: %s" % [_get_readings()])
	check(_events[-1].type == GameEvent.REST_REQUESTED, "pede o descanso")
	check(_events[-1].data == {"object": "fire", "player": 2}, "dados: %s" % [_events[-1].data])


## Só o fogo que a campanha marcou descansa, uma vez, e só quando alguém precisa.
func test_campfire_can_allow_one_rest() -> void:
	_begin([{
		"kind": "campfire", "spot": "plaza_corner", "id": "fire", "name": "Fogueira",
		"state": "lit", "rest": "short",
	}])
	_story.heroes[0] = create_sheet_as("warrior", "human", {})
	_story.dice.source = LoadedDice.new([6])
	var vitality := _story.get_hero(0).vitality
	_story.use_object("fire", 0, null)
	check(_events[-1].type == GameEvent.HEROES_RESTED and _events[-1].data.healed.is_empty(), "inteiro")
	check(not _story.is_met([{"rested": "fire", "is": true}]), "então o descanso fica para depois")
	hurt(vitality, 1)
	_story.use_object("fire", 0, null)
	check(vitality.hit_points == 6, "um dado de vida: %d" % vitality.hit_points)
	check(_events[-1].data.healed[0].amount == 5, "conta quanto")
	check(_story.is_met([{"rested": "fire", "is": true}]), "e a história sabe")
	hurt(vitality, 1)
	_story.get_hero(0).spent_hit_dice = 0
	_story.use_object("fire", 0, null)
	check(vitality.hit_points == 1, "uma vez só")


func test_object_conditions_and_initial_state() -> void:
	var open_box := _BOX.duplicate()
	open_box.state = "open"
	_begin([open_box])
	check(_story.is_met([{"object": "box", "is": "open"}]), "estado inicial da campanha")
	check(not _story.is_met([{"object": "box", "is": "closed"}]), "e não o do tipo")


func test_object_mistakes_are_reported() -> void:
	var cases: Array[Array] = [
		[{"look": "marble"}, "não existe a aparência"],
		[{"state": "lit"}, "closed ou open"],
		[{"effects": [{"set_object": "box", "to": "lit"}]}, "closed ou open"],
		[{"effects": [{"set_object": "ghost", "to": "open"}]}, "o objeto 'ghost'"],
		[{"if": [{"object": "ghost", "is": "open"}]}, "o objeto 'ghost'"],
		[{"loot": {"gold": -1}}, "gold"],
	]
	for case in cases:
		var files := CampaignFixture.create_files()
		files["maps/village.json"].entities[1].merge(case[0], true)
		CampaignFixture.save(files)
		var loader := CampaignLoader.new()
		check(loader.load_from(CampaignFixture.DIRECTORY) == null, "recusada: %s" % [case[0]])
		check("\n".join(loader.problems).contains(case[1]), "%s: %s" % [case[0], loader.problems])


## Toda aparência precisa mostrar todos os estados do seu tipo.
func test_every_look_shows_every_state() -> void:
	var kinds := {}
	for file_name in DirAccess.get_files_at("res://src/world/entities/looks"):
		if not file_name.ends_with(".tscn"):
			continue
		var kind := file_name.get_basename().get_slice("_", 0)
		kinds[kind] = true
		check(CampaignSchema.OBJECT_STATES.has(kind), "%s é de um tipo conhecido" % file_name)
		var look: ObjectLook = load("res://src/world/entities/looks/" + file_name).instantiate()
		add_child(look)
		for state: String in CampaignSchema.OBJECT_STATES[kind]:
			var sprite := look.get_node_or_null("Sprite") as AnimatedSprite2D
			check(
				sprite == null or sprite.sprite_frames.has_animation(state),
				"%s mostra %s" % [file_name, state]
			)
			look.show_state(state, false)
		look.free()
	check(kinds.size() == CampaignSchema.OBJECT_STATES.size(), "uma aparência por tipo")


func test_object_in_the_map_shows_its_state() -> void:
	var world := await _open([0, 1], [_NPC, _BOX, _GATE])
	var box := _get_object(world, "box")
	var gate := _get_object(world, "gate")
	check(_get_animation(box) == "closed" and _get_animation(gate) == "closed", "fechados")
	check(not gate.get_node("Padlock").visible, "longe, sem cadeado")

	await _approach(world, 1, gate)
	check(_get_prompt(world, 1) == "J2  A: Abrir Portão", "aviso: %s" % _get_prompt(world, 1))
	check(gate.get_node("Padlock").visible, "perto, o cadeado aparece")
	await press(1, JOY_BUTTON_A, 2)
	check(_get_animation(gate) == "closed", "trancado não abre")
	check(_is_blocked(gate), "e bloqueia o caminho")

	await _approach(world, 0, box)
	await press(0, JOY_BUTTON_A)
	check(_get_animation(box) == "to_open", "o baú se move")
	await wait_frames(40)
	check(_get_animation(box) == "open", "e fica aberto")
	check(_get_window(world).visible, "o conteúdo é lido")
	await press(0, JOY_BUTTON_A)
	await wait_physics(2)
	check(_get_prompt(world, 0) == "J1  A: Olhar Baú", "aviso: %s" % _get_prompt(world, 0))
	check(not gate.get_node("Padlock").visible, "a chave tira o cadeado")

	await press(1, JOY_BUTTON_A, 2)
	await wait_frames(40)
	check(_get_animation(gate) == "open" and not _is_blocked(gate), "passagem livre")
	check(get_characters(world)[1].interactor.target == null, "porta aberta não é mais alvo")


## Um objeto que sai do mapa não volta a ser usado enquanto some, aconteça o que acontecer.
func test_leaving_object_cannot_be_used() -> void:
	var world := await _open([0, 1], [_NPC, _BOX, _GATE])
	var box := _get_object(world, "box")
	await _approach(world, 0, box)
	check(get_characters(world)[0].interactor.target != null, "ao alcance")
	box.leave()
	GameEvents.publish(GameEvent.FLAG_CHANGED, {"flag": "any", "value": true})
	await wait_physics(2)
	check(get_characters(world)[0].interactor.target == null, "some sem poder ser usado")


func test_players_open_the_same_chest_together() -> void:
	var world := await _open([InputDevice.KEYBOARD, 1, 2, 3], [_NPC, _BOX, _GATE])
	for index in 4:
		await _approach(world, index, _get_object(world, "box"))
	_events.clear()
	# Todos no mesmo quadro.
	set_key(KEY_ENTER, true)
	for device: int in [1, 2, 3]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = JOY_BUTTON_A
		event.pressed = true
		Input.parse_input_event(event)
	await wait_frames(3)
	set_key(KEY_ENTER, false)
	check(_count(GameEvent.OBJECT_USED) == 1, "só um abre: %d" % _count(GameEvent.OBJECT_USED))
	check(_count(GameEvent.REWARD_GRANTED) == 1, "uma recompensa")
	check(_get_window(world).get_node("%PlayerLabel").text == "J1 lê", "o primeiro lê")
	check(not _get_prompts(world).visible, "os outros esperam")


func test_players_use_different_objects_in_a_row() -> void:
	var sign_definition := {
		"kind": "sign", "spot": "notice_board", "id": "sign", "name": "Placa", "pages": ["Olá."]
	}
	var world := await _open([0, 1], [_NPC, _BOX, sign_definition])
	await _approach(world, 0, _get_object(world, "box"))
	await _approach(world, 1, _get_object(world, "sign"))
	await press(0, JOY_BUTTON_A)
	var window := _get_window(world)
	await press(1, JOY_BUTTON_A)
	check(window.get_node("%TitleLabel").text == "Baú", "uma janela de cada vez")
	await press(0, JOY_BUTTON_A)
	check(not window.visible, "o segundo não comanda, e o primeiro fecha")
	await wait_physics(2)
	await press(1, JOY_BUTTON_A)
	check(window.get_node("%TitleLabel").text == "Placa", "agora é a vez do outro")
	check(window.get_node("%PlayerLabel").text == "J2 lê", "quem lê")


func test_reading_window_turns_pages() -> void:
	var book := {
		"kind": "book", "spot": "plaza_corner", "id": "book", "name": "Diário",
		"pages": ["Primeira.", "Segunda.", "Terceira."],
	}
	var world := await _open([InputDevice.KEYBOARD, 1], [_NPC, book])
	await _approach(world, 1, _get_object(world, "book"))
	await press(1, JOY_BUTTON_A)
	var window := _get_window(world)
	check(_get_page(window) == ["Primeira.", "Página 1 de 3"], "primeira: %s" % [_get_page(window)])
	await press(1, JOY_BUTTON_DPAD_LEFT)
	check(_get_page(window)[0] == "Primeira.", "não há página antes")
	await press_key(KEY_D)
	check(_get_page(window)[0] == "Primeira.", "só quem abriu vira")
	await press(1, JOY_BUTTON_DPAD_RIGHT)
	await press(1, JOY_BUTTON_A)
	check(_get_page(window) == ["Terceira.", "Página 3 de 3"], "última")
	await press(1, JOY_BUTTON_DPAD_RIGHT)
	check(window.visible, "a direção não fecha")
	await press(1, JOY_BUTTON_DPAD_LEFT)
	check(_get_page(window)[0] == "Segunda.", "volta para reler")
	await press(1, JOY_BUTTON_B)
	check(not window.visible, "fecha a qualquer momento")

	await _approach(world, 0, _get_object(world, "book"))
	await press_key(KEY_SPACE)
	await press_key(KEY_D, 2)
	check(_get_page(window)[0] == "Terceira.", "teclado vira")
	await press_key(KEY_A)
	check(_get_page(window)[0] == "Segunda.", "e volta")
	await click(window)
	check(_get_page(window)[0] == "Terceira.", "o clique avança")
	await press_key(KEY_ESCAPE)
	check(world.get_node("PauseMenu").visible, "Esc pausa, como sempre")
	await press_key(KEY_ESCAPE)
	await press_key(KEY_ENTER)
	check(not window.visible, "a última página fecha")


func test_waiting_windows_open_in_order() -> void:
	var world := await _open([0], [_NPC])
	var window := _get_window(world)
	for title: String in ["Um", "Dois", "Três"]:
		GameEvents.publish(GameEvent.READING_REQUESTED, {
			"title": title, "pages": ["Texto."], "kind": "sign", "player": 0
		})
	for title: String in ["Um", "Dois", "Três"]:
		check(window.visible and window.get_node("%TitleLabel").text == title, "vez de %s" % title)
		check(world.get_node("Party").is_frozen, "o grupo espera por %s" % title)
		await press(0, JOY_BUTTON_A)
	check(not window.visible and not world.get_node("Party").is_frozen, "todas lidas")


func test_longest_reading_fits_the_screen() -> void:
	var words := "palavras compridas "
	var world := await _open([0], [_NPC])
	GameEvents.publish(GameEvent.READING_REQUESTED, {
		"title": "W".repeat(CampaignSchema.MAX_NAME_LENGTH),
		"pages": [words.repeat(60).left(CampaignSchema.MAX_TEXT_LENGTH)],
		"kind": "book", "player": 0,
	})
	await wait_frames(3)
	var window := _get_window(world)
	check(_SAFE_AREA.encloses(window.get_global_rect()), "janela: %s" % window.get_global_rect())
	var ribbons: Control = window.get_node("Overlay/Ribbons")
	check(_SAFE_AREA.encloses(ribbons.get_global_rect()), "fitas: %s" % ribbons.get_global_rect())
	for label: Label in window.find_children("*", "Label", true, false):
		check(label.get_theme_font_size("font_size") >= 18, "%s legível na TV" % label.name)
		check(label.get_visible_line_count() == label.get_line_count(), "%s inteiro" % label.name)


## Lê uma campanha com estas entidades no mapa, sem abrir a aventura.
func _begin(entities: Array) -> void:
	var campaign := CampaignFixture.load_changed(_replace_entities.bind(entities))
	check(campaign != null, "campanha de teste aceita")
	if is_instance_valid(_story):
		_story.free()
	_story = Story.new()
	_story.campaign = campaign
	add_child(_story)
	_events.clear()


func _open(devices: Array[int], entities: Array) -> World:
	if is_instance_valid(_story):
		_story.free()
	return await open_fixture(devices, _replace_entities.bind(entities))


## Deixa no mapa só estas entidades, sem o que cita as originais.
func _replace_entities(files: Dictionary, entities: Array) -> void:
	files["maps/village.json"].entities = [_NPC] + entities.filter(
		func(entity: Dictionary) -> bool: return entity != _NPC
	)
	files["encounters/wolves.json"] = null
	files["narrations/all.json"] = null
	var has_key := JSON.stringify(entities).contains("set_flag")
	if not has_key:
		files["dialogues/ana.json"].nodes[1].effects = [{"set_flag": "has_key"}]


func _get_readings() -> Array:
	return _events.filter(
		func(event: GameEvent) -> bool: return event.type == GameEvent.READING_REQUESTED
	).map(func(event: GameEvent) -> Array: return event.data.pages)


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()


func _get_object(world: World, object_id: String) -> MapObject:
	for object: MapObject in world.get_node("Objects").get_children():
		if object.get_id() == object_id:
			return object
	check(false, "o objeto %s está no mapa" % object_id)
	return null


## Coloca o jogador ao lado do objeto, sem empurrar os outros.
func _approach(world: World, index: int, object: MapObject) -> void:
	var center: Vector2 = object.get_node("Interactable").global_position
	var side := Vector2.DOWN.rotated(index * PI / 2.0)
	get_characters(world)[index].global_position = center + side * 32.0
	await wait_physics(4)


func _get_look(object: MapObject) -> ObjectLook:
	return object.find_children("*", "ObjectLook", false, false)[0]


func _get_animation(object: MapObject) -> String:
	return _get_look(object).get_node("Sprite").animation


func _is_blocked(object: MapObject) -> bool:
	return not _get_look(object).get_node("Body/CollisionShape2D").disabled


func _get_window(world: World) -> ReadingWindow:
	return world.get_node("AdventureUi/ReadingWindow")


func _get_page(window: ReadingWindow) -> Array[String]:
	return [window.get_node("%TextLabel").text, window.get_node("%PageLabel").text]


func _get_prompts(world: World) -> Control:
	return world.get_node("AdventureUi/InteractionPrompts")


func _get_prompt(world: World, index: int) -> String:
	var prompt := _get_prompts(world).get_child(index)
	return prompt.get_node("Label").text if prompt.visible else ""

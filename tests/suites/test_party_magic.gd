extends TestSuite
## Magias, talentos e luzes fora das lutas, experiência e níveis na história, e como a campanha reage a
## uma magia.

const _MAGE := 0
const _CLERIC := 1
const _WARRIOR := 2
const _BOX := {
	"kind": "chest", "spot": "plaza_corner", "id": "box", "name": "Baú", "pages": ["Uma chave."],
	"effects": [{"set_flag": "has_key"}],
}
const _PICK := {
	"id": "pick", "name": "Fechadura", "text": "Tranca.", "attribute": "dexterity",
	"difficulty": 30, "success_text": "Abre.", "failure_text": "Nada.",
}

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_healing_spends_a_slot() -> void:
	_begin()
	var warrior := _story.get_hero(_WARRIOR)
	var cleric := _story.get_hero(_CLERIC)
	check(_cast(_CLERIC, "cure_wounds", 1, _WARRIOR) == "Já está com a vida cheia.", "sem desperdício")
	check(cleric.magic.get_slots_left(1) == 2, "recusada, não gasta nada")
	hurt(warrior.vitality, 1)
	_story.dice.source = LoadedDice.new([1])
	check(_cast(_CLERIC, "cure_wounds", 1, _WARRIOR).is_empty(), "conjura no companheiro")
	var expected := 1 + cleric.sheet.get_modifier(Attributes.WISDOM) + 3
	check(warrior.vitality.hit_points == 1 + expected, "dado, Sabedoria e domínio da Vida")
	check(cleric.magic.get_slots_left(1) == 1, "gasta um espaço")
	var fact: Dictionary = _last(GameEvent.SPELL_CAST).data
	check(fact.spell == "cure_wounds" and fact.player == _CLERIC and fact.slot == 1, "conta o que foi")
	check(fact.results == [{"player": _WARRIOR, "amount": expected}], "e quanto curou: %s" % fact)
	cleric.magic.spend_slot(1)
	check(not _cast(_CLERIC, "cure_wounds", 1, _WARRIOR).is_empty(), "sem espaços, não conjura")
	check(not _cast(_CLERIC, "cure_wounds", 1, 3).is_empty(), "nem em quem não está no grupo")
	check(not _cast(_WARRIOR, "cure_wounds", 1, _WARRIOR).is_empty(), "nem quem não a conhece")
	check(not _cast(_MAGE, "magic_missile", 1, _WARRIOR).is_empty(), "nem uma magia de luta")


func test_one_concentration_at_a_time() -> void:
	_begin()
	var cleric := _story.get_hero(_CLERIC)
	check(_cast(_CLERIC, "guidance", 0, _WARRIOR).is_empty(), "truque, sem espaço")
	check(cleric.magic.concentration.spell == "guidance", "exige concentração")
	check(_story.get_hero(_WARRIOR).vitality.boons.has("guidance"), "o companheiro recebe")
	check(_cast(_CLERIC, "guidance", 0, _MAGE).is_empty(), "muda de ideia")
	check(not _story.get_hero(_WARRIOR).vitality.boons.has("guidance"), "o primeiro perde")
	check(_story.get_hero(_MAGE).vitality.boons.has("guidance"), "o segundo ganha")
	check(_cast(_CLERIC, "shield_of_faith", 1, _WARRIOR).is_empty(), "outra magia")
	check(not _story.get_hero(_MAGE).vitality.boons.has("guidance"), "encerra a anterior")
	check(cleric.magic.concentration.spell == "shield_of_faith", "e toma o lugar")
	_story.magic.stop_concentration(_CLERIC)
	check(not _story.get_hero(_WARRIOR).vitality.boons.has("shield_of_faith"), "parar encerra tudo")


func test_guidance_helps_one_check() -> void:
	_begin({}, func(files: Dictionary) -> void:
		files["maps/village.json"].entities[1].locked = {"text": "Trancado.", "check": "pick"}
		files["checks/all.json"] = [_PICK.merged({"retry": "always", "difficulty": 25}, true)]
	)
	_cast(_CLERIC, "guidance", 0, _WARRIOR)
	_story.dice.source = LoadedDice.new([10, 3])
	for time in 2:
		_story.use_object("box", _WARRIOR, _story.heroes[_WARRIOR])
		var session := _story.open_check(_last(GameEvent.CHECK_REQUESTED).data)
		session.lead(_WARRIOR)
		var reasons := session.roll(_WARRIOR).modifiers.map(
			func(modifier: Dictionary) -> String: return modifier.reason
		)
		_story.close_check()
		check(("Orientação" in reasons) == (time == 0), "só no primeiro teste: %s" % [reasons])
	check(_story.get_hero(_CLERIC).magic.concentration.is_empty(), "e a concentração termina")


func test_spells_end_when_the_game_says() -> void:
	_begin()
	_cast(_MAGE, "mage_armor", 1, _MAGE)
	_cast(_MAGE, "light", 0, _MAGE)
	_cast(_CLERIC, "shield_of_faith", 1, _WARRIOR)
	var mage := _story.get_hero(_MAGE)
	check(mage.vitality.boons.has("mage_armor") and _story.magic.has_light(), "armadura e luz")
	check(mage.get_armor_class() == 13 + mage.sheet.get_modifier(Attributes.DEXTERITY), "armadura 13")
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	check(not _story.get_hero(_WARRIOR).vitality.boons.has("shield_of_faith"), "10 minutos: o mapa")
	check(_story.get_hero(_CLERIC).magic.concentration.is_empty(), "e a concentração dela")
	check(mage.vitality.boons.has("mage_armor") and _story.magic.has_light(), "as longas continuam")
	hurt(_story.get_hero(_WARRIOR).vitality, 1)
	_story.apply([{"rest": "short", "id": "nap", "meal": false}])
	check(not _story.magic.has_light(), "1 hora: o descanso curto, mesmo de quem só esperou")
	check(mage.vitality.boons.has("mage_armor"), "8 horas passam dele")
	_story.apply([{"rest": "long", "id": "night", "meal": true}])
	check(not mage.vitality.boons.has("mage_armor"), "mas não de uma noite")


func test_rituals_are_free() -> void:
	_begin()
	var mage := _story.get_hero(_MAGE)
	mage.magic.prepared.erase("detect_magic")
	if "detect_magic" not in mage.magic.book:
		mage.magic.book.append("detect_magic")
	var spell := SpellCatalog.find("detect_magic")
	check(spell in _story.magic.list_spells(_MAGE), "está no livro")
	check(_story.magic.list_slots(_MAGE, spell) == [0], "sem gastar espaço")
	check(not _story.magic.is_sensing(), "ninguém sente nada")
	check(_cast(_MAGE, "detect_magic", 0, _MAGE).is_empty(), "conjura como ritual")
	check(mage.magic.get_slots_left(1) == 2 and _story.magic.is_sensing(), "e sente magia")
	check(not _cast(_MAGE, "detect_magic", 0, _MAGE).is_empty(), "de novo não faz sentido")
	_story.magic.stop_concentration(_MAGE)
	check(not _story.magic.is_sensing(), "até parar")


func test_talents_outside_battle() -> void:
	_begin()
	var warrior := _story.get_hero(_WARRIOR)
	check(
		_story.magic.list_talents(_WARRIOR).map(func(one: Talent) -> String: return one.id)
		== ["second_wind"], "só o que serve"
	)
	check(not _use(_WARRIOR, "second_wind").is_empty(), "inteiro, não precisa")
	hurt(warrior.vitality, 2)
	_story.dice.source = LoadedDice.new([4])
	check(_use(_WARRIOR, "second_wind").is_empty(), "recupera o fôlego")
	check(warrior.vitality.hit_points == 7, "1d10 e o nível: %d" % warrior.vitality.hit_points)
	check(_last(GameEvent.TALENT_USED).data.results == [{"player": 2, "amount": 5}], "conta quanto")
	check(not _use(_WARRIOR, "second_wind").is_empty(), "uma vez por descanso")
	check(not _use(_MAGE, "second_wind").is_empty(), "e só quem o tem")
	_story.apply([{"rest": "short", "id": "nap", "meal": false}])
	check(warrior.talent_uses.find_problem("second_wind").is_empty(), "o descanso devolve")
	check(_last(GameEvent.HEROES_RESTED).data.healed[0].has_power, "e o aviso conta")


func test_experience_is_shared_and_opens_a_level() -> void:
	_begin({"reward": {"experience": 10}})
	_events.clear()
	_story.request_encounter("wolves")
	_story.close_encounter("won")
	check(_story.get_rewards()[-1].experience == 43, "100 entre três e mais 10 para cada")
	for sheet: CharacterSheet in _story.heroes.values():
		check(sheet.experience == 43, "%s recebe" % sheet.character_name)
	check(_count(GameEvent.GROWTH_REQUESTED) == 0, "ainda falta para o nível 2")
	for _time in 2:
		_story.apply([{
			"reward": {"text": "", "gold": 0, "experience": 300, "items": []}, "id": "deed"
		}])
	check(_story.heroes[0].experience == 343, "uma recompensa não se repete")
	check(_count(GameEvent.GROWTH_REQUESTED) == 1 and _story.has_growth(), "nível 2 à espera")
	for player in _story.heroes:
		check(_story.grow(player, _story.get_hero(player).plan_level()).is_empty(), "cresce")
	check(not _story.has_growth() and _count(GameEvent.LEVEL_GAINED) == 3, "todos no nível 2")
	check(not _story.grow(0, _story.get_hero(0).plan_level()).is_empty(), "e só uma vez")


func test_checkpoint_brings_magic_and_levels_back() -> void:
	_begin()
	_cast(_MAGE, "mage_armor", 1, _MAGE)
	_cast(_MAGE, "light", 0, _MAGE)
	_cast(_CLERIC, "guidance", 0, _WARRIOR)
	var saved := _story.save()
	_story.magic.stop_concentration(_CLERIC)
	_cast(_MAGE, "mage_armor", 1, _WARRIOR)
	_story.get_hero(_MAGE).end_spells(SpellLife.Moment.LONG_REST)
	_story.heroes[_MAGE].experience = 900
	_story.get_hero(_MAGE).grow_alone()
	_story.restore(saved)
	var mage := _story.get_hero(_MAGE)
	check(mage.sheet.level == 1 and mage.sheet.experience == 0, "nível e experiência")
	check(mage.magic.get_slots_left(1) == 1 and mage.vitality.boons.has("mage_armor"), "espaços e magias")
	check(_story.magic.has_light(), "a luz")
	check(_story.get_hero(_WARRIOR).vitality.boons.has("guidance"), "o que deu aos outros")
	check(_story.get_hero(_CLERIC).magic.concentration.spell == "guidance", "e a concentração")


func test_torch_is_for_everyone() -> void:
	_begin()
	_story.get_hero(_WARRIOR).pack.add("torch")
	var count := _story.get_hero(_WARRIOR).count_item("torch")
	check(_story.is_met([{"light": false}]), "no escuro")
	check(not _use_torch(_WARRIOR, _MAGE).is_empty(), "cada um leva a sua")
	check(_use_torch(_WARRIOR, _WARRIOR).is_empty(), "acende")
	check(_story.is_met([{"light": true}]), "a história percebe")
	check(not _use_torch(_WARRIOR, _WARRIOR).is_empty(), "uma por vez")
	check(_story.get_hero(_WARRIOR).count_item("torch") == count - 1, "gasta uma")


func test_hand_uses_things_from_afar() -> void:
	_begin()
	check(_enchant("box", _WARRIOR, "mage_hand") != "", "quem não conhece não conjura")
	check(_enchant("gate", _MAGE, "mage_hand") == "Não faria efeito nisso.", "não atravessa passagens")
	check(_enchant("box", _MAGE, "mage_hand").is_empty(), "abre o baú")
	check(_story.get_object_state("box") == "open" and _story.has_flag("has_key"), "como de perto")
	check(_last(GameEvent.SPELL_CAST).data.object == "box", "o fato diz em quê")


func test_no_spell_breaks_a_story_lock() -> void:
	_begin({}, func(files: Dictionary) -> void:
		files["maps/village.json"].entities[1].locked = {"text": "Selado."}
	)
	_teach("knock", 2)
	for spell: String in ["mage_hand", "knock"]:
		var slot := SpellCatalog.find(spell).level
		check(not _enchant("box", _MAGE, spell, slot).is_empty(), "%s não abre" % spell)
	check(_story.get_hero(_MAGE).magic.get_slots_left(2) == 2, "e não gasta nada")
	check(_story.is_object_locked("box"), "continua selado")


func test_knock_opens_what_a_check_would() -> void:
	_begin({}, func(files: Dictionary) -> void:
		files["maps/village.json"].entities[1].locked = {"text": "Trancado.", "check": "pick"}
		files["checks/all.json"] = [_PICK]
	)
	_teach("knock", 2)
	check(_enchant("box", _MAGE, "knock", 2).is_empty(), "destranca")
	check(_story.get_object_state("box") == "open" and _story.has_flag("has_key"), "e abre")
	check(_count(GameEvent.CHECK_REQUESTED) == 0, "sem teste nenhum")
	check(_story.get_check_state("pick") == CheckLog.UNTRIED, "que continua por fazer")


func test_campaign_writes_its_own_reactions() -> void:
	_begin({}, func(files: Dictionary) -> void:
		files["maps/village.json"].entities[1].merge({
			"locked": {"text": "Selado."},
			"spells": [
				{"spell": "fire_bolt", "if": [{"light": true}], "pages": ["Cedo demais."]},
				{
					"spell": "fire_bolt", "pages": ["O lacre derrete."], "use": true,
					"effects": [{"journal": "Derreteu."}],
				},
			],
		})
	)
	check(_enchant("box", _MAGE, "fire_bolt").is_empty(), "a campanha sabe reagir")
	check(_list_pages() == [["O lacre derrete."], ["Uma chave."]], "conta e abre: %s" % [_list_pages()])
	check(_story.get_journal() == ["Derreteu."], "com as consequências dela")
	check(not _enchant("box", _MAGE, "fire_bolt").is_empty(), "uma só vez")


func test_aura_shows_only_to_who_senses_it() -> void:
	_begin({}, func(files: Dictionary) -> void:
		files["maps/village.json"].entities[1].aura = {
			"school": "abjuration", "text": "Proteção antiga.", "effects": [{"journal": "Sentida."}]
		}
	)
	check(_story.get_aura("box").is_empty(), "ninguém vê")
	_story.get_hero(_MAGE).magic.book.append("detect_magic")
	_cast(_MAGE, "detect_magic", 0, _MAGE)
	check(_story.get_aura("box") == "abjuration", "agora brilha")
	for _time in 2:
		_story.use_object("box", _WARRIOR, _story.heroes[_WARRIOR])
	check(
		_list_pages() == [["Proteção antiga."], ["Uma chave."], ["Está vazio."]],
		"explica uma vez: %s" % [_list_pages()]
	)
	check(_story.get_journal() == ["Sentida."], "e a campanha reage uma vez")


func test_answer_can_cost_a_spell() -> void:
	_begin()
	var condition: Array = [{"can_cast": "cure_wounds"}]
	check(_story.is_met(condition, _story.heroes[_CLERIC]), "o clérigo consegue")
	check(not _story.is_met(condition, _story.heroes[_WARRIOR]), "o guerreiro, não")
	check(not _story.is_met(condition), "nem ninguém")
	_story.apply([{"cast": "cure_wounds"}], _CLERIC)
	check(_story.get_hero(_CLERIC).magic.get_slots_left(1) == 1, "gasta um espaço")
	_story.apply([{"cast": "cure_wounds"}, {"cast": "cure_wounds"}], _CLERIC)
	check(_story.get_hero(_CLERIC).magic.get_slots_left(1) == 0, "nunca mais do que tem")
	check(_count(GameEvent.SPELL_CAST) == 2, "nem conta o que não houve")
	check(not _story.is_met(condition, _story.heroes[_CLERIC]), "agora não dá mais")


func test_campaign_mistakes_about_magic_are_reported() -> void:
	for case: Array in [
		[{"spells": [{"spell": "wish"}]}, "não existe a magia 'wish'"],
		[{"spells": [{"spell": "cure_wounds"}]}, "não se conjura em um objeto"],
		[{"aura": {"school": "cooking", "text": "Cheira bem."}}, "school"],
		[{"if": [{"can_cast": "light"}]}, "não pode citar um personagem"],
		[{"effects": [{"cast": "light"}]}, "só vale em uma resposta"],
		[{"locked": {"if": [{"light": "yes"}], "text": "Escuro."}}, "light"],
	]:
		var problems := _find_problems(func(files: Dictionary) -> void:
			files["maps/village.json"].entities[1].merge(case[0], true)
		)
		check(case[1] in "\n".join(problems), "%s: %s" % [case[0], problems])
	var unpaid := _find_problems(func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].options[0].effects = [
			{"start_quest": "rescue"}, {"cast": "light"}
		]
	)
	check("precisa exigir 'can_cast'" in "\n".join(unpaid), "conferida antes: %s" % [unpaid])


## Qualquer grupo termina a história, mesmo sem ninguém que conjure.
func test_main_quest_never_needs_magic() -> void:
	var make_magic := func(files: Dictionary) -> void:
		files["quests/rescue.json"].objectives[0].done_when = {
			"event": "flag_changed", "flag": "glowing"
		}
		files["maps/village.json"].entities[1].spells = [
			{"spell": "mage_hand", "effects": [{"set_flag": "glowing"}]}
		]
	check("só se conclui com magia" in "\n".join(_find_problems(make_magic)), "recusada")
	var offer_another := func(files: Dictionary) -> void:
		make_magic.call(files)
		files["maps/village.json"].entities[1].effects = [
			{"set_flag": "has_key"}, {"set_flag": "glowing"}
		]
	check(_find_problems(offer_another).is_empty(), "com outro caminho, aceita")


## Mago, clérigo e guerreiro de nível 1, já com as escolhas sugeridas.
func _begin(encounter := {}, change := Callable()) -> void:
	var campaign := CampaignFixture.load_changed(func(files: Dictionary) -> void:
		files["encounters/wolves.json"].merge(encounter, true)
		if change.is_valid():
			change.call(files)
	)
	check(campaign != null, "campanha de teste")
	if is_instance_valid(_story):
		_story.free()
	_story = Story.new()
	_story.campaign = campaign
	var classes: Array[String] = ["mage", "cleric", "warrior"]
	for player in classes.size():
		_story.heroes[player] = create_sheet_as(
			classes[player], "human", {"intelligence": 15, "wisdom": 15}
		)
	add_child(_story)
	_story.current_map = "village"
	for hero: Hero in _story.get_party().values():
		hero.grow_alone()
	_know(_MAGE, ["mage_hand", "light", "fire_bolt"], ["mage_armor", "magic_missile"])
	_know(_CLERIC, ["guidance"], ["cure_wounds", "shield_of_faith"])
	_events.clear()


func _know(player: int, cantrips: Array, spells: Array) -> void:
	var magic := _story.get_hero(player).magic
	magic.cantrips.assign(cantrips)
	if magic.has_book():
		magic.book.assign(spells)
	magic.prepared.assign(spells)


## Dá ao mago uma magia de outro nível e os espaços para ela.
func _teach(spell: String, level: int) -> void:
	var hero := _story.get_hero(_MAGE)
	hero.sheet.level = level * 2 - 1
	hero.magic.book.append(spell)
	hero.magic.prepared.append(spell)
	hero.magic.recover_all()


func _cast(player: int, spell: String, slot: int, target: int) -> String:
	return _story.magic.cast(player, spell, slot, target, _story.dice)


func _use(player: int, talent: String) -> String:
	return _story.magic.use_talent(player, talent, _story.dice)


func _enchant(object: String, player: int, spell: String, slot := 0) -> String:
	return _story.cast_on_object(object, player, spell, slot)


func _use_torch(player: int, target: int) -> String:
	var stacks := _story.get_hero(player).pack.get_stacks()
	for index in stacks.size():
		if stacks[index].item == "torch":
			return _story.goods.use(player, index, "torch", target, _story.dice)
	return "sem tochas"


func _find_problems(change: Callable) -> Array[String]:
	var files := CampaignFixture.create_files()
	change.call(files)
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	loader.load_from(CampaignFixture.DIRECTORY)
	return loader.problems


func _last(type: String) -> GameEvent:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).back()


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()


func _list_pages() -> Array:
	return _events.filter(
		func(event: GameEvent) -> bool: return event.type == GameEvent.READING_REQUESTED
	).map(func(event: GameEvent) -> Array: return event.data.pages)

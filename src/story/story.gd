class_name Story
extends Node
## Estado narrativo da partida: marcas, decisões, missões, testes, objetos dos mapas e diário do
## grupo.
##
## Nasce e termina com a aventura. Só muda por `apply`, por `use_object`, por `cast_on_object`, pelo
## fim de um teste ou por eventos que concluem objetivos, e publica cada mudança. O conteúdo vem
## sempre da campanha.

## Objetos que uma mão mágica abre ou aciona de longe.
const _HANDY: Array[String] = ["door", "chest", "lever"]
## Guarda que a aura de um objeto já foi sentida, no lugar de uma magia.
const _AURA := "aura"
## Recusa de uma magia lançada em um objeto que ela não afeta.
const NO_REACTION := "Não faria efeito nisso."

var campaign: Campaign:
	set(value):
		campaign = value
		ItemCatalog.open_campaign(value.items)
		goods.counts_weight = value.has_carry_limit
		clock.now = CampaignSchema.DEFAULT_START_HOUR * Clock.HOUR
		if value.clock != null:
			clock.now = value.clock.start * Clock.HOUR
## Ficha de cada personagem do grupo, pela vaga. É a desta partida: a gravada não muda.
var heroes: Dictionary[int, CharacterSheet] = {}
var dice := DiceRoller.new()
## O que o grupo carrega e a única porta para mexer nisso fora das lutas.
var goods := PartyGoods.new(get_party)
## Magias e talentos que o grupo usa fora das lutas.
var magic := PartyMagic.new(get_party)
var market := Market.new(self)
## Mapa da região: lugares conhecidos, estradas e viagens.
var atlas := Atlas.new(self)
## Para onde ir: o lugar dos objetivos e a saída que leva até eles.
var guide := QuestGuide.new(self)
## Missão que o grupo escolheu acompanhar, ou vazio para a principal mais recente.
var tracked_quest := ""
## As dicas de cada jogador.
var tutorial := Tutorial.new()
var clock := Clock.new()
var resting := Resting.new(self)
var soundscape := Soundscape.new(self)
## Uma das `Difficulty.ALL`. Decide quantos inimigos há em cada encontro.
var difficulty := Difficulty.ADVENTURE

## Mapa em que o grupo está. Vazio antes da primeira chegada.
var current_map := ""
## Clima da cena, entre os de `CampaignSchema.MOODS`. O do mapa vale até um efeito mudá-lo.
var mood := CampaignSchema.MOODS[0]
## Ambiente da cena: o do mapa, o do acampamento ou o da luta. Vazio antes do primeiro.
var setting := ""

var _flags: Dictionary[String, bool] = {}
## Escolha feita em cada decisão.
var _decisions: Dictionary[String, String] = {}
var _quests := QuestLog.new()
## Missões com `requires` que já foram anunciadas como disponíveis.
var _announced_quests: Dictionary[String, bool] = {}
## Objetivos que a conversa atual conclui ao terminar, como pares de missão e objetivo.
var _conversation_goals: Array[Array] = []
var _objects := ObjectLog.new()
## Tudo o que o grupo já recebeu, para nada ser entregue duas vezes.
var _rewards: Array[Dictionary] = []
var _journal: Array[String] = []
## NPCs com quem o grupo já conversou.
var _met: Dictionary[String, bool] = {}
## Narrações já contadas e regiões já alcançadas.
var _told: Dictionary[String, bool] = {}
## Narração que encerrou a campanha, ou vazio.
var _ending := ""
var _regions: Dictionary[String, bool] = {}
## Como acabou cada encontro que já aconteceu, entre os `CampaignSchema.ENCOUNTER_OUTCOMES`.
var _encounters: Dictionary[String, String] = {}
## Encontros vencidos em que algum inimigo largou as armas.
var _surrendered: Dictionary[String, bool] = {}
## Lugares e momentos em que o grupo já descansou.
var _rests: Dictionary[String, bool] = {}
## Dano de exploração que já foi aplicado.
var _hazards: Dictionary[String, bool] = {}
## Encontro pedido e ainda não resolvido, ou vazio. Só há um de cada vez.
var _current_encounter := ""
## Estado de cada personagem do grupo, criado quando alguém precisa dele.
var _heroes: Dictionary[int, Hero] = {}
var _checks := CheckLog.new(self)
## Testes pedidos que ainda não foram abertos.
var _requested_checks: Dictionary[String, bool] = {}
## Teste aberto, com o pedido que o provocou. Só há um de cada vez.
var _session: CheckSession
var _session_request: Dictionary = {}


func _ready() -> void:
	GameEvents.published.connect(_on_event_published)
	goods.changed.connect(_on_goods_changed)
	magic.changed.connect(_on_magic_changed)


## Todos os heróis do grupo, pela vaga.
func get_party() -> Dictionary[int, Hero]:
	var party: Dictionary[int, Hero] = {}
	for player in heroes:
		party[player] = get_hero(player)
	return party


## Estado do personagem da vaga nesta partida.
func get_hero(player: int) -> Hero:
	if not _heroes.has(player) or _heroes[player].sheet != heroes[player]:
		_heroes[player] = Hero.new(heroes[player])
	return _heroes[player]


func has_flag(flag: String) -> bool:
	return _flags.has(flag)


## Escolha feita na decisão, ou vazio se ela ainda não foi tomada.
func get_decision(decision: String) -> String:
	return _decisions.get(decision, "")


## Estado da missão, como uma das constantes de `QuestLog`. Bloqueada ou disponível é calculado das
## condições de `requires`, para nunca discordar da história.
func get_quest_state(quest_id: String) -> String:
	var state := _quests.get_state(quest_id)
	if state != QuestLog.INACTIVE:
		return state
	var is_available := is_met(campaign.find_quest(quest_id).requires)
	return QuestLog.AVAILABLE if is_available else QuestLog.LOCKED


## Capítulo mais adiantado que já tem uma missão em andamento ou encerrada.
func get_chapter() -> Dictionary:
	var current: Dictionary = campaign.chapters[0]
	for chapter: Dictionary in campaign.chapters:
		if chapter.quests.any(func(id: String) -> bool: return _quests.get_state(id) != QuestLog.INACTIVE):
			current = chapter
	return current


## Missões que já começaram, da mais antiga para a mais nova.
func get_started_quests() -> Array[String]:
	return _quests.get_started_ids()


## Objetivos da missão que o grupo pode cumprir agora.
func get_open_objectives(quest_id: String) -> Array[Dictionary]:
	return _quests.get_open_objectives(campaign.find_quest(quest_id))


func is_objective_done(quest_id: String, objective_id: String) -> bool:
	return _quests.is_objective_done(quest_id, objective_id)


## Passa a acompanhar a missão, se ela estiver em andamento.
func track_quest(quest_id: String) -> void:
	if get_quest_state(quest_id) == QuestLog.ACTIVE and tracked_quest != quest_id:
		tracked_quest = quest_id
		GameEvents.publish(GameEvent.QUEST_TRACKED, {"quest": quest_id})


## NPCs com quem o grupo já conversou, na ordem da campanha.
func get_met_npcs() -> Array[String]:
	var met: Array[String] = []
	for npc_id: String in campaign.npcs:
		if _met.has(npc_id):
			met.append(npc_id)
	return met


## Pistas e livros já examinados, na ordem dos mapas.
func get_discoveries() -> Array[String]:
	var found: Array[String] = []
	for object_id in campaign.get_object_ids():
		var object := campaign.find_object(object_id)
		if object.kind in ["clue", "book"]:
			if get_object_state(object_id) == CampaignSchema.OBJECT_STATES[object.kind][1]:
				found.append(object_id)
	return found


## Decisões tomadas, como pares de decisão e escolha, na ordem em que a campanha as lista.
func get_decisions() -> Dictionary[String, String]:
	return _decisions.duplicate()


## Quem os objetivos de conversa já concluídos mostram que o grupo conhece.
func _infer_met() -> Dictionary:
	var met := {}
	for quest_id: String in campaign.get_quest_ids():
		for objective: Dictionary in campaign.find_quest(quest_id).objectives:
			for kind: String in ["talk", "return"]:
				if objective.goal.has(kind) and _quests.is_objective_done(quest_id, objective.id):
					met[objective.goal[kind]] = true
	return met


## Anotações do diário, da mais antiga para a mais nova.
func get_journal() -> Array[String]:
	return _journal.duplicate()


## Recompensas recebidas, da mais antiga para a mais nova, como no evento `reward_granted`.
func get_rewards() -> Array[Dictionary]:
	return _rewards.duplicate()


## Verdadeiro se o grupo já recebeu o item, de qualquer recompensa.
func has_received(item_id: String) -> bool:
	return _rewards.any(func(reward: Dictionary) -> bool:
		return reward.items.any(func(item: Dictionary) -> bool: return item.id == item_id)
	)


## Um dos estados do tipo do objeto, em `CampaignSchema.OBJECT_STATES`.
func get_object_state(object_id: String) -> String:
	return _objects.get_state(campaign.find_object(object_id))


## Verdadeiro se a tranca impede o uso. `sheet` é o personagem de quem tenta: uma campanha pode
## deixar só um ladino abrir um baú. Um objeto já aberto não volta a trancar, a menos que leve
## a outro mapa: a passagem pode ser fechada pela história.
func is_object_locked(object_id: String, sheet: CharacterSheet = null) -> bool:
	var object := campaign.find_object(object_id)
	if object.locked == null or not is_met(object.locked["if"], sheet):
		return false
	if _has_passed(object.locked.check) or _objects.is_unlocked(object_id):
		return false
	var is_open: bool = get_object_state(object_id) == CampaignSchema.OBJECT_STATES[object.kind][1]
	return not is_open or _leads_away(object)


## Verdadeiro se usar o objeto ainda faz alguma coisa.
func can_use_object(object_id: String) -> bool:
	var object := campaign.find_object(object_id)
	match object.kind:
		"door" when object.to == null:
			return get_object_state(object_id) != "open"
		"lever":
			return _objects.get_next_state(object) != get_object_state(object_id)
	return true


func has_told(narration_id: String) -> bool:
	return _told.has(narration_id)


## Verdadeiro se alguém do grupo já passou pela região.
func has_reached(region_id: String) -> bool:
	return _regions.has(region_id)


## Resultado da última tentativa no teste, como uma das constantes de `CheckLog`.
func get_check_state(check_id: String) -> String:
	return _checks.get_state(check_id)


## Testes resolvidos, do mais antigo para o mais novo, como no evento `check_resolved`.
func get_check_history() -> Array[Dictionary]:
	return _checks.get_history()


## Verdadeiro se alguém pode tentar o teste agora. `player` é a vaga de quem o provocaria.
func can_attempt(check_id: String, player := CheckSession.NOBODY) -> bool:
	return not _checks.list_candidates(check_id, player).is_empty()


## Verdadeiro se o encontro está assim. `state` é um dos `CampaignSchema.ENCOUNTER_STATES`.
func is_encounter(encounter_id: String, state: String) -> bool:
	if state == "surrendered":
		return _surrendered.has(encounter_id)
	var outcome: String = _encounters.get(encounter_id, "pending")
	return outcome in ["won", "avoided"] if state == "over" else outcome == state


## Encontro em andamento, ou vazio.
func get_current_encounter() -> String:
	return _current_encounter


## Retrato da partida, só com dados simples.
func get_snapshot() -> Dictionary:
	var quests := {}
	for quest_id in campaign.get_quest_ids():
		var objectives := campaign.find_quest(quest_id).objectives
		quests[quest_id] = {
			"state": get_quest_state(quest_id),
			"open": get_open_objectives(quest_id).map(_get_id),
			"done": objectives.map(_get_id).filter(
				func(objective_id: String) -> bool: return is_objective_done(quest_id, objective_id)
			),
		}
	var objects := {}
	for object_id in campaign.get_object_ids():
		objects[object_id] = get_object_state(object_id)
	var checks := {}
	for check_id: String in campaign.checks:
		checks[check_id] = get_check_state(check_id)
	return {
		"campaign": campaign.id,
		"map": current_map,
		"mood": mood,
		"setting": setting,
		"time": {
			"day": clock.get_day(), "minute": clock.get_time_of_day(), "period": clock.get_period()
		},
		"flags": _flags.keys(),
		"decisions": _decisions.duplicate(),
		"quests": quests,
		"objects": objects,
		"checks": checks,
		"regions": _regions.keys(),
		"narrations": _told.keys(),
		"ending": _ending,
		"encounters": _encounters.duplicate(),
		"difficulty": difficulty,
		"soundscape": soundscape.describe(),
		"rewards": get_rewards(),
		"journal": get_journal(),
		"gold": goods.purse.copper / float(Purse.COPPER_PER_GOLD),
		"items": goods.count_all(),
		"heroes": heroes.keys().map(_describe_hero),
		"has_light": magic.has_light(),
		# O que impede cada descanso, sem contar o lugar, ou vazio.
		"rests": {
			Hero.SHORT_REST: resting.find_limit(Hero.SHORT_REST),
			Hero.LONG_REST: resting.find_limit(Hero.LONG_REST),
		},
	}


func _describe_hero(player: int) -> Dictionary:
	var hero := get_hero(player)
	return {
		"player": player, "name": hero.sheet.character_name, "race": hero.sheet.race.id,
		"class": hero.sheet.character_class.id, "level": hero.sheet.level,
		"hit_points": hero.vitality.hit_points, "max_hit_points": hero.vitality.max_hit_points,
		"slots": range(1, hero.magic.get_max_level() + 1).map(hero.magic.get_slots_left),
	}


## Tudo o que a partida já mudou, só com dados simples, para `restore` voltar a este momento.
func save() -> Dictionary:
	var saved_heroes := {}
	for player in heroes:
		saved_heroes[str(player)] = get_hero(player).to_dict()
	return {
		"campaign": campaign.id,
		"map": current_map,
		"mood": mood,
		"difficulty": difficulty,
		"clock": clock.to_dict(),
		"flags": _flags.duplicate(),
		"decisions": _decisions.duplicate(),
		"quests": _quests.to_dict(),
		"announced_quests": _announced_quests.duplicate(),
		"objects": _objects.to_dict(),
		"rewards": _rewards.duplicate(true),
		"journal": _journal.duplicate(),
		"met": _met.duplicate(),
		"tracked": tracked_quest,
		"told": _told.duplicate(),
		"ending": _ending,
		"regions": _regions.duplicate(),
		"encounters": _encounters.duplicate(),
		"surrendered": _surrendered.duplicate(),
		"rests": _rests.duplicate(),
		"hazards": _hazards.duplicate(),
		"resting": resting.to_dict(),
		"soundscape": soundscape.to_dict(),
		"checks": _checks.to_dict(),
		"goods": goods.to_dict(),
		"magic": magic.to_dict(),
		"market": market.to_dict(),
		"atlas": atlas.to_dict(),
		"tutorial": tutorial.to_dict(),
		"heroes": saved_heroes,
	}


## Retrato para gravar, que também serve depois de o jogo fechar. Ver `resume`.
func save_for_later() -> Dictionary:
	return save().merged({"rolls": dice.to_list()})


## Continua de um `save_for_later`, já conferido, em uma história que acabou de ser criada. Os heróis
## vêm do retrato.
func resume(saved: Dictionary) -> void:
	heroes.clear()
	_heroes.clear()
	for player: String in saved.heroes:
		heroes[int(player)] = CharacterSheet.from_dict(saved.heroes[player].sheet)
	restore(saved)
	dice.load_list(saved.rolls)


## Volta ao momento de um `save` da mesma partida. Quem mostra a história deve lê-la de novo.
func restore(saved: Dictionary) -> void:
	assert(saved.campaign == campaign.id, "O retrato é de outra campanha.")
	current_map = saved.map
	mood = saved.mood
	difficulty = saved.difficulty
	clock.load_dict(saved.clock)
	_flags.assign(saved.flags)
	_decisions.assign(saved.decisions)
	_quests.load_dict(saved.quests)
	_announced_quests.assign(saved.announced_quests)
	_objects.load_dict(saved.objects)
	_rewards.assign(saved.rewards.duplicate(true))
	_journal.assign(saved.journal)
	_told.assign(saved.told)
	# Um retrato de antes da jornada conhece quem o grupo procurou nas missões.
	var met: Dictionary = saved.get("met", {})
	_met.assign(met if not met.is_empty() else _infer_met())
	var tracked: Variant = saved.get("tracked", "")
	tracked_quest = tracked if tracked is String and campaign.find_quest(tracked) != null else ""
	_ending = saved.ending
	_regions.assign(saved.regions)
	_encounters.assign(saved.encounters)
	_surrendered.assign(saved.get("surrendered", {}))
	_rests.assign(saved.rests)
	_hazards.assign(saved.get("hazards", {}))
	resting.load_dict(saved.resting)
	soundscape.load_dict(saved.soundscape)
	_checks.load_dict(saved.checks)
	goods.load_dict(saved.goods)
	magic.load_dict(saved.magic)
	market.load_dict(saved.market)
	# Um retrato de antes do mapa da região conhece pelo menos o lugar onde o grupo está.
	atlas.load_dict(saved.get("atlas", {}))
	tutorial.load_dict(saved.get("tutorial", {}))
	atlas.note_map(current_map)
	for player: String in saved.heroes:
		get_hero(int(player)).load_dict(saved.heroes[player])
	_conversation_goals = []
	_requested_checks.clear()
	_current_encounter = ""


## Verdadeiro se todas as condições forem verdade. `sheet` é o personagem de quem age; sem
## ninguém agindo, condições sobre raça, classe, atributo ou proficiência são falsas, e as de valor
## passivo aceitam qualquer um do grupo.
func is_met(conditions: Array, sheet: CharacterSheet = null) -> bool:
	return conditions.all(_is_true.bind(sheet))


## Executa os efeitos, em ordem. `player` é a vaga de quem os provocou.
func apply(effects: Array, player := CheckSession.NOBODY) -> void:
	for effect: Dictionary in effects:
		_apply_effect(effect, player)


## O tempo passa. Uma nova parte do dia é anunciada.
func pass_time(minutes: int) -> void:
	var period := clock.get_period()
	clock.advance(minutes)
	if clock.get_period() != period:
		GameEvents.publish(GameEvent.PERIOD_CHANGED, {
			"period": clock.get_period(), "day": clock.get_day()
		})


## Muda o ambiente da cena. Vazio volta ao do mapa.
func change_setting(new_setting := "") -> void:
	var next: String = new_setting
	if next.is_empty():
		next = campaign.maps[current_map].setting
	if setting != next:
		var previous := setting
		setting = next
		GameEvents.publish(GameEvent.SETTING_CHANGED, {"from": previous, "to": next})


## Conta uma narração: pede que seja exibida, anota o que for para anotar e aplica os efeitos.
## Retorna `false`, sem fazer nada, se já foi contada ou se ainda não é a hora.
func tell(narration_id: String) -> bool:
	var narration: Dictionary = campaign.narrations[narration_id]
	if has_told(narration_id) and not narration.repeat:
		return false
	if not narration.after.all(has_told) or not is_met(narration["if"]):
		return false
	_told[narration_id] = true
	if not narration.text.is_empty():
		GameEvents.publish(GameEvent.NARRATION_REQUESTED, {
			"narration": narration_id, "title": narration.title, "text": narration.text,
			"wait": narration.wait, "voice": narration.voice,
		})
	if narration.record:
		_write_journal(narration.text)
	apply(narration.effects)
	if narration.closing != null and _ending.is_empty():
		_ending = narration_id
		GameEvents.publish(GameEvent.CAMPAIGN_ENDED, {
			"campaign": campaign.id, "narration": narration_id
		})
	return true


func get_ending() -> String:
	return _ending


## Narrações já contadas que têm texto, na ordem em que a campanha as escreveu.
func get_told() -> Array[String]:
	var told: Array[String] = []
	for narration_id: String in campaign.narrations:
		var narration: Dictionary = campaign.narrations[narration_id]
		if has_told(narration_id) and not narration.text.is_empty() and not narration.repeat:
			told.append(narration_id)
	return told


## Como a campanha terminou, só com dados simples: o que outra campanha precisaria para receber os
## mesmos heróis. As fichas gravadas no computador não mudam.
func get_chronicle() -> Dictionary:
	var quests := {}
	for quest_id in get_started_quests():
		quests[quest_id] = get_quest_state(quest_id)
	return {
		"campaign": campaign.id, "version": campaign.version, "ending": _ending,
		"day": clock.get_day(), "decisions": _decisions.duplicate(), "quests": quests,
		"heroes": heroes.values().map(func(sheet: CharacterSheet) -> Dictionary: return sheet.to_dict()),
	}


## Pede um encontro. Retorna `false` se ele já foi superado, se há outro em andamento ou se ainda
## não é a hora. Quem fugiu pode reencontrá-lo.
func request_encounter(encounter_id: String) -> bool:
	var encounter: Dictionary = campaign.encounters[encounter_id]
	if is_encounter(encounter_id, "over") or not _current_encounter.is_empty():
		return false
	if encounter.map != current_map or not is_met(encounter["if"]):
		return false
	_current_encounter = encounter_id
	GameEvents.publish(GameEvent.ENCOUNTER_REQUESTED, {
		"encounter": encounter_id, "map": encounter.map, "spot": encounter.spot
	})
	return true


## Encerra o encontro em andamento como `won` ou `fled` e aplica as consequências escritas na
## campanha. `has_surrender` diz que algum inimigo largou as armas.
func close_encounter(outcome: String, has_surrender := false) -> void:
	if not _current_encounter.is_empty():
		var encounter: Dictionary = campaign.encounters[_current_encounter]
		_current_encounter = ""
		if has_surrender and outcome == "won":
			_surrendered[encounter.id] = true
		_resolve_encounter(
			encounter, outcome, encounter.on_victory if outcome == "won" else encounter.on_retreat
		)


## O que o grupo ganha ao superar um encontro, com a dificuldade atual. A experiência dos inimigos é
## dividida por todos, e a da recompensa é inteira de cada um.
func get_encounter_reward(encounter_id: String) -> Dictionary:
	var encounter: Dictionary = campaign.encounters[encounter_id]
	var reward := {"text": "", "gold": 0, "experience": 0, "items": []}
	if encounter.reward != null:
		reward.merge(encounter.reward, true)
	@warning_ignore("integer_division")
	reward.experience += (
		EncounterPlan.get_experience(encounter, heroes.size(), difficulty) / maxi(heroes.size(), 1)
	)
	return reward


## Verdadeiro se alguém tem um nível esperando pelas escolhas.
func has_growth() -> bool:
	return get_party().values().any(func(hero: Hero) -> bool: return hero.get_next_level() > 0)


## O herói recebe o nível com as escolhas do plano. Retorna o que falta, ou vazio se ele cresceu.
func grow(player: int, plan: LevelPlan) -> String:
	var hero := get_hero(player)
	var problem := hero.grow(plan)
	if problem.is_empty():
		GameEvents.publish(GameEvent.LEVEL_GAINED, {
			"player": player, "name": hero.sheet.character_name, "level": plan.level
		})
	return problem


## Todos recebem os níveis que esperam, com as sugestões.
func grow_alone() -> void:
	for player in heroes:
		while get_hero(player).get_next_level() > 0:
			grow(player, get_hero(player).plan_level())


## Desiste do encontro em andamento sem resolvê-lo, como ao voltar para antes dele.
func cancel_encounter() -> void:
	_current_encounter = ""


## Pede um teste da campanha. `player` é a vaga de quem o provocou, e `object_id`, o objeto em jogo.
## Retorna `false`, sem fazer nada, se ninguém puder tentar agora ou se ele já foi pedido.
func request_check(
	check_id: String, player := CheckSession.NOBODY, object_id := ""
) -> bool:
	if _requested_checks.has(check_id) or not can_attempt(check_id, player):
		return false
	_requested_checks[check_id] = true
	GameEvents.publish(GameEvent.CHECK_REQUESTED, {
		"check": check_id, "object": object_id, "player": player
	})
	return true


## Abre um teste pedido em um evento `check_requested`. Retorna `null` se ele não puder mais ser
## feito ou se houver outro aberto.
func open_check(request: Dictionary) -> CheckSession:
	if not _requested_checks.has(request.check) or _session != null:
		return null
	_requested_checks.erase(request.check)
	_session = _checks.create_session(request.check, request.player)
	_session_request = request
	return _session


## Encerra o teste aberto e aplica as consequências escritas na campanha. Não faz nada enquanto
## faltar rolar.
func close_check() -> void:
	if _session == null or not _session.is_resolved():
		return
	var check: Dictionary = campaign.checks[_session_request.check]
	var object_id: String = _session_request.object
	var leader := _session.leader
	var entry := _checks.record(check.id, _session)
	_session = null
	GameEvents.publish(GameEvent.CHECK_RESOLVED, entry)
	apply(check.on_success if entry.passed else check.on_failure)
	# Quem abriu a tranca já usa o objeto.
	if entry.passed and _is_lock_check(object_id, check.id):
		var player: int = _session_request.player if leader == CheckSession.NOBODY else leader
		use_object(object_id, player, heroes[player])


## Um jogador usa um objeto. `player` é a posição da vaga dele, e `sheet`, a ficha.
##
## O conteúdo só é entregue no primeiro uso: se dois jogadores abrirem um baú juntos, o segundo
## já o encontra vazio.
func use_object(object_id: String, player: int, sheet: CharacterSheet) -> void:
	if not can_use_object(object_id):
		return
	var object := campaign.find_object(object_id)
	var use := {
		"object": object_id,
		"kind": object.kind,
		"map": campaign.get_object_map(object_id),
		"player": player,
	}
	_sense_aura(object, player)
	if is_object_locked(object_id, sheet):
		var lock_check: String = object.locked.check
		if not lock_check.is_empty() and request_check(lock_check, player, object_id):
			return
		GameEvents.publish(GameEvent.OBJECT_REFUSED, use)
		_request_reading(object, [object.locked.text], player)
		return

	var is_new := _objects.mark_used(object_id)
	var next_state := _objects.get_next_state(object)
	var has_changed := next_state != get_object_state(object_id)
	# O texto vem antes do resto, que pode provocar narrações sobre o que foi lido.
	_request_reading(object, _get_pages(object, is_new, has_changed), player)
	_change_object(object, next_state)
	GameEvents.publish(GameEvent.OBJECT_USED, use)
	if object.kind == "campfire" and not has_changed:
		GameEvents.publish(GameEvent.REST_REQUESTED, {"object": object_id, "player": player})
		_use_campfire(object, player)
	_apply_use(object, is_new and (has_changed or object.kind != "chest"))
	if not object.check.is_empty():
		request_check(object.check, player, object_id)
	if _leads_away(object):
		GameEvents.publish(GameEvent.EXIT_REQUESTED, {"object": object_id, "player": player})


## Um fogo aceso serve de acampamento ou dá um descanso só, conforme a campanha.
func _use_campfire(object: Dictionary, player: int) -> void:
	var camp_id := resting.find_camp(object.id)
	if not camp_id.is_empty():
		var problem := resting.find_place_problem(campaign.camps[camp_id])
		if problem.is_empty():
			GameEvents.publish(GameEvent.CAMP_REQUESTED, {"camp": camp_id, "player": player})
		else:
			_request_reading(object, [problem], player)
	elif not object.rest.is_empty():
		_rest(object.rest, object.id, object.meal)


## Explica por que a magia não serviria no objeto, ou retorna vazio. A distância é de quem mostra o
## mapa.
func find_object_cast_problem(
	object_id: String, player: int, spell_id: String, slot: int
) -> String:
	var spell := SpellCatalog.find(spell_id)
	if spell == null or SpellSchema.OBJECT not in spell.world:
		return "Não se conjura em um objeto."
	var problem := magic.find_cast_problem(player, spell, slot)
	if problem.is_empty() and _find_reaction(campaign.find_object(object_id), spell, player).is_empty():
		return NO_REACTION
	return problem


## Conjura uma magia em um objeto do mapa. O que acontece está escrito na campanha, e nenhuma magia
## passa por cima das condições dela. Retorna o motivo da recusa, ou vazio se aconteceu.
func cast_on_object(object_id: String, player: int, spell_id: String, slot: int) -> String:
	var problem := find_object_cast_problem(object_id, player, spell_id, slot)
	if not problem.is_empty():
		return problem
	var object := campaign.find_object(object_id)
	var spell := SpellCatalog.find(spell_id)
	var reaction := _find_reaction(object, spell, player)
	magic.pay(player, spell, slot)
	GameEvents.publish(GameEvent.SPELL_CAST, {
		"spell": spell_id, "player": player, "slot": slot, "object": object_id, "results": []
	})
	if reaction.has("spell"):
		_objects.mark_enchanted(object_id, spell_id)
	_request_reading(object, reaction.pages, player)
	if reaction.use:
		if is_object_locked(object_id, heroes[player]):
			_objects.unlock(object_id)
		use_object(object_id, player, heroes[player])
	apply(reaction.effects, player)
	return ""


## Como o objeto reage à magia agora, ou vazio se ela não fizer nada. A campanha pode escrever a
## reação; sem ela, vale o que a magia faz com qualquer objeto.
func _find_reaction(object: Dictionary, spell: Spell, player: int) -> Dictionary:
	if not _objects.is_enchanted(object.id, spell.id):
		for reaction: Dictionary in object.spells:
			if reaction.spell == spell.id and is_met(reaction["if"], heroes[player]):
				return reaction
	var is_locked := is_object_locked(object.id, heroes[player])
	var is_useful := false
	if spell.has_effect("hand"):
		is_useful = (
			object.kind in _HANDY and not is_locked and not _leads_away(object)
			and can_use_object(object.id)
		)
	elif spell.has_effect("open"):
		# Só o que um teste também abriria. Uma tranca da história continua fechada.
		is_useful = is_locked and not object.locked.check.is_empty()
	elif spell.get_effect("damage").get("type") == Damage.FIRE:
		is_useful = (
			object.kind == "campfire" and not is_locked and get_object_state(object.id) == "unlit"
		)
	return {"pages": [], "effects": [], "use": true} if is_useful else {}


## Quem sente magia percebe a do objeto antes de usá-lo.
func _sense_aura(object: Dictionary, player: int) -> void:
	if object.aura == null or not magic.is_sensing():
		return
	if _objects.mark_enchanted(object.id, _AURA):
		_request_reading(object, [object.aura.text], player)
		apply(object.aura.effects, player)


## Escola da magia do objeto, se alguém do grupo a estiver sentindo. Vazio, se não.
func get_aura(object_id: String) -> String:
	var object := campaign.find_object(object_id)
	return "" if object.aura == null or not magic.is_sensing() else object.aura.school


func _has_passed(check_id: String) -> bool:
	return not check_id.is_empty() and get_check_state(check_id) == CheckLog.PASSED


func _is_lock_check(object_id: String, check_id: String) -> bool:
	if object_id.is_empty():
		return false
	var object := campaign.find_object(object_id)
	return object.locked != null and object.locked.check == check_id


func _is_true(condition: Dictionary, sheet: CharacterSheet) -> bool:
	if condition.has("flag"):
		return has_flag(condition.flag) == condition["is"]
	if condition.has("decision"):
		return get_decision(condition.decision) == condition["is"]
	if condition.has("quest"):
		var state := get_quest_state(condition.quest)
		if condition["is"] == QuestLog.INACTIVE:
			return state in [QuestLog.LOCKED, QuestLog.AVAILABLE]
		return state == condition["is"]
	if condition.has("objective"):
		return is_objective_done(condition.of, condition.objective) == condition["is"]
	if condition.has("object"):
		return get_object_state(condition.object) == condition["is"]
	if condition.has("check"):
		return get_check_state(condition.check) == condition["is"]
	if condition.has("rested"):
		return _rests.has(condition.rested) == condition["is"]
	if condition.has("encounter"):
		return is_encounter(condition.encounter, condition["is"])
	if condition.has("item"):
		return (_count_item(condition.item, sheet) >= condition.count) == condition["is"]
	if condition.has("light"):
		return magic.has_light() == condition.light
	if condition.has("gold"):
		return goods.purse.copper >= condition.gold * Purse.COPPER_PER_GOLD
	if condition.has("time"):
		return (clock.get_period() == condition.time) == condition["is"]
	if condition.has("day"):
		return clock.get_day() >= condition.day
	if condition.has("passive"):
		return _has_passive_score(condition.passive, condition.min, sheet)
	if condition.has("any"):
		return condition.any.any(_is_true.bind(sheet))
	if condition.has("not"):
		return not _is_true(condition["not"], sheet)
	if sheet == null:
		return false
	if condition.has("race"):
		return sheet.race.id == condition.race
	if condition.has("class"):
		return sheet.character_class.id == condition["class"]
	if condition.has("can_cast"):
		var caster: Variant = heroes.find_key(sheet)
		return caster != null and magic.can_cast(caster, condition.can_cast)
	if condition.has("proficient"):
		return sheet.has_skill(condition.proficient) or sheet.has_tool(condition.proficient)
	return sheet.get_attribute(condition.attribute) >= condition.min


## Com alguém agindo, só conta o que ele leva e o que é do grupo.
func _count_item(item_id: String, sheet: CharacterSheet) -> int:
	var actor: Variant = heroes.find_key(sheet)
	if actor == null:
		return goods.count(item_id)
	return get_hero(actor).count_item(item_id) + goods.get_bag(PartyGoods.GROUP).count(item_id)


## Sem ninguém agindo, basta que um do grupo alcance o valor.
func _has_passive_score(skill: String, minimum: int, sheet: CharacterSheet) -> bool:
	var sheets: Array = heroes.values() if sheet == null else [sheet]
	return sheets.any(func(hero: CharacterSheet) -> bool:
		return D20Test.for_skill(hero, skill).get_passive_score() >= minimum
	)


func _apply_effect(effect: Dictionary, player: int) -> void:
	if effect.has("set_flag"):
		_change_flag(effect.set_flag, true)
	elif effect.has("clear_flag"):
		_change_flag(effect.clear_flag, false)
	elif effect.has("decide"):
		# Uma decisão tomada não volta atrás, mesmo que dois jogadores respondam juntos.
		if not _decisions.has(effect.decide):
			_decisions[effect.decide] = effect["as"]
			GameEvents.publish(GameEvent.DECISION_MADE, {
				"decision": effect.decide, "choice": effect["as"]
			})
	elif effect.has("start_quest"):
		_start_quest(effect.start_quest)
	elif effect.has("fail_quest"):
		_fail_quest(campaign.find_quest(effect.fail_quest))
	elif effect.has("complete_objective"):
		_complete_objective(campaign.find_quest(effect.of), effect.complete_objective)
	elif effect.has("reveal_objective"):
		if _quests.reveal_objective(effect.of, effect.reveal_objective):
			GameEvents.publish(GameEvent.OBJECTIVE_REVEALED, {
				"quest": effect.of, "objective": effect.reveal_objective
			})
	elif effect.has("reward"):
		# Uma conversa pode se repetir; a recompensa, não.
		if not _rewards.any(func(reward: Dictionary) -> bool: return reward.source == effect.id):
			_grant(effect.id, effect.reward)
	elif effect.has("set_object"):
		_change_object(campaign.find_object(effect.set_object), effect.to)
	elif effect.has("journal"):
		_write_journal(effect.journal)
	elif effect.has("narrate"):
		GameEvents.publish(GameEvent.NARRATION_REQUESTED, {
			"narration": "", "title": effect.title, "text": effect.narrate, "wait": effect.wait,
			"voice": effect.voice,
		})
	elif effect.has("mood"):
		_change_mood(effect.mood)
	elif effect.has("music"):
		soundscape.request("music", effect.music, effect.transition)
	elif effect.has("ambience"):
		soundscape.request("ambience", effect.ambience, effect.transition)
	elif effect.has("sound"):
		GameEvents.publish(GameEvent.SOUND_REQUESTED, {"sound": effect.sound})
	elif effect.has("travel"):
		GameEvents.publish(GameEvent.TRAVEL_REQUESTED, effect.travel)
	elif effect.has("check"):
		request_check(effect.check)
	elif effect.has("damage"):
		_hurt_party(effect)
	elif effect.has("start_encounter"):
		request_encounter(effect.start_encounter)
	elif effect.has("avoid_encounter"):
		_avoid_encounter(campaign.encounters[effect.avoid_encounter])
	elif effect.has("rest"):
		_rest(effect.rest, effect.id, effect.meal)
	elif effect.has("open_shop"):
		GameEvents.publish(GameEvent.SHOP_REQUESTED, {
			"shop": effect.open_shop, "player": player
		})
	elif effect.has("restock"):
		market.restock(effect.restock)
	elif effect.has("open_inn"):
		GameEvents.publish(GameEvent.INN_REQUESTED, {"inn": effect.open_inn, "player": player})
	elif effect.has("allow_rest"):
		resting.allow(effect.allow_rest)
	elif effect.has("take_item"):
		goods.remove(effect.take_item, effect.count)
	elif effect.has("pay"):
		goods.purse.pay(effect.pay * Purse.COPPER_PER_GOLD)
	elif effect.has("cast"):
		magic.spend(player, effect["cast"])


## Sem turnos de combate, o perigo da exploração deixa quem está de pé com ao menos 1 PV.
func _hurt_party(effect: Dictionary) -> void:
	if _hazards.has(effect.id):
		return
	_hazards[effect.id] = true
	var target_damage := Damage.new(effect.damage, effect.type)
	var results: Array[Dictionary] = []
	for player in heroes:
		var hero := get_hero(player)
		if hero.vitality.hit_points <= 0:
			continue
		var amount := hero.vitality.take([target_damage], true)
		if amount > 0:
			results.append({"player": player, "amount": amount})
	GameEvents.publish(GameEvent.PARTY_DAMAGED, {"source": effect.id, "results": results})


## O grupo descansa, se ainda não tiver descansado aqui. Nada se recupera sem a campanha autorizar, e
## um descanso de que ninguém precisa fica para depois. Em um descanso longo sem `has_meal`, cada um
## come do que o grupo tiver.
func _rest(kind: String, source: String, has_meal: bool) -> void:
	if _rests.has(source):
		return
	var healed: Array = []
	var is_needed := get_party().values().any(
		func(hero: Hero) -> bool: return hero.needs_rest(kind)
	)
	for player in heroes if is_needed else {}:
		var hero := get_hero(player)
		if not hero.needs_rest(kind):
			hero.wait_rest(kind)
			continue
		_rests[source] = true
		var rest := {
			"name": hero.sheet.character_name, "player": player, "amount": 0, "food": "",
			"has_power": hero.is_drained(kind),
		}
		if kind == Hero.LONG_REST:
			if not has_meal:
				rest.food = goods.eat(player)
			rest.amount = hero.take_long_rest(has_meal or not rest.food.is_empty())
		else:
			rest.amount = hero.take_short_rest(dice, "rest/%s" % source, player)
		healed.append(rest)
	magic.settle()
	if _rests.has(source):
		pass_time(resting.get_duration(kind))
		if kind == Hero.LONG_REST:
			resting.note_long_rest()
	GameEvents.publish(GameEvent.HEROES_RESTED, {"kind": kind, "source": source, "healed": healed})


## O grupo já descansou nesse lugar ou momento. Vale para a condição `rested`.
func mark_rest(source: String) -> void:
	_rests[source] = true


func _avoid_encounter(encounter: Dictionary) -> void:
	if encounter.id != _current_encounter and not is_encounter(encounter.id, "over"):
		_resolve_encounter(encounter, "avoided", encounter.on_avoid)


## Superar um encontro sem lutar vale a mesma recompensa.
func _resolve_encounter(encounter: Dictionary, outcome: String, effects: Array) -> void:
	_encounters[encounter.id] = outcome
	GameEvents.publish(GameEvent.ENCOUNTER_RESOLVED, {
		"encounter": encounter.id, "outcome": outcome
	})
	if is_encounter(encounter.id, "over"):
		_grant(encounter.id, get_encounter_reward(encounter.id))
	apply(effects)


func _write_journal(text: String) -> void:
	_journal.append(text)
	GameEvents.publish(GameEvent.JOURNAL_ENTRY_ADDED, {"text": text})


func _change_mood(new_mood: String) -> void:
	if mood != new_mood:
		mood = new_mood
		GameEvents.publish(GameEvent.MOOD_CHANGED, {"mood": mood})


func _change_flag(flag: String, value: bool) -> void:
	if has_flag(flag) == value:
		return
	if value:
		_flags[flag] = true
	else:
		_flags.erase(flag)
	GameEvents.publish(GameEvent.FLAG_CHANGED, {"flag": flag, "value": value})


func _leads_away(object: Dictionary) -> bool:
	return object.get("to") != null


## Retorna `false` se o objeto já estava no estado.
func _change_object(object: Dictionary, state: String) -> bool:
	if not _objects.set_state(object, state):
		return false
	GameEvents.publish(GameEvent.OBJECT_STATE_CHANGED, {
		"object": object.id, "state": state, "map": campaign.get_object_map(object.id)
	})
	return true


## O que se lê ao usar um objeto.
func _get_pages(object: Dictionary, is_new: bool, has_changed: bool) -> Array:
	match object.kind:
		"chest":
			return object.pages if is_new and has_changed else [object.empty_text]
		"campfire":
			if has_changed:
				return object.pages
			return [object.rest_text] if resting.find_camp(object.id).is_empty() else []
		"door", "exit", "lever":
			return object.pages if has_changed else []
	return object.pages


func _request_reading(object: Dictionary, pages: Array, player: int) -> void:
	if not pages.is_empty():
		GameEvents.publish(GameEvent.READING_REQUESTED, {
			"title": object.name, "pages": pages, "kind": object.kind, "player": player
		})


## Efeitos do uso, só na primeira vez. Uma alavanca que volta atrás age a cada movimento.
func _apply_use(object: Dictionary, is_first: bool) -> void:
	if object.kind == "lever" and not object.effects_off.is_empty():
		apply(object.effects if get_object_state(object.id) == "on" else object.effects_off)
	elif is_first:
		if object.kind == "chest" and object.loot != null:
			_grant(object.id, object.loot)
		apply(object.effects)


func _grant(source: String, reward: Dictionary) -> void:
	var granted := reward.merged({"source": source})
	_rewards.append(granted)
	goods.receive(granted)
	for player in heroes:
		heroes[player].experience += reward.experience
	GameEvents.publish(GameEvent.REWARD_GRANTED, granted)
	_request_growth()


func _request_growth() -> void:
	if has_growth():
		GameEvents.publish(GameEvent.GROWTH_REQUESTED)


func _on_magic_changed(fact: Dictionary) -> void:
	if fact.what == "talent":
		GameEvents.publish(GameEvent.TALENT_USED, {
			"talent": fact.talent, "player": fact.player, "results": fact.results
		})
	elif fact.what == "cast":
		GameEvents.publish(GameEvent.SPELL_CAST, {
			"spell": fact.spell, "player": fact.player, "slot": fact.slot, "object": "",
			"results": fact.results,
		})


## O que muda de mãos também é um fato da história.
func _on_goods_changed(fact: Dictionary) -> void:
	match fact.what:
		"given":
			GameEvents.publish(GameEvent.ITEM_GIVEN, {
				"item": fact.item, "count": fact.count, "player": fact.player, "to": fact.to
			})
		"used":
			GameEvents.publish(GameEvent.ITEM_USED, {
				"item": fact.item, "player": fact.player, "to": fact.to, "results": fact.results
			})
		"discarded":
			GameEvents.publish(GameEvent.ITEM_DISCARDED, {
				"item": fact.item, "count": fact.count, "player": fact.player
			})
		"equipped":
			GameEvents.publish(GameEvent.EQUIPMENT_CHANGED, {
				"item": fact.item, "player": fact.player
			})


func _end_spells(moment: SpellLife.Moment) -> void:
	for hero: Hero in get_party().values():
		hero.end_spells(moment)
	magic.settle()


## Uma missão bloqueada não começa.
func _start_quest(quest_id: String) -> void:
	if get_quest_state(quest_id) == QuestLog.AVAILABLE and _quests.start(quest_id):
		GameEvents.publish(GameEvent.QUEST_STARTED, {"quest": quest_id})


func _fail_quest(quest: Quest) -> void:
	if _quests.fail(quest.id):
		GameEvents.publish(GameEvent.QUEST_FAILED, {"quest": quest.id})
		apply(quest.on_fail)


func _complete_objective(quest: Quest, objective_id: String) -> void:
	_complete_objectives([[quest.id, objective_id]])


## Conclui os objetivos, em pares de missão e objetivo, e só depois as missões: um acontecimento que
## cumpre o último obrigatório e um opcional vale para os dois.
func _complete_objectives(pairs: Array[Array]) -> void:
	var advanced: Array[Quest] = []
	for pair in pairs:
		var quest := campaign.find_quest(pair[0])
		if not _quests.complete_objective(quest, pair[1]):
			continue
		GameEvents.publish(GameEvent.OBJECTIVE_COMPLETED, {
			"quest": quest.id, "objective": pair[1]
		})
		apply(quest.find_objective(pair[1]).effects)
		advanced.append(quest)
	for quest in advanced:
		if not _quests.complete(quest):
			continue
		GameEvents.publish(GameEvent.QUEST_COMPLETED, {"quest": quest.id})
		if quest.reward != null:
			_grant(quest.id, quest.reward)
		apply(quest.on_complete)


## Todo fato pode concluir objetivos e liberar missões.
func _on_event_published(event: GameEvent) -> void:
	if event.is_request():
		return
	match event.type:
		GameEvent.ADVENTURE_STARTED:
			goods.purse.add(campaign.gold * heroes.size() * Purse.COPPER_PER_GOLD)
			_request_growth()
		GameEvent.CHECK_RESOLVED:
			# Um bônus que valia para um só teste pode ter acabado.
			magic.settle()
		GameEvent.MAP_ENTERED:
			_end_spells(SpellLife.Moment.MAP_CHANGE)
			current_map = event.data.map
			atlas.note_map(current_map)
			soundscape.clear_requests()
			_change_mood(campaign.maps[current_map].mood)
			change_setting()
		GameEvent.ADVENTURE_RESUMED, GameEvent.BATTLE_ENDED:
			change_setting()
		GameEvent.BATTLE_STARTED:
			change_setting(CampaignSchema.BATTLE_SETTING)
		GameEvent.REGION_ENTERED:
			_regions[event.data.region] = true
	_update_conversation_goals(event)
	# A lista é feita antes, para um só evento não concluir também o objetivo seguinte.
	_complete_objectives(_find_objectives(func(objective: Dictionary) -> bool:
		return event.matches(objective.done_when) or QuestGoal.is_reached(objective, self)
	))
	_announce_available_quests()
	soundscape.refresh()


## Pares de missão e objetivo, entre os que estão abertos, aceitos por `is_wanted`.
func _find_objectives(is_wanted: Callable) -> Array[Array]:
	var pairs: Array[Array] = []
	for quest_id in _quests.get_active_ids():
		for objective in get_open_objectives(quest_id):
			if is_wanted.call(objective):
				pairs.append([quest_id, objective.id])
	return pairs


func _get_id(element: Dictionary) -> String:
	return element.id


## Só conta a conversa que começou depois de o objetivo aparecer. Ele é concluído no fim dela, para
## a notificação não cobrir a conversa.
func _update_conversation_goals(event: GameEvent) -> void:
	if event.type == GameEvent.DIALOGUE_STARTED:
		_met[event.data.npc] = true
		_conversation_goals = _find_objectives(QuestGoal.is_about_talking.bind(event.data.npc))
	elif event.type == GameEvent.DIALOGUE_ENDED:
		var pairs := _conversation_goals
		_conversation_goals = []
		_complete_objectives(pairs)


func _announce_available_quests() -> void:
	for quest_id in campaign.get_quest_ids():
		if _announced_quests.has(quest_id) or campaign.find_quest(quest_id).requires.is_empty():
			continue
		if get_quest_state(quest_id) == QuestLog.AVAILABLE:
			_announced_quests[quest_id] = true
			GameEvents.publish(GameEvent.QUEST_AVAILABLE, {"quest": quest_id})

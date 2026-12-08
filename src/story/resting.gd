class_name Resting
extends RefCounted
## Onde e quando o grupo descansa: acampamentos, hospedagens, limites e noites agitadas.
##
## As regras estão em `docs/REST_DESIGN.md`. Pagar, comer e recuperar acontecem juntos, depois que
## todos aceitam, ou não acontecem.

const _SHORT_TIME := Clock.HOUR
const _LONG_TIME := 8 * Clock.HOUR
## Quanto o grupo fica acordado entre duas noites, no mínimo.
const _AWAKE_TIME := 12 * Clock.HOUR
## Limites dos descontos e aumentos somados, em porcentagem.
const _PRICE_LIMITS: Array[int] = [-100, 100]

## Descanso aberto, ou `null`.
var session: RestSession:
	get:
		return _session

var _story: Story
var _session: RestSession
## Acampamento ou hospedagem em que o grupo está, como na campanha, ou vazio.
var _place: Dictionary = {}
## Minuto em que acabou o último descanso longo, ou -1.
var _last_long := -1
## Descansos curtos desde o último longo.
var _short_count := 0
## Descanso a mais que o mestre liberou, ou vazio, e o dia em que ele fez isso.
var _allowance := ""
var _allowance_day := 0
## Noites que já aconteceram e conversas que já foram ouvidas, como `lugar/nome`.
var _nights: Dictionary[String, bool] = {}
var _talks: Dictionary[String, bool] = {}
## Entre todos aceitarem e a noite passar, o mestre pode pedir um dos acontecimentos dela.
var _is_night_open := false
var _asked_night := ""


func _init(story: Story) -> void:
	_story = story


## Acampamento em volta da fogueira, ou vazio.
func find_camp(object_id: String) -> String:
	for camp_id: String in _story.campaign.camps:
		if _story.campaign.camps[camp_id].object == object_id:
			return camp_id
	return ""


## Explica por que o lugar recusa o grupo agora, ou retorna vazio.
func find_place_problem(place: Dictionary) -> String:
	if not _story.get_current_encounter().is_empty():
		return "Não dá para descansar com inimigos por perto."
	return "" if _story.is_met(place["if"]) else str(place.closed_text)


## O grupo monta o acampamento. Retorna o que impediu, ou vazio.
func enter_camp(camp_id: String) -> String:
	var problem := _enter(_story.campaign.camps[camp_id])
	if problem.is_empty():
		_story.change_setting(CampaignSchema.CAMP_SETTING)
		GameEvents.publish(GameEvent.CAMP_STARTED, {"camp": camp_id})
	return problem


func enter_inn(inn_id: String) -> String:
	return _enter(_story.campaign.inns[inn_id])


func _enter(place: Dictionary) -> String:
	if not _place.is_empty():
		return "O grupo já está descansando."
	var problem := find_place_problem(place)
	if problem.is_empty():
		_place = place
	return problem


## O grupo segue viagem.
func leave() -> void:
	var camp_id: String = _place.get("id", "") if is_camping() else ""
	_place = {}
	_session = null
	if not camp_id.is_empty():
		_story.change_setting()
		GameEvents.publish(GameEvent.CAMP_ENDED, {"camp": camp_id})


## Lugar em que o grupo está, como na campanha, ou vazio.
func get_place() -> Dictionary:
	return _place


func is_camping() -> bool:
	return _place.has("object")


func is_at_inn() -> bool:
	return _place.has("price")


## Quanto tempo o descanso leva.
func get_duration(kind: String) -> int:
	if kind == Hero.SHORT_REST:
		return _SHORT_TIME
	return _get_long_end(_story.clock.now) - _story.clock.now


## São 8 horas de sono. Quem não acordaria de manhã dorme até o amanhecer seguinte.
func _get_long_end(start: int) -> int:
	var end := start + _LONG_TIME
	if Clock.get_period_at(end) == Clock.MORNING:
		return end
	var dawn := end - end % Clock.DAY + Clock.DAWN
	return dawn if dawn > end else dawn + Clock.DAY


## Descansos curtos que ainda cabem antes do próximo longo.
func get_short_rests_left() -> int:
	return maxi(_story.campaign.short_rests - _short_count, 0)


## Minuto em que o grupo pode começar o próximo descanso longo. É agora, se já puder.
func get_next_long() -> int:
	var start := _story.clock.now
	if _last_long < 0:
		return start
	start = maxi(start, _last_long + _AWAKE_TIME)
	while _get_long_end(start) < _last_long + Clock.DAY:
		start += 1
	return start


## Explica por que o grupo não pode fazer esse descanso agora, sem contar o lugar, ou retorna vazio.
func find_limit(kind: String) -> String:
	if not _story.get_current_encounter().is_empty():
		return "Não dá para descansar com inimigos por perto."
	var party: Array[Hero] = _story.get_party().values()
	if kind == Hero.SHORT_REST:
		if not party.any(func(hero: Hero) -> bool: return hero.needs_rest(kind)):
			return "Ninguém precisa de um descanso curto agora."
		if get_short_rests_left() == 0 and _allowance != kind:
			return "O grupo já parou o bastante. Agora, só uma noite de sono."
		return ""
	for hero in party:
		if hero.vitality.hit_points < 1:
			return "%s precisa de ao menos 1 ponto de vida para dormir." % hero.sheet.character_name
	if get_next_long() > _story.clock.now and _allowance != kind:
		var hours := ceili((get_next_long() - _story.clock.now) / float(Clock.HOUR))
		return "O grupo já dormiu há pouco. Dá para dormir de novo daqui a %s." % (
			"1 hora" if hours == 1 else "%d horas" % hours
		)
	return ""


## Explica por que o grupo não pode fazer esse descanso agora, neste lugar, ou retorna vazio.
func find_problem(kind: String) -> String:
	if _place.is_empty():
		return "Aqui não é lugar de descansar."
	var problem := find_place_problem(_place)
	if not problem.is_empty():
		return problem
	if kind not in _place.rests:
		return "Aqui não dá para %s." % ("dormir" if kind == Hero.LONG_REST else "parar um pouco")
	problem = find_limit(kind)
	if not problem.is_empty() or kind == Hero.SHORT_REST:
		return problem
	if is_camping() and not _place.meal and _story.goods.count_food() < _story.heroes.size():
		return "Falta comida: cada pessoa come uma refeição por noite."
	if is_at_inn() and get_cost() > _story.goods.purse.copper:
		return "Falta ouro: a noite custa %s." % Purse.describe(get_cost())
	return ""


## Preço de uma pessoa na hospedagem em que o grupo está, em peças de cobre.
func get_price() -> int:
	if not is_at_inn() or is_free():
		return 0
	var percent := 0
	for rule in list_price_rules():
		percent += rule.percent
	percent = clampi(percent, _PRICE_LIMITS[0], _PRICE_LIMITS[1])
	return ceili(_place.price * (100 + percent) / 100.0)


## Preço da noite para o grupo inteiro.
func get_cost() -> int:
	return get_price() * _story.heroes.size()


func is_free() -> bool:
	return not _place.get("free_if", []).is_empty() and _story.is_met(_place.free_if)


## Regras de preço que valem agora, com `text` e `percent`.
func list_price_rules() -> Array:
	return _place.get("prices", []).filter(
		func(rule: Dictionary) -> bool: return _story.is_met(rule["if"])
	)


## Abre um descanso neste lugar. `present` são as vagas de quem veio jogar. Retorna `null` se ele não
## puder acontecer.
func open(kind: String, present: Array[int]) -> RestSession:
	if _session != null or not find_problem(kind).is_empty():
		return null
	var begin := _begin_long if kind == Hero.LONG_REST else _begin_short
	_session = RestSession.new(
		kind, "rest/%s/%d" % [_place.id, _story.clock.now], _story.get_party(), present,
		_story.dice, begin, _finish_short
	)
	return _session


## Encerra o descanso aberto. Antes de todos aceitarem, é uma desistência, e nada acontece. Retorna
## `false` se ele ainda não puder fechar.
func close() -> bool:
	if _session != null and _session.step == RestSession.Step.RECOVER:
		return false
	_session = null
	return true


func _begin_short(opened: RestSession) -> String:
	var problem := find_problem(Hero.SHORT_REST)
	if problem.is_empty():
		_announce(Hero.SHORT_REST)
		opened.start_recovery()
	return problem


func _finish_short(closed: RestSession) -> void:
	if _allowance == Hero.SHORT_REST and get_short_rests_left() == 0:
		_allowance = ""
	else:
		_short_count += 1
	_settle(closed, _SHORT_TIME)


## Um acontecimento pode acordar o grupo no meio da noite. Se não, todos pagam, comem e dormem.
func _begin_long(opened: RestSession) -> String:
	var problem := find_problem(Hero.LONG_REST)
	if not problem.is_empty():
		return problem
	var duration := get_duration(Hero.LONG_REST)
	_is_night_open = true
	_asked_night = ""
	_announce(Hero.LONG_REST)
	var night := _choose_night()
	_is_night_open = false
	if not night.is_empty():
		_nights[_get_key(night)] = true
		GameEvents.publish(GameEvent.NIGHT_DISTURBED, {
			"source": _place.id, "night": night.id, "interrupts": night.interrupts
		})
	if night.get("interrupts", false):
		# No meio das horas de sono, e não do tempo até elas.
		@warning_ignore("integer_division")
		_story.pass_time(duration - _LONG_TIME / 2)
	else:
		_sleep(opened, duration)
	opened.end_night(night)
	_story.apply(night.get("effects", []))
	return ""


func _sleep(opened: RestSession, duration: int) -> void:
	_story.goods.purse.pay(get_cost())
	for player in _story.heroes:
		var hero := _story.get_hero(player)
		var has_power := hero.is_drained(Hero.LONG_REST)
		var food := "" if _place.meal else _story.goods.eat(player)
		var amount := hero.take_long_rest(_place.meal or not food.is_empty())
		opened.add_result(player, amount, food, has_power)
	if get_next_long() > _story.clock.now:
		_allowance = ""
	_last_long = _story.clock.now + duration
	_short_count = 0
	_settle(opened, duration)


func _settle(done: RestSession, duration: int) -> void:
	_story.mark_rest(_place.id)
	_story.magic.settle()
	_story.pass_time(duration)
	GameEvents.publish(GameEvent.HEROES_RESTED, {
		"kind": done.kind, "source": _place.id, "healed": done.results
	})


func _announce(kind: String) -> void:
	GameEvents.publish(GameEvent.REST_STARTED, {"kind": kind, "source": _place.id})


## Uma noite de sono fora de um acampamento ou de uma hospedagem, escrita na história, também conta.
func note_long_rest() -> void:
	_last_long = _story.clock.now
	_short_count = 0


## O que o mestre pediu ou o primeiro que puder acontecer. Vazio, se a noite for tranquila.
func _choose_night() -> Dictionary:
	for night: Dictionary in _place.nights:
		if night.id == _asked_night:
			return night
	for night: Dictionary in _place.nights:
		if not night.asked and _can_happen(night):
			return night
	return {}


## O que o mestre pode pedir para a noite que está começando: primeiro o que aconteceria de qualquer
## jeito, depois o que só acontece a pedido. Vazio, fora dessa hora.
func list_nights() -> Array[String]:
	var nights: Array[String] = []
	if not _is_night_open:
		return nights
	for is_asked: bool in [false, true]:
		for night: Dictionary in _place.nights:
			if night.asked == is_asked and _can_happen(night):
				nights.append(night.id)
	return nights


func _can_happen(night: Dictionary) -> bool:
	return not _nights.has(_get_key(night)) and _story.is_met(night["if"])


## O mestre escolhe o que acontece nesta noite, entre o que a campanha escreveu para o lugar. Retorna
## `false` se não houver uma noite começando ou se isso não puder acontecer.
func ask_night(night_id: String) -> bool:
	if not _is_night_open or not _asked_night.is_empty():
		return false
	for night: Dictionary in _place.nights:
		if night.id == night_id and _can_happen(night):
			_asked_night = night_id
			return true
	return false


## O mestre lembra o grupo cansado de que dá para descansar neste mapa. Retorna `false`, sem dizer nada,
## se ninguém precisar ou se não houver onde.
func advise() -> bool:
	var kind := Hero.LONG_REST if find_limit(Hero.LONG_REST).is_empty() else Hero.SHORT_REST
	if not _place.is_empty() or not find_limit(kind).is_empty() or not _is_party_tired():
		return false
	for camp: Dictionary in _story.campaign.camps.values():
		if (
			_story.campaign.get_object_map(camp.object) == _story.current_map
			and find_place_problem(camp).is_empty() and kind in camp.rests
		):
			GameEvents.publish(GameEvent.REST_ADVISED, {"name": camp.name, "kind": kind})
			return true
	return false


## Alguém perdeu metade da vida ou todos os espaços de magia.
func _is_party_tired() -> bool:
	return _story.get_party().values().any(func(hero: Hero) -> bool:
		var levels := range(1, hero.magic.get_max_level() + 1)
		return hero.vitality.hit_points * 2 <= hero.vitality.max_hit_points or (
			not levels.is_empty()
			and levels.all(func(level: int) -> bool: return hero.magic.get_slots_left(level) == 0)
		)
	)


## O mestre libera um descanso além dos limites, no máximo um por dia. O lugar, a comida e o preço
## continuam valendo.
func allow(kind: String) -> bool:
	if kind not in Hero.RESTS or _allowance_day == _story.clock.get_day():
		return false
	_allowance = kind
	_allowance_day = _story.clock.get_day()
	return true


## Conversas que dá para ter aqui agora, com `id`, `name` e `is_new`.
func list_talks() -> Array[Dictionary]:
	var talks: Array[Dictionary] = []
	for talk: Dictionary in _place.get("talks", []):
		if _find_speaker(talk) != null:
			talks.append({
				"id": talk.id, "name": talk.name, "is_new": not _talks.has(_get_key(talk))
			})
	return talks


## O grupo conversa. Os efeitos só acontecem na primeira vez.
func hear(talk_id: String, player: int) -> void:
	for talk: Dictionary in _place.get("talks", []):
		var speaker := _find_speaker(talk)
		if talk.id != talk_id or speaker == null:
			continue
		GameEvents.publish(GameEvent.READING_REQUESTED, {
			"title": talk.name, "kind": "talk", "player": player,
			"pages": talk.pages.map(func(page: String) -> String:
				return page.replace("{hero}", speaker.character_name)),
		})
		if not _talks.has(_get_key(talk)):
			_talks[_get_key(talk)] = true
			_story.apply(talk.effects)


## Quem do grupo puxa a conversa: o primeiro que cumpre as condições, ou `null`.
func _find_speaker(talk: Dictionary) -> CharacterSheet:
	for sheet: CharacterSheet in _story.heroes.values():
		if _story.is_met(talk["if"], sheet):
			return sheet
	return null


## Espera até a próxima parte do dia, sem recuperar nada. Retorna o que impediu, ou vazio.
func wait() -> String:
	if _place.is_empty() or _session != null:
		return "Aqui não é lugar de esperar."
	for hero: Hero in _story.get_party().values():
		hero.wait_rest(Hero.SHORT_REST)
	_story.magic.settle()
	_story.pass_time(_story.clock.get_minutes_to_next())
	return ""


func _get_key(part: Dictionary) -> String:
	return "%s/%s" % [_place.id, part.id]


func to_dict() -> Dictionary:
	return {
		"last_long": _last_long, "short_count": _short_count, "allowance": _allowance,
		"allowance_day": _allowance_day, "nights": _nights.duplicate(), "talks": _talks.duplicate(),
	}


## Quem volta a uma aventura gravada em um acampamento acorda ao lado da fogueira.
func load_dict(data: Dictionary) -> void:
	_place = {}
	_session = null
	_last_long = data.last_long
	_short_count = data.short_count
	_allowance = data.allowance
	_allowance_day = data.allowance_day
	_nights.assign(data.nights)
	_talks.assign(data.talks)

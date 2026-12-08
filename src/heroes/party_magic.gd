class_name PartyMagic
extends RefCounted
## Magias e talentos usados fora das lutas, e a única porta para isso.
##
## Como em `PartyGoods`, cada operação confere tudo antes e retorna o motivo da recusa, ou vazio se
## aconteceu. Uma magia lançada em um objeto do mapa passa antes pela `Story`, que sabe como ele
## reage.

## Algo mudou. `fact` tem `what` e os dados do que aconteceu.
signal changed(fact: Dictionary)

## Espaço de um ritual, que não gasta nenhum.
const RITUAL := 0

const _SECOND_WIND := "second_wind"
const _PRESERVE_LIFE := "preserve_life"
## Talentos que também servem fora da luta.
const _TALENTS: Array[String] = [_SECOND_WIND, _PRESERVE_LIFE]

var _get_party: Callable
## Distingue os dados de cada magia.
var _cast_count := 0


## `get_party` retorna os heróis do grupo, pela vaga.
func _init(get_party: Callable) -> void:
	_get_party = get_party


## Magias que o herói pode conjurar na exploração, inclusive os rituais do livro.
func list_spells(player: int) -> Array[Spell]:
	var magic := _get_hero(player).magic
	return SpellCatalog.get_all().filter(func(spell: Spell) -> bool:
		return not spell.world.is_empty() and (
			magic.is_ready(spell.id) or magic.can_cast_as_ritual(spell)
		)
	)


## Espaços com que ela pode ser conjurada agora. Sem pressa, um ritual nunca gasta nenhum.
func list_slots(player: int, spell: Spell) -> Array[int]:
	var magic := _get_hero(player).magic
	if magic.can_cast_as_ritual(spell):
		return [RITUAL]
	return magic.list_slots_for(spell)


## O que impede a magia antes de escolher em quem.
func find_cast_problem(player: int, spell: Spell, slot: int) -> String:
	if spell == null or spell.world.is_empty():
		return "Essa magia só serve na luta."
	var hero := _get_hero(player)
	if hero.vitality.is_dead:
		return "Quem morreu não conjura."
	if slot == RITUAL and hero.magic.can_cast_as_ritual(spell):
		return "" if hero.sheet.is_trained_in_armor() else Spellcasting.ARMOR_PROBLEM
	return hero.magic.find_problem(spell, slot)


## Verdadeiro se é preciso escolher um companheiro.
func needs_target(spell: Spell) -> bool:
	return SpellSchema.ALLY in spell.world


## `target` é a vaga de quem a recebe, se `needs_target`.
func find_problem(player: int, spell_id: String, slot: int, target: int) -> String:
	var spell := SpellCatalog.find(spell_id)
	var problem := find_cast_problem(player, spell, slot)
	if not problem.is_empty():
		return problem
	if SpellSchema.OBJECT in spell.world:
		return "Escolha um objeto."
	var targets := _list_targets(player, spell, target)
	if targets.is_empty():
		return "Essa pessoa não está no grupo."
	for one in targets:
		problem = _find_target_problem(spell, _get_party.call()[one])
		if problem.is_empty():
			return ""
	return problem


## Conjura em si, em um companheiro ou no grupo, conforme a magia.
func cast(
	player: int, spell_id: String, slot: int, target: int, roller: DiceRoller
) -> String:
	var problem := find_problem(player, spell_id, slot, target)
	if not problem.is_empty():
		return problem
	var spell := SpellCatalog.find(spell_id)
	pay(player, spell, slot)
	var power := maxi(slot, spell.level)
	var results: Array[Dictionary] = []
	for one in _list_targets(player, spell, target):
		if _find_target_problem(spell, _get_party.call()[one]).is_empty():
			results.append({"player": one, "amount": _affect(player, spell, power, one, roller)})
	changed.emit({
		"what": "cast", "spell": spell.id, "player": player, "slot": slot, "results": results
	})
	return ""


## Gasta o espaço e muda a concentração. Só para quem já conferiu a magia.
func pay(player: int, spell: Spell, slot: int) -> void:
	var magic := _get_hero(player).magic
	_cast_count += 1
	if slot > 0:
		magic.spend_slot(slot)
	if spell.needs_concentration:
		stop_concentration(player)
		magic.concentration = {"spell": spell.id, "level": maxi(slot, spell.level)}


## Conjura o que outro módulo já conferiu, como uma resposta de diálogo, com o menor espaço que der.
func spend(player: int, spell_id: String) -> void:
	var spell := SpellCatalog.find(spell_id)
	var slots := list_slots(player, spell)
	if can_cast(player, spell_id):
		pay(player, spell, slots[0])
		changed.emit({
			"what": "cast", "spell": spell_id, "player": player, "slot": slots[0], "results": []
		})


## Verdadeiro se o herói conseguiria conjurá-la agora, mesmo que ela só sirva na luta.
func can_cast(player: int, spell_id: String) -> bool:
	var hero := _get_hero(player)
	var spell := SpellCatalog.find(spell_id)
	if hero.vitality.is_dead or not hero.sheet.is_trained_in_armor():
		return false
	return hero.magic.can_cast_as_ritual(spell) or (
		hero.magic.is_ready(spell_id) and not hero.magic.list_slots_for(spell).is_empty()
	)


## Encerra o que depende da concentração do herói.
func stop_concentration(player: int) -> void:
	_get_hero(player).magic.concentration = {}
	settle()


## Encerra os bônus de quem deixou de se concentrar neles e a concentração que já não mantém nenhum.
func settle() -> void:
	var party: Dictionary = _get_party.call()
	var held: Dictionary[String, bool] = {}
	for hero: Hero in party.values():
		for key in hero.vitality.boons.find_from({"concentration": true}):
			var origin: Dictionary = hero.vitality.boons.get_all()[key].origin
			var cast := "%s/%s" % [origin.caster, origin.spell]
			if _is_concentrating(party, origin):
				held[cast] = true
			else:
				hero.vitality.boons.remove(key)
	for player: int in party:
		var concentration: Dictionary = party[player].magic.concentration
		if concentration.is_empty() or not SpellCatalog.find(concentration.spell).has_effect("grant"):
			continue
		if not held.has("%s/%s" % [Spellcasting.CASTER_ID % player, concentration.spell]):
			party[player].magic.concentration = {}


func _is_concentrating(party: Dictionary, origin: Dictionary) -> bool:
	return party.keys().any(func(player: int) -> bool:
		return (
			Spellcasting.CASTER_ID % player == origin.caster
			and party[player].magic.concentration.get("spell", "") == origin.spell
		)
	)


## Verdadeiro se alguém do grupo sente a magia em volta.
func is_sensing() -> bool:
	return _get_party.call().values().any(func(hero: Hero) -> bool:
		var spell := SpellCatalog.find(hero.magic.concentration.get("spell", ""))
		return spell != null and spell.has_effect("sense")
	)


## Verdadeiro se alguém leva uma luz forte.
func has_light() -> bool:
	return _get_party.call().values().any(func(hero: Hero) -> bool: return not hero.light.is_empty())


## Talentos que se usam fora da luta, com ou sem usos restantes.
func list_talents(player: int) -> Array[Talent]:
	return _get_hero(player).talent_uses.list_known().filter(
		func(talent: Talent) -> bool: return talent.id in _TALENTS
	)


func find_talent_problem(player: int, talent_id: String) -> String:
	var hero := _get_hero(player)
	if talent_id not in _TALENTS:
		return "Só serve na luta."
	var problem := hero.talent_uses.find_problem(talent_id)
	if not problem.is_empty():
		return problem
	if talent_id == _SECOND_WIND:
		var is_full := hero.vitality.hit_points >= hero.vitality.max_hit_points
		return "Já está com a vida cheia." if is_full else ""
	var is_needed: bool = _get_party.call().values().any(
		func(one: Hero) -> bool: return TalentHealing.get_room(one.vitality) > 0
	)
	return "" if is_needed else "Ninguém está com menos da metade da vida."


func use_talent(player: int, talent_id: String, roller: DiceRoller) -> String:
	var problem := find_talent_problem(player, talent_id)
	if not problem.is_empty():
		return problem
	var hero := _get_hero(player)
	hero.talent_uses.spend(talent_id)
	_cast_count += 1
	var results: Array[Dictionary] = []
	if talent_id == _SECOND_WIND:
		var rolled := TalentHealing.roll_second_wind(
			roller, "magic/%d" % _cast_count, hero.sheet, player, hero.vitality
		)
		results.append({"player": player, "amount": hero.vitality.heal(rolled)})
	else:
		var party: Dictionary = _get_party.call()
		var shares := TalentHealing.share_life(
			hero.sheet.level, party.values().map(func(one: Hero) -> Vitality: return one.vitality)
		)
		for index in shares.size():
			if shares[index] > 0:
				var one: int = party.keys()[index]
				results.append({"player": one, "amount": party[one].vitality.heal(shares[index])})
	changed.emit({"what": "talent", "talent": talent_id, "player": player, "results": results})
	return ""


## Deixa a magia pronta, ou a tira das prontas. Só muda depois de um descanso longo, mas um lugar livre
## pode ser preenchido sempre.
func toggle_prepared(player: int, spell_id: String) -> String:
	var magic := _get_hero(player).magic
	var is_ready := spell_id in magic.prepared
	var problem := magic.forget(spell_id) if is_ready else magic.prepare(spell_id)
	if problem.is_empty():
		changed.emit({
			"what": "prepared", "spell": spell_id, "player": player, "is_ready": not is_ready
		})
	return problem


## Só o que é do grupo. O de cada um está no `Hero`.
func to_dict() -> Dictionary:
	return {"cast_count": _cast_count}


func load_dict(data: Dictionary) -> void:
	_cast_count = int(data.cast_count)


func _list_targets(player: int, spell: Spell, target: int) -> Array[int]:
	var party: Dictionary = _get_party.call()
	var targets: Array[int] = []
	if SpellSchema.PARTY in spell.world:
		targets.assign(party.keys())
	elif needs_target(spell):
		if party.has(target):
			targets.append(target)
	else:
		targets.append(player)
	return targets


## Recusa o que seria um desperdício certo.
func _find_target_problem(spell: Spell, hero: Hero) -> String:
	if hero.vitality.is_dead:
		return "Não ajuda quem morreu."
	if spell.targets.get("unarmored", false) and not hero.sheet.is_unarmored():
		return "Já veste uma armadura."
	if hero.vitality.boons.has(spell.id):
		return "Já está sob essa magia."
	if spell.has_effect("heal") and hero.vitality.hit_points >= hero.vitality.max_hit_points:
		return "Já está com a vida cheia."
	if spell.has_effect("sense") and hero.magic.concentration.get("spell", "") == spell.id:
		return "Já está sob essa magia."
	if spell.has_effect("light") and hero.light.get("source", "") == spell.id:
		return "Já leva uma luz."
	return ""


## Retorna a vida ou os pontos temporários que deu.
func _affect(player: int, spell: Spell, power: int, target: int, roller: DiceRoller) -> int:
	var caster := _get_hero(player)
	var hero: Hero = _get_party.call()[target]
	var roll_id := "magic/%d/%d" % [_cast_count, target]
	var amount := 0
	for effect: Dictionary in spell.effects:
		if effect.has("heal"):
			amount = hero.vitality.heal(Healing.roll(
				roller, roll_id, caster.magic.get_healing_dice(spell, effect, power),
				caster.sheet.character_name, player, "Cura: %s" % spell.name, hero.vitality
			))
		elif effect.has("temporary"):
			var request := DiceRequest.new(
				roll_id, DiceExpression.parse(Spellcasting.get_temporary_dice(spell, effect, power)),
				caster.sheet.character_name, player
			)
			request.purpose = spell.name
			amount = roller.roll(request).total
			hero.vitality.gain_temporary(amount)
		elif effect.has("grant"):
			hero.vitality.boons.add(
				spell.id, spell.name, Spellcasting.get_grant(spell, effect, power),
				Spellcasting.create_origin(Spellcasting.CASTER_ID % player, spell, power)
			)
		elif effect.has("light"):
			hero.carry_light(spell.id, effect.light, spell.duration)
	return amount


func _get_hero(player: int) -> Hero:
	return _get_party.call()[player]

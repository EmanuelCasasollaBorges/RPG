class_name BattleEffects
## O que muda em alguém durante a luta: dano, cura, condições e efeitos que duram.
##
## Um efeito que dura é um dicionário em `Battle.effects`:
##
## - `target` e `source`: quem o sofre e quem o causou;
## - `name`: o que aparece na tela;
## - `condition`: a condição imposta, ou vazio;
## - `rounds`: quantas vezes ainda passa por `when` antes de acabar;
## - `owner` e `when`: em que turno a contagem anda, e se no começo ou no fim dele;
## - `save`: atributo e dificuldade para se livrar dele no fim do próprio turno, ou vazio.
##
## E, se for o caso:
##
## - `burn`: dano no começo de cada turno do alvo, como em `Strike`;
## - `key`: o motivo da condição, se não for `source`;
## - `boon`: a chave do bônus em `Vitality.boons`;
## - `spell`, `slot` e `is_concentration`: a magia de que vem, e se acaba com a concentração;
## - `until_hurt`: acaba se o alvo sofrer dano;
## - `is_fragile`: acaba se o alvo atacar ou conjurar;
## - `can_shake`: alguém ao lado pode acabar com ele.

## Ameaça de cada condição, para os traços que ajudam a resistir a ela.
const _THREATS: Dictionary[String, String] = {
	Conditions.POISONED: "poison", Conditions.CHARMED: "charm", Conditions.FRIGHTENED: "fear"
}


## Causa dano de um só golpe. Retorna quanto passou pelas defesas.
static func deal(
	battle: Battle, target: Combatant, parts: Array[Damage], source: Combatant = null
) -> int:
	var was_standing := target.vitality.hit_points > 0
	var failures := target.vitality.death_failures
	var amount := target.vitality.take(parts)
	var clings := was_standing and target.vitality.is_dead and _clings(battle, target, parts, amount)
	battle.tell("damaged", {
		"combatant": target.id,
		"source": "" if source == null else source.id,
		"amount": amount,
		"rolled": parts.reduce(
			func(total: int, part: Damage) -> int: return total + part.amount, 0
		),
		"types": parts.map(func(part: Damage) -> String: return part.type),
		"is_critical": parts.any(func(part: Damage) -> bool: return part.is_critical),
		"hit_points": target.vitality.hit_points,
		"temporary": target.vitality.temporary_hit_points,
	})
	if clings:
		battle.tell("clung", {"combatant": target.id})
	elif target.vitality.is_dead:
		_die(battle, target)
	elif was_standing and target.vitality.hit_points == 0:
		_let_go(battle, target)
		battle.tell("fell", {"combatant": target.id})
		BattleSpells.drop_concentration(battle, target)
	elif target.vitality.death_failures > failures:
		battle.tell("death_save_changed", _describe_death(target))
	if amount > 0 and target.is_present():
		for effect in list_marked(battle, target, "until_hurt"):
			end(battle, effect)
		BattleSpells.test_concentration(battle, target, amount)
	return amount


## Fortitude Morta-Viva: um teste de Constituição com dificuldade 5 mais o dano deixa a criatura de
## pé com 1 ponto, a não ser que o dano seja radiante ou de um acerto crítico (SRD, Zumbi).
static func _clings(battle: Battle, target: Combatant, parts: Array[Damage], amount: int) -> bool:
	if not target.has_trait("undead_fortitude"):
		return false
	if parts.any(func(part: Damage) -> bool:
		return part.is_critical or part.type == Damage.RADIANT
	):
		return false
	if not resist(battle, target, Attributes.CONSTITUTION, 5 + amount, "Fortitude Morta-Viva"):
		return false
	target.vitality.cling_to_life()
	return true


## Acaba com alguém sem dano nenhum.
static func destroy(battle: Battle, target: Combatant, source: Combatant) -> void:
	target.vitality.destroy()
	battle.tell("destroyed", {"combatant": target.id, "source": source.id})
	_die(battle, target)


## Dados sem teste, como os de um dano.
static func roll_dice(
	battle: Battle, source: Combatant, dice: String, purpose: String
) -> int:
	var request := DiceRequest.new(
		battle.create_roll_id(), DiceExpression.parse(dice), source.name, source.player
	)
	request.purpose = purpose
	return battle.roller.roll(request).total


## Efeitos em alguém que têm uma das marcas opcionais.
static func list_marked(battle: Battle, target: Combatant, mark: String) -> Array[Dictionary]:
	return battle.effects.filter(func(effect: Dictionary) -> bool:
		return effect.target == target.id and effect.get(mark, false)
	)


## Encerra o que não resiste a um ataque ou a uma magia de quem o recebeu.
static func break_fragile(battle: Battle, actor: Combatant) -> void:
	for effect in list_marked(battle, actor, "is_fragile"):
		end(battle, effect)


## Cura. Quem estava a 0 acorda, ainda no chão.
static func heal(battle: Battle, target: Combatant, amount: int, source: Combatant = null) -> int:
	var was_down := target.vitality.hit_points == 0
	var healed := target.vitality.heal(amount)
	if healed > 0:
		battle.tell("healed", {
			"combatant": target.id, "source": "" if source == null else source.id,
			"amount": healed, "hit_points": target.vitality.hit_points, "woke_up": was_down,
		})
	return healed


## Faz resistir. Retorna `true` se o alvo passou.
static func resist(
	battle: Battle, target: Combatant, attribute: String, difficulty: int, cause: String,
	against := "", bonus := 0
) -> bool:
	if target.conditions.fails_save(attribute):
		battle.tell("saved", {
			"combatant": target.id, "cause": cause, "attribute": attribute, "roll": {},
			"difficulty": difficulty, "passed": false,
		})
		return false
	var test := target.create_save(attribute, against)
	if bonus != 0:
		test.add_modifier("Cobertura", bonus)
	var result := test.roll(battle.roller, battle.create_roll_id(), target.player, difficulty)
	battle.tell("saved", {
		"combatant": target.id, "cause": cause, "attribute": attribute, "roll": result.to_dict(),
		"difficulty": difficulty, "passed": result.is_success,
	})
	return result.is_success


## Condição imposta por um ataque, se o alvo não resistir.
static func impose(
	battle: Battle, target: Combatant, effect: Dictionary, source: Combatant, cause: String
) -> void:
	if effect.condition in target.conditions.immunities:
		return
	if effect.condition == Conditions.PRONE and target.conditions.has(Conditions.PRONE):
		return
	var threat: String = _THREATS.get(effect.condition, "")
	if not resist(battle, target, effect.save, effect.difficulty, cause, threat):
		add_condition(battle, target, effect.condition, source.id)


## Impõe uma condição sem prazo. A queda acaba ao se levantar.
static func add_condition(
	battle: Battle, target: Combatant, condition: String, source := ""
) -> bool:
	# A queda é uma só, não importa quem derrubou.
	var reason := "" if condition == Conditions.PRONE else source
	if not target.conditions.add(condition, reason):
		return false
	battle.tell("condition_added", {"combatant": target.id, "condition": condition})
	if not target.conditions.can_act():
		BattleSpells.drop_concentration(battle, target)
	return true


static func remove_condition(
	battle: Battle, target: Combatant, condition: String, source := ""
) -> void:
	if target.conditions.remove(condition, source) and not target.conditions.has(condition):
		battle.tell("condition_removed", {"combatant": target.id, "condition": condition})


## Impõe uma condição com prazo, em rodadas contadas no turno de `owner`. Retorna `false` se o alvo
## for imune.
static func add_timed_condition(
	battle: Battle, target: Combatant, condition: String, source: Combatant, effect_name: String,
	rounds: int, owner: Combatant, when := "end", save := {}
) -> bool:
	if not add_condition(battle, target, condition, source.id):
		return false
	battle.effects.append({
		"target": target.id, "source": source.id, "name": effect_name, "condition": condition,
		"rounds": rounds, "owner": owner.id, "when": when, "save": save,
	})
	return true


## Faz o alvo pegar fogo. O mesmo fogo não queima em dobro.
static func ignite(
	battle: Battle, target: Combatant, burn: Dictionary, source: Combatant, cause: String
) -> void:
	for effect in list_burns(battle, target):
		if effect.name == cause:
			return
	battle.effects.append({
		"target": target.id, "source": source.id, "name": cause, "condition": "", "rounds": 0,
		"owner": "", "when": "", "save": {}, "burn": burn,
	})
	battle.tell("ignited", {"combatant": target.id, "cause": cause})


static func list_burns(battle: Battle, target: Combatant) -> Array[Dictionary]:
	return battle.effects.filter(
		func(effect: Dictionary) -> bool: return effect.target == target.id and effect.has("burn")
	)


## Esquece os efeitos que impunham uma condição que já acabou por outro meio.
static func forget(battle: Battle, target: Combatant, condition: String) -> void:
	battle.effects = battle.effects.filter(func(effect: Dictionary) -> bool:
		return effect.target != target.id or effect.condition != condition
	)


## Avança os efeitos no começo ou no fim do turno de alguém. O prazo corre mesmo para quem já saiu da
## luta.
static func update(battle: Battle, actor: Combatant, when: String) -> void:
	if when == "start":
		_burn(battle, actor)
	for effect: Dictionary in battle.effects.duplicate():
		if not battle.effects.has(effect):
			continue
		if when == "end" and effect.target == actor.id and not effect.save.is_empty():
			var save: Dictionary = effect.save
			if actor.is_present() and resist(
				battle, actor, save.attribute, save.difficulty, effect.name
			):
				end(battle, effect)
				continue
		if effect.owner == actor.id and effect.when == when:
			effect.rounds -= 1
			if effect.rounds <= 0:
				end(battle, effect)


static func end(battle: Battle, effect: Dictionary) -> void:
	if effect not in battle.effects:
		return
	battle.effects.erase(effect)
	var target := battle.find(effect.target)
	if not effect.condition.is_empty():
		remove_condition(battle, target, effect.condition, effect.get("key", effect.source))
	if effect.has("boon"):
		target.vitality.boons.remove(effect.boon)
		battle.tell("effect_ended", {
			"combatant": target.id, "spell": effect.get("spell", ""), "name": effect.name,
			"hit_points": target.vitality.hit_points,
		})


static func _burn(battle: Battle, target: Combatant) -> void:
	for effect in list_burns(battle, target):
		if not target.is_present():
			return
		var amount := roll_dice(battle, target, effect.burn.damage, "Dano: %s" % effect.name)
		deal(battle, target, [Damage.new(amount, effect.burn.type)], battle.find(effect.source))


## Quem está morrendo enfrenta a morte.
static func roll_death_save(battle: Battle, target: Combatant) -> void:
	var result := target.vitality.roll_death_save(
		battle.roller, battle.create_roll_id(), target.player
	)
	battle.tell("death_save_rolled", _describe_death(target).merged({"roll": result.to_dict()}))
	if target.vitality.is_dead:
		_die(battle, target)
	elif target.vitality.hit_points > 0:
		battle.tell("healed", {
			"combatant": target.id, "source": target.id, "amount": target.vitality.hit_points,
			"hit_points": target.vitality.hit_points, "woke_up": true,
		})
	elif target.vitality.is_stable:
		battle.tell("stabilized", {"combatant": target.id})


static func _describe_death(target: Combatant) -> Dictionary:
	return {
		"combatant": target.id, "successes": target.vitality.death_successes,
		"failures": target.vitality.death_failures,
	}


static func _die(battle: Battle, target: Combatant) -> void:
	target.death_round = battle.round_number
	_let_go(battle, target)
	battle.tell("died", {"combatant": target.id})
	BattleSpells.drop_concentration(battle, target)


## Quem cai deixa de se esquivar, de se esconder e de esperar.
static func _let_go(battle: Battle, target: Combatant) -> void:
	target.is_dodging = false
	target.is_hidden = false
	target.readied = null
	for target_id: String in battle.help.keys():
		if battle.help[target_id] == target.id:
			battle.help.erase(target_id)

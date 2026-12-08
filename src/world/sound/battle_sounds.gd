class_name BattleSounds
extends Node
## O que se ouve de uma luta, no momento em que aparece na tela.
##
## Tudo vem dos fatos que a `Battle` já contou: nada aqui decide se um golpe acertou. Os sons de cada
## arma e criatura estão nas famílias de `data/audio/sets`.

## Do começo do movimento até a arma cortar o ar, e até o corpo chegar ao chão.
const _SWING_DELAY := 0.1
const _FALL_DELAY := 0.4
## Entre uma voz e outra, quando vários inimigos aparecem juntos.
const _ALERT_DELAY := 0.35
const _MAX_ALERTS := 3
## Por quanto um golpe errou, se foi o escudo ou a armadura que o segurou.
const _SHIELD_MARGIN := 2
const _ARMOR_MARGIN := 5
## Quem fala não grita em todo ataque. Um animal, sim: é a mordida.
const _SHOUT_CHANCE := 0.5


## Os inimigos percebem o grupo.
func show_alert(fighters: Array[Fighter]) -> void:
	var heard: Array[String] = []
	for fighter in fighters:
		var set_id := _get_voice(fighter)
		if set_id.is_empty() or set_id in heard or heard.size() >= _MAX_ALERTS:
			continue
		_play_later(heard.size() * _ALERT_DELAY, set_id, "alert", fighter)
		heard.append(set_id)


## O golpe ou o disparo começa.
func show_strike(attacker: Fighter, fact: Dictionary) -> void:
	var creature := attacker.combatant.creature
	if creature != null and (creature.kind == "beast" or randf() < _SHOUT_CHANCE):
		_play(_get_voice(attacker), "attack", attacker)
	if fact.is_ranged:
		_play(get_weapon_set(fact), "draw", attacker)
	else:
		_play_later(_SWING_DELAY, get_weapon_set(fact), "swing", attacker)


## A flecha ou a arma arremessada sai da mão.
func show_shot(attacker: Fighter, fact: Dictionary) -> void:
	_play(get_weapon_set(fact), "shot", attacker)


## O golpe chega ao alvo, com uma arma ou com uma magia.
func show_result(target: Fighter, fact: Dictionary) -> void:
	if fact.is_critical:
		AudioManager.play_at("critical_hit", target.body.global_position)
	if fact.spell.is_empty():
		_play(get_weapon_set(fact), get_result(target.combatant, fact), target)


## O momento da família da arma que diz o que o golpe encontrou, ou vazio se só cortou o ar.
static func get_result(target: Combatant, fact: Dictionary) -> String:
	if fact.hits:
		return "hit"
	var margin: int = fact.armor_class - fact.roll.total
	if target.sheet != null and target.sheet.equipment.has_shield() and margin <= _SHIELD_MARGIN:
		return "block"
	return "deflect" if _wears_metal(target) and margin <= _ARMOR_MARGIN else ""


## Família da arma de um fato `attacked`.
static func get_weapon_set(fact: Dictionary) -> String:
	if fact.art.is_empty():
		return "weapon_%s" % ("flask" if fact.is_ranged else "unarmed")
	return "weapon_%s" % fact.art


func show_hurt(fighter: Fighter, fact: Dictionary) -> void:
	if fact.amount > 0 and fact.hit_points > 0:
		_play(_get_voice(fighter), "hurt", fighter)


func show_death(fighter: Fighter) -> void:
	_play(_get_voice(fighter), "death", fighter)


func show_fall(fighter: Fighter) -> void:
	if fighter.combatant.creature != null:
		_play_later(_FALL_DELAY, _get_voice(fighter), "fall", fighter)
	else:
		_play_later(_FALL_DELAY, "hero", "fall", fighter)


static func _wears_metal(combatant: Combatant) -> bool:
	if combatant.creature != null:
		return combatant.has_trait("metal_armor")
	var armor := combatant.sheet.equipment.get_item(Equipment.ARMOR)
	return armor != null and armor.armor.category != "light"


func _get_voice(fighter: Fighter) -> String:
	return "" if fighter.combatant.creature == null else fighter.combatant.creature.sounds


func _play(set_id: String, moment: String, fighter: Fighter) -> void:
	if not BattleStage.is_instant:
		AudioManager.play_from(set_id, moment, fighter.body.global_position)


func _play_later(seconds: float, set_id: String, moment: String, fighter: Fighter) -> void:
	if BattleStage.is_instant:
		return
	await get_tree().create_timer(seconds, false).timeout
	if is_instance_valid(fighter.body):
		_play(set_id, moment, fighter)

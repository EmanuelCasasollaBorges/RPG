class_name Conditions
extends RefCounted
## Condições de uma criatura e o que cada uma muda nas rolagens dela e contra ela.
##
## Cada condição guarda os motivos. Tê-la por dois não piora nada, mas ela só acaba quando os dois
## acabarem. O que depende de lugar ou de turno, como não se aproximar de quem causa medo, é assunto
## do combate.

signal exhaustion_changed

const BLINDED := "blinded"
const CHARMED := "charmed"
const DEAFENED := "deafened"
const EXHAUSTION := "exhaustion"
const FRIGHTENED := "frightened"
const GRAPPLED := "grappled"
const INCAPACITATED := "incapacitated"
const INVISIBLE := "invisible"
const PARALYZED := "paralyzed"
const PETRIFIED := "petrified"
const POISONED := "poisoned"
const PRONE := "prone"
const RESTRAINED := "restrained"
const STUNNED := "stunned"
const UNCONSCIOUS := "unconscious"

const ALL: Array[String] = [
	BLINDED, CHARMED, DEAFENED, EXHAUSTION, FRIGHTENED, GRAPPLED, INCAPACITATED, INVISIBLE, PARALYZED,
	PETRIFIED, POISONED, PRONE, RESTRAINED, STUNNED, UNCONSCIOUS,
]
const NAMES: Dictionary[String, String] = {
	BLINDED: "Cegueira",
	CHARMED: "Encanto",
	DEAFENED: "Surdez",
	EXHAUSTION: "Exaustão",
	FRIGHTENED: "Medo",
	GRAPPLED: "Agarrão",
	INCAPACITATED: "Incapacitação",
	INVISIBLE: "Invisibilidade",
	PARALYZED: "Paralisia",
	PETRIFIED: "Petrificação",
	POISONED: "Envenenamento",
	PRONE: "Queda",
	RESTRAINED: "Imobilização",
	STUNNED: "Atordoamento",
	UNCONSCIOUS: "Inconsciência",
}

## Níveis de exaustão em que cada efeito começa. Cada nível traz também os anteriores.
const EXHAUSTED_CHECKS := 1
const EXHAUSTED_HALF_SPEED := 2
const EXHAUSTED_ATTACKS := 3
const EXHAUSTED_HIT_POINTS := 4
const EXHAUSTED_NO_SPEED := 5
const EXHAUSTED_DEATH := 6

## Deixam a criatura sem ação, sem movimento e sem como resistir com Força ou Destreza.
const _HELPLESS: Array[String] = [PARALYZED, PETRIFIED, STUNNED, UNCONSCIOUS]
## Todo golpe de perto é crítico.
const _DEFENSELESS: Array[String] = [PARALYZED, UNCONSCIOUS]
const _UNAWARE: Array[String] = [PETRIFIED, UNCONSCIOUS]

## Condições que a criatura nunca tem.
var immunities: Array[String] = []
## Nível de exaustão, de 0 a 6.
var exhaustion := 0:
	set(value):
		if EXHAUSTION in immunities:
			return
		exhaustion = clampi(value, 0, EXHAUSTED_DEATH)
		exhaustion_changed.emit()

## Motivos de cada condição.
var _sources: Dictionary[String, Array] = {}


## Impõe uma condição. Quem perde a consciência também cai, e continua no chão ao acordar. Retorna
## `false` se ela já existia por esse motivo ou se a criatura é imune.
func add(condition: String, source := "") -> bool:
	assert(NAMES.has(condition) and condition != EXHAUSTION, "Use `exhaustion` para a exaustão.")
	if condition in immunities or (condition == POISONED and has(PETRIFIED)):
		return false
	var sources: Array = _sources.get_or_add(condition, [])
	if source in sources:
		return false
	sources.append(source)
	if condition == UNCONSCIOUS:
		add(PRONE)
	return true


## Encerra um dos motivos da condição. Retorna `false` se ele não existia.
func remove(condition: String, source := "") -> bool:
	if source not in _sources.get(condition, []):
		return false
	_sources[condition].erase(source)
	if _sources[condition].is_empty():
		_sources.erase(condition)
	return true


## Encerra a condição, não importa quantos motivos ela tenha.
func remove_all(condition: String) -> void:
	_sources.erase(condition)


## Encerra todas as condições, menos a exaustão, que só o descanso cura.
func clear() -> void:
	_sources.clear()


## Motivos de cada condição, só com dados simples. A exaustão é guardada à parte.
func to_dict() -> Dictionary:
	return _sources.duplicate(true)


func load_dict(data: Dictionary) -> void:
	_sources.clear()
	for condition: String in data:
		for source: String in data[condition]:
			add(condition, source)


## Verdadeiro se a condição está valendo, mesmo que venha junto com outra. Na pedra, o veneno fica
## suspenso.
func has(condition: String) -> bool:
	match condition:
		EXHAUSTION:
			return exhaustion > 0
		INCAPACITATED:
			return _sources.has(INCAPACITATED) or _has_any(_HELPLESS)
		POISONED:
			return _sources.has(POISONED) and not _sources.has(PETRIFIED)
	return _sources.has(condition)


## Quem ou o que impôs a condição, como a criatura que causa medo.
func get_sources(condition: String) -> Array[String]:
	var sources: Array[String] = []
	sources.assign(_sources.get(condition, []))
	return sources


func get_all() -> Array[String]:
	return ALL.filter(has)


## Ações e reações.
func can_act() -> bool:
	return not has(INCAPACITATED)


## Sem ver ou sem ouvir, um teste que dependa disso falha sozinho.
func can_see() -> bool:
	return not has(BLINDED) and not _has_any(_UNAWARE)


func can_hear() -> bool:
	return not has(DEAFENED) and not _has_any(_UNAWARE)


## Deslocamento que sobra, em pés.
func get_speed(speed: int) -> int:
	if (
		has(GRAPPLED) or has(RESTRAINED) or _has_any(_HELPLESS)
		or exhaustion >= EXHAUSTED_NO_SPEED
	):
		return 0
	@warning_ignore("integer_division")
	return speed / 2 if exhaustion >= EXHAUSTED_HALF_SPEED else speed


## Muda um teste de habilidade da criatura. O medo só atrapalha com a causa à vista.
func affect_check(test: D20Test, sees_fear := true) -> void:
	if has(POISONED):
		test.add_disadvantage(NAMES[POISONED])
	if has(FRIGHTENED) and sees_fear:
		test.add_disadvantage(NAMES[FRIGHTENED])
	if exhaustion >= EXHAUSTED_CHECKS:
		test.add_disadvantage(NAMES[EXHAUSTION])


## Muda um teste de resistência da criatura. Antes, veja se `fails_save`.
func affect_save(test: D20Test, attribute := "") -> void:
	if has(RESTRAINED) and attribute == Attributes.DEXTERITY:
		test.add_disadvantage(NAMES[RESTRAINED])
	if exhaustion >= EXHAUSTED_ATTACKS:
		test.add_disadvantage(NAMES[EXHAUSTION])


## Verdadeiro se a criatura falha sem nem rolar.
func fails_save(attribute: String) -> bool:
	return attribute in [Attributes.STRENGTH, Attributes.DEXTERITY] and _has_any(_HELPLESS)


## Muda um ataque da criatura.
func affect_attack(test: D20Test, sees_fear := true) -> void:
	if has(INVISIBLE):
		test.add_advantage(NAMES[INVISIBLE])
	for condition: String in [BLINDED, POISONED, PRONE, RESTRAINED]:
		if has(condition):
			test.add_disadvantage(NAMES[condition])
	if has(FRIGHTENED) and sees_fear:
		test.add_disadvantage(NAMES[FRIGHTENED])
	if exhaustion >= EXHAUSTED_ATTACKS:
		test.add_disadvantage(NAMES[EXHAUSTION])


## Muda um ataque de outro contra a criatura. `is_near` é a até 5 pés (1,5 m).
func affect_attack_against(test: D20Test, is_near: bool) -> void:
	for condition: String in [BLINDED, RESTRAINED] + _HELPLESS:
		if has(condition):
			test.add_advantage("Alvo: %s" % NAMES[condition])
	if has(INVISIBLE):
		test.add_disadvantage("Alvo: %s" % NAMES[INVISIBLE])
	if has(PRONE):
		if is_near:
			test.add_advantage("Alvo: %s" % NAMES[PRONE])
		else:
			test.add_disadvantage("Alvo: %s" % NAMES[PRONE])


## Verdadeiro se todo ataque que acertar será crítico.
func is_helpless(is_near: bool) -> bool:
	return is_near and _has_any(_DEFENSELESS)


func _has_any(conditions: Array[String]) -> bool:
	return conditions.any(func(condition: String) -> bool: return _sources.has(condition))

class_name Vitality
extends RefCounted
## Vida de uma criatura: pontos, dano, cura, condições e a luta contra a morte.
##
## A dos heróis dura a partida inteira. A ficha gravada não muda.

const DEATH_DIFFICULTY := 10
const DEATH_LIMIT := 3

## Motivo da inconsciência de quem chegou a 0.
const _DYING := "dying"

var conditions: Conditions:
	get:
		return _conditions
var defenses := Defenses.new()
var boons: Boons:
	get:
		return _boons
## Ameaças de `D20Test` a que resiste com vantagem até o próximo descanso.
var wards: Array[String] = []
## Um inimigo comum morre ao chegar a 0, sem cair inconsciente.
var dies_at_zero := false

## A exaustão pode reduzir o máximo à metade.
var max_hit_points: int:
	get:
		var full := _max_hit_points + _boons.get_hit_point_bonus()
		var is_halved := conditions.exhaustion >= Conditions.EXHAUSTED_HIT_POINTS
		@warning_ignore("integer_division")
		return maxi(full / 2, 1) if is_halved else full
var hit_points: int:
	get:
		return 0 if is_dead else _hit_points
## Pontos que somem antes dos outros. A cura não os recupera.
var temporary_hit_points: int:
	get:
		return _temporary_hit_points
var death_successes: int:
	get:
		return _death_successes
var death_failures: int:
	get:
		return _death_failures
## Inconsciente a 0, mas fora de perigo.
var is_stable: bool:
	get:
		return _is_stable and not is_dead
var is_dead: bool:
	get:
		return _is_dead or conditions.exhaustion >= Conditions.EXHAUSTED_DEATH
## A cada turno, precisa resistir à morte.
var is_dying: bool:
	get:
		return hit_points == 0 and not is_stable and not is_dead

var _conditions := Conditions.new()
var _boons := Boons.new()
var _max_hit_points: int
var _hit_points: int
var _temporary_hit_points := 0
var _death_successes := 0
var _death_failures := 0
var _is_stable := false
var _is_dead := false
var _name: String
var _rerolls_one := false


func _init(creature_name: String, maximum: int, current := maximum) -> void:
	assert(maximum > 0, "A criatura precisa de ao menos 1 ponto de vida.")
	_name = creature_name
	_max_hit_points = maximum
	_hit_points = clampi(current, 0, maximum)
	if _hit_points == 0:
		conditions.add(Conditions.UNCONSCIOUS, _DYING)
	conditions.exhaustion_changed.connect(_on_exhaustion_changed)
	_boons.hit_points_changed.connect(_on_bonus_hit_points_changed)


static func for_sheet(sheet: CharacterSheet) -> Vitality:
	var vitality := Vitality.new(
		sheet.character_name, sheet.get_max_hit_points(), sheet.hit_points
	)
	vitality.defenses = Defenses.for_sheet(sheet)
	vitality._rerolls_one = sheet.race.is_lucky
	return vitality


## Sofre um só golpe, que pode ter danos de vários tipos. Retorna quanto passou pelas defesas.
func take(parts: Array[Damage], leaves_standing := false) -> int:
	if is_dead:
		return 0
	var total := 0
	var is_critical := false
	for part in parts:
		total += _get_final(part)
		is_critical = is_critical or part.is_critical
	var absorbed := mini(total, _temporary_hit_points)
	_temporary_hit_points -= absorbed
	var left := total - absorbed
	if leaves_standing:
		left = mini(left, maxi(_hit_points - 1, 0))
	if left > 0:
		_lose(left, is_critical)
	return absorbed + left


## Quem cai morto de uma vez volta com 1 ponto, como na Fortitude Morta-Viva (SRD, Zumbi).
func cling_to_life() -> void:
	if _is_dead and _hit_points == 0 and conditions.exhaustion < Conditions.EXHAUSTED_DEATH:
		_is_dead = false
		_hit_points = 1


## Recupera pontos, até o máximo. Quem estava a 0 acorda. Retorna quantos recuperou; os mortos
## não recuperam nenhum.
func heal(amount: int) -> int:
	if is_dead or amount <= 0:
		return 0
	var before := hit_points
	_hit_points = mini(before + amount, max_hit_points)
	if before == 0:
		_reset_death_saves()
		_is_stable = false
		conditions.remove(Conditions.UNCONSCIOUS, _DYING)
	return _hit_points - before


## Pontos temporários não se somam: fica o maior valor. Não acordam nem estabilizam quem está a 0.
func gain_temporary(amount: int) -> void:
	if not is_dead:
		_temporary_hit_points = maxi(_temporary_hit_points, amount)


## Muda o máximo, como ao subir de nível. O que ele ganhar também entra nos pontos atuais.
func grow(maximum: int) -> void:
	var difference := maximum - _max_hit_points
	_max_hit_points = maximum
	if difference > 0 and not is_dead:
		heal(difference)
	_hit_points = mini(_hit_points, max_hit_points)


## Fim do perigo: as condições passageiras acabam, e quem está vivo a 0 acorda com 1 ponto.
func settle() -> void:
	if is_dead:
		return
	_reset_death_saves()
	_is_stable = false
	conditions.clear()
	_hit_points = maxi(_hit_points, 1)


func lose_temporary() -> void:
	_temporary_hit_points = 0


## Acaba com a criatura, sem golpe nem chance.
func destroy() -> void:
	_hit_points = 0
	_is_dead = true


## Traz de volta quem morreu, com 1 ponto.
func revive() -> void:
	_is_dead = false
	_hit_points = 0
	settle()


## Deixa de correr risco, ainda inconsciente. Retorna `false` se não estava morrendo.
func stabilize() -> bool:
	if not is_dying:
		return false
	_reset_death_saves()
	_is_stable = true
	return true


## Resiste à morte, com um d20 sem modificadores. Três sucessos estabilizam, e três falhas matam. Um
## 1 natural vale por duas falhas, e um 20 natural recupera 1 ponto. Retorna `null` se não estiver
## morrendo. Repetir o mesmo `id` não muda mais nada.
func roll_death_save(
	roller: DiceRoller, id: String, player := DiceRequest.NO_PLAYER
) -> D20Result:
	var is_repeated := roller.has_rolled(id)
	if not is_dying and not is_repeated:
		return null
	var test := D20Test.new(_name, "Resistência contra a morte")
	test.rerolls_one = _rerolls_one
	conditions.affect_save(test)
	_boons.affect_death_save(test)
	var result := test.roll(roller, id, player, DEATH_DIFFICULTY)
	if is_repeated:
		return result
	if result.natural == 20:
		heal(1)
	elif result.is_success:
		_death_successes += 1
		if _death_successes >= DEATH_LIMIT:
			stabilize()
	else:
		_fail_death_saves(2 if result.natural == 1 else 1)
	return result


## O que continua valendo fora do perigo, só com dados simples.
func to_dict() -> Dictionary:
	return {
		"hit_points": hit_points,
		"temporary": _temporary_hit_points,
		"exhaustion": conditions.exhaustion,
		"conditions": conditions.to_dict(),
		"is_dead": is_dead,
		"wards": wards.duplicate(),
		"boons": _boons.to_dict(),
	}


func load_dict(data: Dictionary) -> void:
	conditions.clear()
	_boons.load_dict(data.boons)
	conditions.exhaustion = data.exhaustion
	conditions.load_dict(data.conditions)
	_reset_death_saves()
	_is_stable = false
	_is_dead = data.is_dead
	_hit_points = data.hit_points
	_temporary_hit_points = data.temporary
	wards.assign(data.wards)


func _get_final(damage: Damage) -> int:
	var is_petrified := conditions.has(Conditions.PETRIFIED)
	if is_petrified and damage.type == Damage.POISON:
		return 0
	return defenses.get_final(damage, is_petrified)


## Perde pontos de verdade, depois das defesas e dos temporários.
func _lose(amount: int, is_critical: bool) -> void:
	var before := hit_points
	if amount < before:
		_hit_points = before - amount
		return
	_hit_points = 0
	if dies_at_zero or amount - before >= max_hit_points:
		_is_dead = true
	elif before > 0:
		conditions.add(Conditions.UNCONSCIOUS, _DYING)
	else:
		_is_stable = false
		_fail_death_saves(2 if is_critical else 1)


func _fail_death_saves(count: int) -> void:
	_death_failures = mini(_death_failures + count, DEATH_LIMIT)
	_is_dead = _death_failures >= DEATH_LIMIT


func _reset_death_saves() -> void:
	_death_successes = 0
	_death_failures = 0


## Um bônus no máximo também entra nos pontos atuais, e pode acordar quem estava a 0. Quando acaba, só
## se perde o que passar do máximo.
func _on_bonus_hit_points_changed(difference: int) -> void:
	if difference > 0:
		heal(difference)
	_hit_points = mini(_hit_points, max_hit_points)


## Os pontos acima do máximo novo se perdem. Descansar devolve o máximo, não os pontos.
func _on_exhaustion_changed() -> void:
	_hit_points = mini(_hit_points, max_hit_points)

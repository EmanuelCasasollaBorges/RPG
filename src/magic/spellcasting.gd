class_name Spellcasting
extends RefCounted
## O que um herói sabe conjurar agora: truques, livro, magias preparadas, espaços e concentração.
##
## Só responde e desconta. Quem executa a magia é o combate ou, fora dele, `PartyMagic`.

const BASE_DIFFICULTY := 8
const ARMOR_PROBLEM := "Não conjura com uma armadura que não sabe usar."
## Identifica, pela vaga, o herói que lançou uma magia que ainda dura.
const CASTER_ID := "hero_%d"
## O domínio da Vida cura isto a mais, além do nível do espaço.
const _LIFE_BONUS := 2

## Truques da classe.
var cantrips: Array[String] = []
## Truque que a raça ensina, ou vazio.
var race_cantrip := ""
## Magias do grimório. Quem não usa um escolhe entre todas as da classe.
var book: Array[String] = []
## Magias escolhidas para agora, sem contar as que o domínio sempre deixa prontas.
var prepared: Array[String] = []
## Pode trocar as preparadas: no começo da aventura e depois de um descanso longo.
var can_change := true
## Magia que exige atenção: `spell` e `level`. Vazio, se não houver.
var concentration: Dictionary = {}

var _sheet: CharacterSheet
## Espaços gastos de cada nível, a partir do 1.
var _spent: Array[int] = []


func _init(sheet: CharacterSheet) -> void:
	_sheet = sheet


## Verdadeiro se a classe conjura. Um elfo de outra classe só tem um truque.
func is_caster() -> bool:
	return not _get_table().is_empty()


func has_book() -> bool:
	return not _get_table().get("book", []).is_empty()


## Maior nível de magia para o qual há espaços.
func get_max_level() -> int:
	return _get_slots().size()


func get_max_slots(level: int) -> int:
	var slots := _get_slots()
	return slots[level - 1] if level >= 1 and level <= slots.size() else 0


func get_slots_left(level: int) -> int:
	var spent := _spent[level - 1] if level >= 1 and level <= _spent.size() else 0
	return maxi(get_max_slots(level) - spent, 0)


func spend_slot(level: int) -> void:
	assert(get_slots_left(level) > 0, "Não há espaço de nível %d." % level)
	while _spent.size() < level:
		_spent.append(0)
	_spent[level - 1] += 1
	can_change = false


func has_spent_slots() -> bool:
	return _spent.any(func(count: int) -> bool: return count > 0)


func recover_all() -> void:
	_spent.clear()


## Níveis dos maiores espaços gastos que cabem em uma soma de níveis.
func suggest_recovery(budget: int) -> Array[int]:
	var levels: Array[int] = []
	for level in range(mini(budget, _spent.size()), 0, -1):
		for _slot in _spent[level - 1]:
			if budget >= level:
				budget -= level
				levels.append(level)
	return levels


func get_spent_slots(level: int) -> int:
	return get_max_slots(level) - get_slots_left(level)


func recover_slot(level: int) -> void:
	assert(get_spent_slots(level) > 0, "Nenhum espaço de nível %d foi gasto." % level)
	_spent[level - 1] -= 1


## Magias que o caminho da classe sempre deixa prontas.
func list_always() -> Array[String]:
	var spells: Array[String] = []
	for group: Dictionary in _get_table().get("always", []):
		if group.level <= _sheet.level:
			spells.append_array(group.spells)
	return spells


func get_prepared_limit() -> int:
	if not is_caster():
		return 0
	return maxi(_sheet.level + _sheet.get_modifier(_get_table().attribute), 1)


## Magias que poderiam ser preparadas, por nível.
func list_choices() -> Array[Spell]:
	if not is_caster():
		return []
	var class_id := _sheet.character_class.id
	return SpellCatalog.get_all().filter(func(spell: Spell) -> bool:
		if spell.is_cantrip() or spell.level > get_max_level() or spell.id in list_always():
			return false
		return spell.id in book if has_book() else class_id in spell.classes
	)


## Explica por que a magia não pode ser preparada, ou retorna vazio.
func find_prepare_problem(spell_id: String) -> String:
	if not list_choices().any(func(spell: Spell) -> bool: return spell.id == spell_id):
		return "Não dá para preparar essa magia."
	if spell_id in prepared:
		return "Já está preparada."
	if prepared.size() >= get_prepared_limit():
		return "Já há %d preparadas, o seu limite." % prepared.size()
	return ""


## Prepara mais uma. Um lugar livre pode ser preenchido a qualquer momento.
func prepare(spell_id: String) -> String:
	var problem := find_prepare_problem(spell_id)
	if problem.is_empty():
		prepared.append(spell_id)
	return problem


func find_forget_problem(spell_id: String) -> String:
	if spell_id not in prepared:
		return "Não está preparada."
	return "" if can_change else "Só depois de um descanso longo."


func forget(spell_id: String) -> String:
	var problem := find_forget_problem(spell_id)
	if problem.is_empty():
		prepared.erase(spell_id)
	return problem


## Preenche os lugares livres com as sugestões da classe.
func prepare_suggested() -> void:
	for spell_id: String in _get_table().get("suggested_spells", []):
		if find_prepare_problem(spell_id).is_empty():
			prepared.append(spell_id)


## Tudo o que dá para conjurar, por nível.
func list_ready() -> Array[Spell]:
	var ready := cantrips + prepared + list_always()
	if not race_cantrip.is_empty():
		ready.append(race_cantrip)
	return SpellCatalog.get_all().filter(func(spell: Spell) -> bool: return spell.id in ready)


func is_ready(spell_id: String) -> bool:
	return list_ready().any(func(spell: Spell) -> bool: return spell.id == spell_id)


## Pode ser conjurada como ritual: com calma, e sem gastar espaço.
func can_cast_as_ritual(spell: Spell) -> bool:
	return spell.is_ritual and (is_ready(spell.id) or spell.id in book)


## Níveis de espaço com que a magia pode ser conjurada agora. Um truque dá só o 0.
func list_slots_for(spell: Spell) -> Array[int]:
	var levels: Array[int] = []
	if spell.is_cantrip():
		levels.append(0)
		return levels
	for level in range(spell.level, get_max_level() + 1):
		if get_slots_left(level) > 0:
			levels.append(level)
	return levels


## Explica por que a magia não pode ser conjurada com esse espaço, ou retorna vazio. Não olha o alvo
## nem o turno.
func find_problem(spell: Spell, slot: int) -> String:
	if spell == null or not is_ready(spell.id):
		return "Essa magia não está preparada."
	if not _sheet.is_trained_in_armor():
		return ARMOR_PROBLEM
	if spell.is_cantrip():
		return "" if slot == 0 else "Um truque não gasta espaço."
	if slot < spell.level or get_max_slots(slot) == 0:
		return "Não há espaço para essa magia."
	if get_slots_left(slot) == 0:
		return "Os espaços de nível %d acabaram." % slot
	return ""


func get_level() -> int:
	return _sheet.level


## Modificador do atributo com que conjura a magia. O truque da raça usa o atributo dela.
func get_modifier(spell: Spell) -> int:
	return _sheet.get_modifier(get_attribute(spell))


func get_attribute(spell: Spell) -> String:
	if spell.id == race_cantrip and spell.id not in cantrips:
		return _sheet.race.cantrip_attribute
	return _get_table().attribute


func get_attack_bonus(spell: Spell) -> int:
	return _sheet.get_proficiency_bonus() + get_modifier(spell)


## Dificuldade para resistir às magias.
func get_difficulty(spell: Spell) -> int:
	return BASE_DIFFICULTY + get_attack_bonus(spell)


## Dados de uma cura com certo espaço, já com o atributo e o domínio.
func get_healing_dice(spell: Spell, effect: Dictionary, slot: int) -> String:
	var dice := spell.get_dice(effect.heal, effect.higher, slot, _sheet.level)
	var bonus := get_modifier(spell) if effect.modifier else 0
	if _sheet.growth.has("disciple_of_life") and not spell.is_cantrip():
		bonus += _LIFE_BONUS + slot
	return add_modifier(dice, bonus)


static func get_temporary_dice(spell: Spell, effect: Dictionary, slot: int) -> String:
	return add_modifier(effect.temporary, effect.higher_amount * (slot - spell.level))


## Campos de `Boons` do bônus de uma magia.
static func get_grant(spell: Spell, effect: Dictionary, slot: int) -> Dictionary:
	var fields: Dictionary = effect.grant.duplicate()
	fields.hit_points += effect.higher_amount * (slot - spell.level)
	return fields


## De onde vem o bônus de uma magia, para saber quando ele acaba.
static func create_origin(caster_id: String, spell: Spell, slot: int) -> Dictionary:
	return {
		"caster": caster_id, "spell": spell.id, "level": slot, "duration": spell.duration,
		"concentration": spell.needs_concentration,
	}


## Dados com mais um ajuste, como "1d8+3".
static func add_modifier(dice: String, modifier: int) -> String:
	var expression := DiceExpression.parse(dice)
	expression.modifier += modifier
	return str(expression)


## Dificuldade dos talentos que dependem da conjuração da classe.
func get_class_difficulty() -> int:
	return (
		BASE_DIFFICULTY + _sheet.get_proficiency_bonus()
		+ _sheet.get_modifier(_get_table().attribute)
	)


func to_dict() -> Dictionary:
	return {
		"cantrips": cantrips.duplicate(), "race_cantrip": race_cantrip, "book": book.duplicate(),
		"prepared": prepared.duplicate(), "can_change": can_change,
		"concentration": concentration.duplicate(), "spent": _spent.duplicate(),
	}


func load_dict(data: Dictionary) -> void:
	cantrips.assign(data.cantrips)
	race_cantrip = data.race_cantrip
	book.assign(data.book)
	prepared.assign(data.prepared)
	can_change = data.can_change
	concentration = data.concentration.duplicate()
	_spent.assign(data.spent)


func _get_table() -> Dictionary:
	return TalentCatalog.get_casting(_sheet.character_class.id)


func _get_slots() -> Array:
	return TalentCatalog.get_slots(_sheet.character_class.id, _sheet.level)

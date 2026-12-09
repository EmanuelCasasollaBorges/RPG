class_name CreatureMagic
extends Spellcasting
## Magias de uma criatura do catálogo, como no bloco de estatísticas do SRD: o nível de conjurador,
## a dificuldade, o bônus de ataque e os espaços já vêm prontos, sem ficha de personagem.
##
## O combate a usa como a de um herói. As magias não mudam, e os espaços voltam a cada luta.

var _casting: Dictionary
var _creature: Creature


func _init(creature: Creature) -> void:
	super(null)
	_creature = creature
	_casting = creature.spellcasting
	cantrips.assign(_casting.cantrips)
	prepared.assign(_casting.spells)
	can_change = false


func is_caster() -> bool:
	return true


func has_book() -> bool:
	return false


func list_always() -> Array[String]:
	return []


func get_prepared_limit() -> int:
	return prepared.size()


func list_choices() -> Array[Spell]:
	return []


func find_prepare_problem(_spell_id: String) -> String:
	return "Uma criatura não troca as magias."


func prepare_suggested() -> void:
	pass


## Como a de um herói, sem a armadura: o bloco de estatísticas já conta com ela.
func find_problem(spell: Spell, slot: int) -> String:
	if spell == null or not is_ready(spell.id):
		return "Essa magia não está preparada."
	if spell.is_cantrip():
		return "" if slot == 0 else "Um truque não gasta espaço."
	if slot < spell.level or get_max_slots(slot) == 0:
		return "Não há espaço para essa magia."
	if get_slots_left(slot) == 0:
		return "Os espaços de nível %d acabaram." % slot
	return ""


func get_level() -> int:
	return _casting.level


func get_modifier(_spell: Spell) -> int:
	return _creature.get_modifier(_casting.attribute)


func get_attribute(_spell: Spell) -> String:
	return _casting.attribute


func get_attack_bonus(_spell: Spell) -> int:
	return _casting.bonus


func get_difficulty(_spell: Spell) -> int:
	return _casting.difficulty


func get_healing_dice(spell: Spell, effect: Dictionary, slot: int) -> String:
	var dice := spell.get_dice(effect.heal, effect.higher, slot, get_level())
	return add_modifier(dice, get_modifier(spell) if effect.modifier else 0)


func get_class_difficulty() -> int:
	return _casting.difficulty


func _get_table() -> Dictionary:
	return {"attribute": _casting.attribute}


func _get_slots() -> Array:
	return _casting.slots

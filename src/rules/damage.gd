class_name Damage
extends RefCounted
## Dano causado, antes das defesas de quem o recebe.

const ACID := "acid"
const BLUDGEONING := "bludgeoning"
const COLD := "cold"
const FIRE := "fire"
const FORCE := "force"
const LIGHTNING := "lightning"
const NECROTIC := "necrotic"
const PIERCING := "piercing"
const POISON := "poison"
const PSYCHIC := "psychic"
const RADIANT := "radiant"
const SLASHING := "slashing"
const THUNDER := "thunder"

const ALL: Array[String] = [
	ACID, BLUDGEONING, COLD, FIRE, FORCE, LIGHTNING, NECROTIC, PIERCING, POISON, PSYCHIC, RADIANT,
	SLASHING, THUNDER,
]
const NAMES: Dictionary[String, String] = {
	ACID: "ácido",
	BLUDGEONING: "contundente",
	COLD: "gelo",
	FIRE: "fogo",
	FORCE: "energia",
	LIGHTNING: "raio",
	NECROTIC: "necrótico",
	PIERCING: "perfurante",
	POISON: "veneno",
	PSYCHIC: "psíquico",
	RADIANT: "radiante",
	SLASHING: "cortante",
	THUNDER: "trovão",
}

var amount: int:
	get:
		return _amount
var type: String:
	get:
		return _type
var is_critical: bool:
	get:
		return _is_critical

var _amount: int
var _type: String
var _is_critical: bool


## Um redutor pode zerar o dano, mas não o torna negativo.
func _init(damage_amount: int, damage_type: String, from_critical := false) -> void:
	assert(NAMES.has(damage_type), "Tipo de dano desconhecido: %s" % damage_type)
	_amount = maxi(damage_amount, 0)
	_type = damage_type
	_is_critical = from_critical

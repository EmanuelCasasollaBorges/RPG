class_name BattleFixture
extends RefCounted
## Luta de teste em uma arena desenhada com letras, com dados combinados.
##
## `.` é livre; `#`, parede; `T`, tronco; `o`, pedra baixa; `~`, água; `,`, terreno difícil. De `1`
## a `4` ficam os heróis. As outras letras minúsculas são criaturas, conforme `CREATURES`.

const CREATURES: Dictionary[String, String] = {
	"g": "goblin", "w": "wolf", "s": "skeleton", "r": "giant_rat", "b": "bandit", "x": "orc",
	"h": "hobgoblin", "u": "bugbear", "v": "worg", "d": "dire_wolf", "z": "zombie", "c": "cultist",
	"a": "acolyte", "f": "cult_fanatic", "k": "thug", "e": "scout", "q": "ogre",
}
## Fatos que não precisam de uma frase no registro: já se veem no mapa ou nos painéis.
const SILENT_FACTS: Array[String] = [
	"battle_started", "initiative_rolled", "turn_started", "turn_ended", "moved", "condition_removed",
	"battle_ended", "ambush_rolled", "reaction_offered", "geared", "acted", "zone_changed",
	"weapon_moved", "effect_added",
]

var battle: Battle
var dice := LoadedDice.new()
## Tudo o que a luta contou.
var facts: Array[Dictionary] = []


## `heroes` são as fichas, na ordem dos números do desenho. Com `level`, todos chegam a ele com as
## escolhas sugeridas; com 0, não têm nem os talentos do primeiro.
func _init(drawing: Array[String], heroes: Array[CharacterSheet] = [], level := 0) -> void:
	var grid := BattleGrid.new(Rect2i(0, 0, drawing[0].length(), drawing.size()))
	battle = Battle.new("teste", grid, DiceRoller.new(dice))
	# A própria lista recebe os fatos: uma função daqui prenderia a luta e a fixture uma à outra.
	battle.happened.connect(facts.append)
	var counts: Dictionary[String, int] = {}
	var found: Dictionary[int, Vector2i] = {}
	for y in drawing.size():
		for x in drawing[y].length():
			var cell := Vector2i(x, y)
			var mark := drawing[y][x]
			match mark:
				"#":
					grid.block(cell)
				"T":
					grid.block(cell, BattleGrid.Cover.THREE_QUARTERS)
				"o":
					grid.block(cell, BattleGrid.Cover.HALF)
				"~":
					grid.block(cell, BattleGrid.Cover.NONE)
				",":
					grid.set_difficult(cell)
				_ when mark.is_valid_int():
					found[mark.to_int() - 1] = cell
				_ when CREATURES.has(mark):
					counts[mark] = counts.get(mark, 0) + 1
					var enemy := Combatant.from_creature(CREATURES[mark], counts[mark])
					enemy.cell = cell
					battle.add(enemy)
	for index in heroes.size():
		var hero := create_hero(index, heroes[index], level)
		hero.cell = found[index]
		battle.add(hero)


## Herói com o equipamento inicial da classe, sem jogador: reage sozinho.
static func create_hero(index: int, sheet: CharacterSheet, level := 0) -> Combatant:
	var state := Hero.new(sheet)
	if level > 0:
		sheet.experience = Progression.get_experience_for(level)
		state.grow_alone()
	var hero := Combatant.from_hero(
		index, sheet, state.vitality, state.pack, state.magic, state.talent_uses
	)
	hero.player = Combatant.NO_PLAYER
	return hero


## Começa a luta com todos na ordem dada. Os dados seguintes são os de `then`.
func start(order: Array[String], then: Array[int] = [10]) -> void:
	var values: Array[int] = []
	for combatant in battle.get_all():
		var bonus := combatant.create_initiative().get_total_modifier()
		values.append(20 - order.find(combatant.id) * 2 - bonus)
	dice.load_values(values + ([10] as Array[int]))
	battle.start()
	dice.load_values(then)
	facts.clear()


func find(id: String) -> Combatant:
	return battle.find(id)


func list(what: String) -> Array[Dictionary]:
	return facts.filter(func(fact: Dictionary) -> bool: return fact.what == what)


func last(what: String) -> Dictionary:
	var found := list(what)
	return {} if found.is_empty() else found[-1]


func has(what: String) -> bool:
	return not list(what).is_empty()


## Fatos sem frase no registro, ou com uma mal formada.
func list_bad_sentences() -> Array[String]:
	var problems: Array[String] = []
	for fact in facts:
		var line := BattleTexts.describe(battle, fact)
		if line.is_empty() and fact.what not in SILENT_FACTS:
			problems.append("sem frase: %s" % [fact])
		if "%" in line or "<null>" in line or "  " in line:
			problems.append("frase incompleta: %s" % line)
	return problems


## Executa com dados combinados e retorna o motivo de uma recusa.
func play(command: Dictionary, values: Array[int] = []) -> String:
	if not values.is_empty():
		dice.load_values(values)
	return battle.execute(command)


## Encerra os turnos até ser a vez de alguém.
func pass_to(id: String) -> void:
	for _turn in 60:
		if battle.get_current() == null or battle.get_current().id == id:
			return
		var is_dying := battle.get_current().vitality.is_dying
		battle.execute({"do": "death_save" if is_dying else "end_turn"})

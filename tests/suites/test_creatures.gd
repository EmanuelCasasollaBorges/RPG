extends TestSuite
## Catálogo de criaturas: estatísticas do SRD 5.1, arte e recusa de dados errados.

## Classe de armadura, vida, deslocamento, experiência, bônus e dano do primeiro ataque.
const EXPECTED: Dictionary[String, Array] = {
	"goblin": [15, 7, 30, 50, 4, "1d6+2"],
	"wolf": [13, 11, 40, 50, 4, "2d4+2"],
	"skeleton": [13, 13, 30, 50, 4, "1d6+2"],
	"giant_rat": [12, 7, 30, 25, 4, "1d4+2"],
	"bandit": [12, 11, 30, 25, 3, "1d6+1"],
	"orc": [13, 15, 30, 100, 5, "1d12+3"],
	"hobgoblin": [18, 11, 30, 100, 3, "1d8+1"],
	"bugbear": [16, 27, 30, 200, 4, "2d8+2"],
	"worg": [13, 26, 50, 100, 5, "2d6+3"],
	"dire_wolf": [14, 37, 50, 200, 5, "2d6+3"],
	"zombie": [8, 22, 20, 50, 3, "1d6+1"],
	"cultist": [12, 9, 30, 25, 3, "1d6+1"],
	"acolyte": [10, 9, 30, 50, 2, "1d4"],
	"cult_fanatic": [13, 33, 30, 450, 4, "1d4+2"],
	"thug": [11, 32, 30, 100, 4, "1d6+2"],
	"scout": [13, 16, 30, 100, 4, "1d6+2"],
	"ogre": [11, 59, 40, 450, 6, "2d8+4"],
}


func test_statistics_match_the_srd() -> void:
	for id in EXPECTED:
		var creature := CreatureCatalog.find(id)
		check(creature != null, "existe '%s'" % id)
		if creature == null:
			continue
		var attack: Dictionary = creature.attacks[0]
		var values := [
			creature.armor_class, creature.hit_points, creature.speed, creature.experience,
			attack.bonus, attack.damage,
		]
		check(values == EXPECTED[id], "%s: %s" % [id, values])


## A vida de cada uma é a média dos dados de vida, como no livro.
func test_hit_points_are_the_average_of_the_hit_dice() -> void:
	var elements := JsonCatalog.new().load_from(CreatureCatalog.DIRECTORY, CreatureSchema.CREATURE)
	for id: String in elements:
		var dice := DiceExpression.parse(elements[id].hit_dice)
		var average := floori(dice.count * (dice.sides + 1) / 2.0) + dice.modifier
		check(elements[id].hit_points == average, "%s: %d" % [id, average])


## Nada no ataque foge da conta: proficiência e o mesmo atributo, Força ou Destreza, no acerto e no
## dano. Uma besta usa a Destreza mesmo de quem é mais forte.
func test_attack_bonuses_come_from_the_attributes() -> void:
	for id in CreatureCatalog.get_ids():
		var creature := CreatureCatalog.find(id)
		var modifiers := [
			creature.get_modifier(Attributes.STRENGTH), creature.get_modifier(Attributes.DEXTERITY)
		]
		for attack: Dictionary in creature.attacks:
			var modifier := DiceExpression.parse(attack.damage).modifier
			check(modifier in modifiers, "%s: dano de %s" % [id, attack.name])
			check(attack.bonus == modifier + 2, "%s: %s" % [id, attack.name])


func test_special_defenses() -> void:
	var skeleton := CreatureCatalog.find("skeleton").create_defenses()
	check(skeleton.vulnerabilities == [Damage.BLUDGEONING], "esqueleto contra contusão")
	check(skeleton.immunities == [Damage.POISON], "esqueleto contra veneno")
	check(CreatureCatalog.find("wolf").has_trait("pack_tactics"), "matilha")
	check(CreatureCatalog.find("goblin").get_skill_bonus(Skills.STEALTH) == 6, "goblin furtivo")


func test_every_behavior_is_used() -> void:
	var used := CreatureCatalog.get_ids().map(
		func(id: String) -> String: return CreatureCatalog.find(id).behavior
	)
	for behavior in CreatureSchema.BEHAVIORS:
		check(behavior in used, "alguém luta como '%s'" % behavior)


func test_art_has_every_frame() -> void:
	for id in CreatureCatalog.get_ids():
		var creature := CreatureCatalog.find(id)
		var sheet: Texture2D = load(creature.get_sheet_path())
		var frame := Vector2i(creature.art.frame[0], creature.art.frame[1])
		check(sheet.get_height() == frame.y * 4, "%s: quatro direções" % id)
		for animation: String in ["walk", "rest", "attack", "fall", "shoot"]:
			var frames: Array = creature.art[animation]
			if not frames.is_empty():
				var last: int = frames[0] + frames[1]
				check(last * frame.x <= sheet.get_width(), "%s: %s" % [id, animation])
		var shoots := creature.attacks.any(
			func(attack: Dictionary) -> bool: return not attack.range.is_empty()
		)
		# A folha do orc não tem tiro: ele arremessa com o golpe comum.
		var has_shot: bool = not creature.art.shoot.is_empty() or creature.art.sheet == "orc"
		check(not shoots or has_shot, "%s: tiro" % id)


## As camadas de um herói são irmãs, de trás para a frente. Soltas na folha, sem um pai em comum, o
## cabelo já saiu atrás da cabeça.
func test_hero_layers_are_drawn_in_order() -> void:
	var layers := CharacterLayers.new("res://assets/characters", 11)
	add_child(layers)
	var root := layers.get_child(0)
	check(layers.get_child_count() == 1 and root is Node2D, "um pai em comum")
	var order: Array = []
	for layer: String in ["outfit_back", "body", "head", "beard", "hair", "outfit_front"]:
		check(layers._sprites[layer].get_parent() == root, "%s" % layer)
		order.append(layers._sprites[layer].get_index())
	var sorted := order.duplicate()
	sorted.sort()
	check(order == sorted, "de trás para a frente: %s" % [order])
	layers.free()


func test_bad_data_is_refused() -> void:
	var good: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(CreatureCatalog.DIRECTORY.path_join("wolf.json"))
	)
	check(_read(good).is_empty(), "o arquivo do lobo é aceito")
	for change: Array in [
		["size", "gigante"], ["armor_class", 0], ["hit_dice", "muitos"], ["behavior", "bravo"],
		["attributes", {"força": 10}], ["traits", ["voar"]], ["surpresa", true],
	]:
		var bad := good.duplicate(true)
		bad[change[0]] = change[1]
		check(not _read(bad).is_empty(), "recusa '%s' errado" % change[0])
	good.erase("attacks")
	check(not _read(good).is_empty(), "recusa sem ataques")


func _read(data: Dictionary) -> Array[String]:
	var reader := SchemaReader.new()
	reader.read(data, CreatureSchema.CREATURE, "teste")
	return reader.problems

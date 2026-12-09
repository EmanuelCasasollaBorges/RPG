class_name BattleStage
extends Node2D
## Apresenta uma luta no mapa: pede um comando a quem está na vez e mostra, na ordem, cada fato que
## a `Battle` contou.
##
## Não decide nada das regras. Com `is_instant`, usado nos testes, nada espera por animação.

## Sem pausas nem animações.
static var is_instant := false
## Os heróis também são comandados pela inteligência, nos testes.
static var is_automatic := false

const _THINK_TIME := 0.35
const _TURN_TIME := 0.3
const _ROUND_TIME := 0.5
const _AFTER_HIT_TIME := 0.35
const _NOTE_TIME := 0.45
const _NOTES: Dictionary[String, String] = {
	"protected": "Proteção", "warded": "Proteção", "ignited": "Em chamas!",
	"unaffected": "Sem efeito", "protected_ally": "Proteção", "destroyed": "Destruição!",
	"revived": "De volta à vida!",
}
## Espaço acima de alguém, para a cabeça e a barra, e nos outros lados.
const _HEAD_ROOM := 48.0
const _ROOM := 24.0

var _battle: Battle
var _brain := BattleBrain.new()
var _bodies: EncounterBodies
var _fighters: Dictionary[String, Fighter] = {}
## Fatos à espera de aparecer na tela.
var _facts: Array[Dictionary] = []
var _cursor: Variant = null
## Encontros que o mestre já descreveu. Uma nova tentativa não os conta de novo.
var _described: Dictionary[String, bool] = {}

@onready var _grid_view: TacticalGrid = $TacticalGrid
@onready var _hud: BattleHud = $BattleHud
@onready var _scenery: SceneryFade = $SceneryFade
@onready var _magic: BattleMagicView = $MagicView
@onready var _sounds: BattleSounds = $Sounds


func _ready() -> void:
	_hud.highlight_changed.connect(_on_highlight_changed)
	set_process(false)


func _process(delta: float) -> void:
	var points: Array[Vector2] = []
	for id in _fighters:
		if _fighters[id].combatant.is_present():
			points.append(_fighters[id].body.global_position)
	if _cursor != null:
		points.append(BattleGround.to_position(_cursor))
	_scenery.reveal(points, delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _hud.is_asking() or event is not InputEventMouse:
		return
	var click := event as InputEventMouseButton
	var is_click := click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	if is_click or event is InputEventMouseMotion:
		_hud.point_at(BattleGround.to_cell(get_global_mouse_position()), is_click)


func get_hud() -> BattleHud:
	return _hud


func get_battle() -> Battle:
	return _battle


## Retângulo do mapa que interessa agora, para a câmera.
func get_area() -> Rect2:
	var area := Rect2()
	for id in _fighters:
		var fighter := _fighters[id]
		if fighter.combatant.is_present() or area.size == Vector2.ZERO:
			var point := Rect2(fighter.body.global_position, Vector2.ZERO)
			area = point if area == Rect2() else area.merge(point)
	if _cursor != null:
		area = area.expand(BattleGround.to_position(_cursor))
	return area.grow_individual(_ROOM, _HEAD_ROOM, _ROOM, _ROOM)


## Luta em `map` até o fim e retorna um dos resultados da `Battle`. `characters` são os corpos dos heróis,
## pela vaga, e `bodies`, os dos inimigos.
func play(
	battle: Battle, encounter: Dictionary, difficulty: String, map: GameMap,
	characters: Dictionary[int, PlayerCharacter], bodies: EncounterBodies
) -> String:
	_battle = battle
	_bodies = bodies
	_brain.difficulty = difficulty
	_facts.clear()
	_fighters.clear()
	_battle.happened.connect(_facts.append)
	_hud.open(battle)
	_add_fighters(characters)
	_grid_view.open(battle.grid)
	_scenery.open(map)
	_magic.open(battle, _fighters)
	_magic.refresh()
	set_process(true)
	GameEvents.publish(GameEvent.BATTLE_STARTED, {
		"encounter": encounter.id, "enemies": _list_enemy_names()
	})
	if not is_instant:
		_hud.announce(encounter.name, 1.3)
		if not _described.has(encounter.id):
			_described[encounter.id] = true
			_hud.narrate(encounter.description, encounter.voice)
		_sounds.show_alert(_fighters.values())
		await _take_places()
	_battle.start()
	await _run()
	_battle.happened.disconnect(_facts.append)
	_hud.finish()
	GameEvents.publish(GameEvent.BATTLE_ENDED, {
		"encounter": encounter.id, "outcome": battle.outcome, "rounds": battle.round_number
	})
	return battle.outcome


## Tira da tela o que é da luta. Os corpos continuam onde ficaram.
func close() -> void:
	_hud.close()
	_magic.close()
	_fighters.clear()
	_battle = null
	_grid_view.close()
	set_process(false)
	_scenery.close()
	_cursor = null


func _add_fighters(characters: Dictionary[int, PlayerCharacter]) -> void:
	var index := 0
	for combatant in _battle.get_all():
		if combatant.is_hero():
			var character := characters[combatant.player]
			_add_fighter(Fighter.new(combatant, character, character.visual))
		else:
			var body := _bodies.bodies[index]
			body.show_ring(true)
			_add_fighter(Fighter.new(combatant, body, body.visual))
			index += 1


func _add_fighter(fighter: Fighter) -> void:
	_fighters[fighter.combatant.id] = fighter
	_hud.add_fighter(fighter.combatant, fighter.visual)
	if is_instant:
		fighter.jump_to(fighter.get_place())


func _list_enemy_names() -> Array:
	return _battle.get_all().filter(
		func(one: Combatant) -> bool: return not one.is_hero()
	).map(func(one: Combatant) -> String: return one.name)


## Cada um vai para a sua casa e olha para o adversário mais próximo.
func _take_places() -> void:
	for fighter: Fighter in _fighters.values():
		fighter.walk_to(fighter.get_place())
	await _wait(0.8)
	for fighter: Fighter in _fighters.values():
		var nearest := Vector2.INF
		for other in _battle.get_opponents(fighter.combatant):
			var offset := _fighters[other.id].body.global_position - fighter.body.global_position
			if offset.length() < nearest.length():
				nearest = offset
		fighter.visual.face_toward(nearest)
	await _wait(0.7)


func _run() -> void:
	while true:
		while not _facts.is_empty():
			await _show(_facts.pop_front())
		match _battle.phase:
			Battle.Phase.ENDED:
				return
			Battle.Phase.REACTION:
				_battle.answer_reaction(await _ask_reaction())
			_:
				var problem := _battle.execute(await _choose_command())
				if not problem.is_empty():
					# Não deve acontecer. Passar a vez é melhor do que travar a luta.
					push_error("Comando recusado: %s" % problem)
					_battle.execute({
						"do": "death_save" if _battle.get_current().vitality.is_dying else "end_turn"
					})


func _choose_command() -> Dictionary:
	var actor := _battle.get_current()
	if actor.player != Combatant.NO_PLAYER and not is_automatic:
		_hud.ask(actor)
		return await _hud.command_chosen
	var command := _brain.choose(_battle)
	if command.do != "end_turn":
		await _wait(_THINK_TIME)
	return command


func _ask_reaction() -> bool:
	if is_automatic:
		return true
	_hud.ask_reaction()
	return await _hud.reaction_answered


## Mostra um fato e só volta quando o próximo puder aparecer.
func _show(fact: Dictionary) -> void:
	_publish(fact)
	_hud.add_to_log(BattleTexts.describe(_battle, fact))
	_magic.refresh()
	var fighter: Fighter = _fighters.get(fact.get("combatant", ""))
	match fact.what:
		"battle_started":
			_hud.show_order(fact.order)
		"ambushed":
			if not is_instant:
				_hud.announce("Emboscada!")
			for id: String in fact.surprised:
				_hud.float_text(id, "Surpresa!", FighterTags.CRITICAL_COLOR)
			await _wait(1.2)
		"initiative_rolled":
			_hud.float_text(fact.combatant, "Iniciativa %d" % fact.roll.total, FighterTags.NOTE_COLOR, 22)
			await _wait(0.12)
		"round_started":
			_hud.show_round(fact.round)
			await _wait(_ROUND_TIME)
		"turn_started":
			_hud.show_turn(fighter.combatant)
			fighter.refresh()
			_hud.refresh(fighter.combatant)
			if is_instant:
				# Uma luta inteira em um só quadro encheria a fila de mensagens do Godot.
				await get_tree().process_frame
			await _wait(_TURN_TIME)
		"turn_skipped", "turn_ended":
			_hud.refresh(fighter.combatant)
		"moved":
			if is_instant:
				fighter.jump_to(BattleGround.to_position(fact.path[-1], fighter.combatant.size))
			else:
				await fighter.walk(fact.path)
		"attacked":
			await _show_attack(fighter, _fighters[fact.target], fact)
		"damaged":
			await _show_damage(fighter, fact)
		"healed":
			_hud.show_points(fact.combatant, fact.hit_points)
			_hud.float_text(fact.combatant, "+%d" % fact.amount, FighterTags.HEAL_COLOR, 34)
			fighter.flash(true)
			fighter.refresh()
			await _wait(_AFTER_HIT_TIME)
		"fell":
			fighter.refresh()
			_sounds.show_fall(fighter)
			_hud.refresh(fighter.combatant)
			await _wait(_NOTE_TIME)
		"died":
			await _show_death(fighter)
		"death_save_rolled":
			await _show_death_save(fighter, fact)
		"death_save_changed", "stabilized":
			_hud.refresh(fighter.combatant)
			await _wait(_NOTE_TIME)
		"saved":
			await _show_save(fighter, fact)
		"checked", "ambush_rolled":
			await _show_check(fighter, fact)
		"condition_added":
			_hud.float_text(fact.combatant, Conditions.NAMES[fact.condition], FighterTags.NOTE_COLOR, 24)
			fighter.refresh()
			_hud.refresh(fighter.combatant)
			await _wait(_NOTE_TIME)
		"condition_removed":
			fighter.refresh()
			_hud.refresh(fighter.combatant)
		"acted":
			_hud.float_text(
				fact.combatant, BattleActions.ACTIONS[fact.action], FighterTags.NOTE_COLOR, 24
			)
			_hud.refresh(fighter.combatant)
			await _wait(_NOTE_TIME)
		"geared":
			fighter.show_gear()
			AudioManager.play_at("draw", fighter.body.global_position)
			_hud.refresh(fighter.combatant)
		"item_used":
			WorldSounds.play_item(fact.item, "use")
			_hud.float_text(fact.combatant, fact.name, FighterTags.NOTE_COLOR, 24)
			_hud.refresh(fighter.combatant)
			await _wait(_NOTE_TIME)
		"cast":
			_hud.float_text(fact.combatant, fact.name, FighterTags.NOTE_COLOR, 24)
			_hud.refresh(fighter.combatant)
			fighter.refresh()
			await _magic.show_cast(fact)
		"talent_used":
			_hud.float_text(fact.combatant, fact.name, FighterTags.NOTE_COLOR, 24)
			_hud.refresh(fighter.combatant)
			_magic.show_talent(fact)
			await _wait(_NOTE_TIME)
		"spared":
			for id: String in fact.targets:
				_hud.float_text(id, "0", FighterTags.HEAL_COLOR, 24)
			await _wait(_NOTE_TIME)
		"effect_added", "effect_ended":
			_hud.show_points(
				fact.combatant, fact.hit_points, fighter.combatant.vitality.temporary_hit_points
			)
			fighter.refresh()
			_hud.refresh(fighter.combatant)
			# O nome de uma magia já apareceu em quem a conjurou.
			if fact.what == "effect_added" and fact.spell.is_empty():
				_hud.float_text(fact.combatant, fact.name, FighterTags.NOTE_COLOR, 24)
				await _wait(_NOTE_TIME)
		"concentration_ended":
			_hud.float_text(fact.combatant, "Fim da concentração", FighterTags.NOTE_COLOR, 22)
			AudioManager.play_at("concentration_end", fighter.body.global_position)
			_hud.refresh(fighter.combatant)
			await _wait(_NOTE_TIME)
		"zone_changed":
			_magic.show_zone(fact)
		"zone_ended":
			_magic.end_zone(fact)
		"weapon_moved":
			await _magic.move_weapon(fact)
		"weapon_ended":
			_magic.end_weapon(fact)
		"pushed":
			await _magic.show_push(fighter, fact)
		"teleported":
			await _magic.show_teleport(fighter, fact)
		"revived":
			fighter.jump_to(BattleGround.to_position(fact.cell, fighter.combatant.size))
			fighter.refresh()
			_hud.show_points(fact.combatant, fact.hit_points)
			_hud.float_text(fact.combatant, _NOTES[fact.what], FighterTags.HEAL_COLOR, 28)
			await _wait(_AFTER_HIT_TIME)
		"destroyed":
			_magic.show_destruction(fighter)
			_hud.float_text(fact.combatant, _NOTES[fact.what], FighterTags.CRITICAL_COLOR, 28)
			await _wait(_NOTE_TIME)
		"protected", "warded", "ignited", "unaffected", "protected_ally":
			_hud.float_text(fact.combatant, _NOTES[fact.what], FighterTags.NOTE_COLOR, 24)
			_hud.refresh(fighter.combatant)
			await _wait(_NOTE_TIME)
		"revealed":
			fighter.refresh()
			_hud.refresh(fighter.combatant)
		"left":
			fighter.vanish()
			_hud.remove_fighter(fact.combatant)
			await _wait(_NOTE_TIME)
		"surrendered":
			_hud.float_text(fact.combatant, "Rende-se", FighterTags.NOTE_COLOR, 24)
			await _wait(_NOTE_TIME)
			fighter.vanish()
			_hud.remove_fighter(fact.combatant)
		"trait_used":
			_hud.float_text(fact.combatant, fact.name, FighterTags.NOTE_COLOR, 24)
			await _wait(_NOTE_TIME)
		"clung":
			fighter.refresh()
			_hud.refresh(fighter.combatant)
			_hud.float_text(fact.combatant, "De pé!", FighterTags.CRITICAL_COLOR, 24)
			await _wait(_NOTE_TIME)
		"reinforcements_arrived":
			await _bring_reinforcements(fact)


func _show_attack(attacker: Fighter, target: Fighter, fact: Dictionary) -> void:
	attacker.refresh()
	_hud.refresh(attacker.combatant)
	if is_instant:
		return
	var point := target.body.global_position
	var verdict := "Errou"
	if fact.is_critical:
		verdict = "Acerto crítico!"
	elif fact.hits:
		verdict = "Acertou"
	attacker.face(point)
	await _hud.show_roll(
		"%s contra CA %d" % [fact.strike, fact.armor_class], fact.roll, attacker.combatant, verdict,
		fact.hits
	)
	if not fact.spell.is_empty():
		await _magic.show_attack(fact)
	else:
		_sounds.show_strike(attacker, fact)
		await attacker.strike(point, fact.art, fact.is_ranged)
	if fact.is_ranged and fact.spell.is_empty():
		_sounds.show_shot(attacker, fact)
		await Projectile.fly(_bodies, fact.projectile, attacker.body.global_position, point)
	_sounds.show_result(target, fact)
	if fact.is_critical:
		_magic.show_critical(fact)
		_hud.float_text(target.combatant.id, "Crítico!", FighterTags.CRITICAL_COLOR, 36)
	elif not fact.hits:
		_hud.float_text(target.combatant.id, "Errou", FighterTags.NOTE_COLOR, 26)
		await _wait(_AFTER_HIT_TIME)


func _show_damage(fighter: Fighter, fact: Dictionary) -> void:
	_hud.show_points(fact.combatant, fact.hit_points, fact.temporary)
	_hud.refresh(fighter.combatant)
	if is_instant:
		return
	if fact.amount == 0:
		_hud.float_text(
			fact.combatant, "Imune" if fact.rolled > 0 else "0", FighterTags.NOTE_COLOR, 26
		)
	else:
		_hud.float_text(
			fact.combatant, str(fact.amount), FighterTags.DAMAGE_COLOR, 44 if fact.is_critical else 36
		)
		fighter.flash()
		_sounds.show_hurt(fighter, fact)
	await _wait(_AFTER_HIT_TIME)


func _show_death(fighter: Fighter) -> void:
	if not fighter.visual.is_down():
		_sounds.show_fall(fighter)
	_sounds.show_death(fighter)
	fighter.refresh()
	_hud.refresh(fighter.combatant)
	await _wait(0.7)
	if not fighter.combatant.is_hero():
		fighter.vanish()
		_hud.remove_fighter(fighter.combatant.id)


func _show_death_save(fighter: Fighter, fact: Dictionary) -> void:
	if not is_instant:
		await _hud.show_roll(
			"Resistência contra a morte", fact.roll, fighter.combatant,
			"Sucesso" if fact.roll.is_success else "Falha", fact.roll.is_success
		)
	_hud.refresh(fighter.combatant)
	await _wait(_NOTE_TIME)


func _show_save(fighter: Fighter, fact: Dictionary) -> void:
	if is_instant:
		return
	if not fact.roll.is_empty():
		await _hud.show_roll(
			"%s contra %d" % [Attributes.NAMES[fact.attribute], fact.difficulty], fact.roll,
			fighter.combatant, "Resistiu" if fact.passed else "Não resistiu", fact.passed
		)
	_hud.float_text(
		fact.combatant, "Resistiu" if fact.passed else "Não resistiu", FighterTags.NOTE_COLOR, 24
	)
	await _wait(_NOTE_TIME)


func _show_check(fighter: Fighter, fact: Dictionary) -> void:
	fighter.refresh()
	_hud.refresh(fighter.combatant)
	if is_instant or fact.what == "ambush_rolled":
		return
	await _hud.show_roll(
		BattleTexts.get_check_name(fact), fact.roll, fighter.combatant,
		"Conseguiu" if fact.passed else "Falhou", fact.passed
	)
	await _wait(_NOTE_TIME)


func _bring_reinforcements(fact: Dictionary) -> void:
	for id: String in fact.combatants:
		var combatant := _battle.find(id)
		var body := _bodies.add_late(
			combatant.creature, BattleGround.to_position(combatant.cell, combatant.size)
		)
		body.show_ring(true)
		_add_fighter(Fighter.new(combatant, body, body.visual))
	_hud.show_order(fact.order)
	if not is_instant:
		_hud.announce("Reforços!")
		var arrived: Array[Fighter] = []
		arrived.assign(fact.combatants.map(func(id: String) -> Fighter: return _fighters[id]))
		_sounds.show_alert(arrived)
	await _wait(1.2)


## O que a música, os sons, o mestre e as dicas podem querer saber, quando aparece na tela.
func _publish(fact: Dictionary) -> void:
	var name := ""
	var player := Combatant.NO_PLAYER
	if fact.has("combatant"):
		name = _battle.find(fact.combatant).name
		player = _battle.find(fact.combatant).player
	_publish_moment(fact, player)
	match fact.what:
		"turn_started":
			GameEvents.publish(GameEvent.BATTLE_TURN_STARTED, {
				"name": name, "player": player, "round": fact.round
			})
		"attacked":
			GameEvents.publish(GameEvent.BATTLE_ATTACKED, {
				"name": name, "target": _battle.find(fact.target).name, "attack": fact.strike,
				"is_ranged": fact.is_ranged, "hits": fact.hits, "is_critical": fact.is_critical,
			})
		"damaged":
			GameEvents.publish(GameEvent.BATTLE_DAMAGED, {
				"name": name, "amount": fact.amount, "types": fact.types
			})
		"healed":
			GameEvents.publish(GameEvent.BATTLE_HEALED, {"name": name, "amount": fact.amount})
		"cast":
			GameEvents.publish(GameEvent.BATTLE_CAST, {
				"name": name, "player": player, "spell": fact.spell
			})
		"talent_used":
			GameEvents.publish(GameEvent.BATTLE_TALENT_USED, {
				"name": name, "player": player, "talent": fact.talent
			})
		"fell", "died":
			GameEvents.publish(GameEvent.BATTLE_FALLEN, {
				"name": name, "player": player, "is_dead": fact.what == "died"
			})


## Os fatos que as dicas explicam.
func _publish_moment(fact: Dictionary, player: int) -> void:
	var detail := ""
	var target_player := Combatant.NO_PLAYER
	match fact.what:
		"attacked":
			target_player = _battle.find(fact.target).player
			if fact.is_critical:
				detail = "critical"
			elif fact.cover != BattleGrid.Cover.NONE:
				detail = "cover"
		"acted":
			detail = fact.action
		"cast":
			detail = fact.spell
		"item_used":
			detail = fact.item
		"damaged", "fell", "reaction_offered":
			pass
		_:
			return
	GameEvents.publish(GameEvent.BATTLE_MOMENT, {
		"what": fact.what, "player": player, "target_player": target_player, "detail": detail
	})


func _wait(seconds: float) -> void:
	if not is_instant:
		await get_tree().create_timer(seconds, false).timeout


func _on_highlight_changed(highlight: Dictionary) -> void:
	_grid_view.show_highlight(highlight)
	_cursor = highlight.get("cursor")

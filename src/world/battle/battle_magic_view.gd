class_name BattleMagicView
extends Node2D
## Magias e talentos de uma luta, no mapa: quem conjura, o que voa, o que fica no chão e o que fica em
## volta de alguém.
##
## Só mostra. Com `BattleStage.is_instant`, nada espera.

const _CHARGE_TIME := 0.2
const _LANDING_TIME := 0.18
const _PUSH_SPEED := 260.0
const _WEAPON_SPEED := 300.0
const _WEAPON_ART := preload("res://assets/battle/projectiles/light_hammer.png")
const _WEAPON_HEIGHT := -18.0
const _CRITICAL_COLOR := Color("ffcf4a")
## O que se vê e se ouve de cada talento: um dos `SpellArt.IMPACTS`, a cor e o som. Os outros só têm o
## nome escrito.
const _TALENT_LOOKS: Dictionary[String, Array] = {
	"second_wind": ["healing", "8ff0a0", "healing"],
	"action_surge": ["arcane", "ff9a5a", "vigor"],
	"turn_undead": ["holy", "ffe27a", "holy"],
	"preserve_life": ["blessing", "8ff0a0", "blessing"],
}

var _battle: Battle
var _fighters: Dictionary[String, Fighter] = {}
var _zones: Dictionary[String, SpellZone] = {}
var _weapons: Dictionary[String, Sprite2D] = {}
## Para cada participante, o que está em volta dele, por tipo.
var _auras: Dictionary[String, Dictionary] = {}
var _time := 0.0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	for weapon: Sprite2D in _weapons.values():
		weapon.offset.y = sin(_time * 3.0) * 1.5
	for id in _auras:
		if _auras[id].has("blur") and _fighters.has(id):
			_fighters[id].visual.skew = sin(_time * 9.0) * 0.09


## `fighters` é o mesmo dicionário do palco, que muda durante a luta.
func open(battle: Battle, fighters: Dictionary[String, Fighter]) -> void:
	_battle = battle
	_fighters = fighters
	set_process(true)


func close() -> void:
	for id in _auras:
		if _fighters.has(id):
			_fighters[id].visual.skew = 0.0
		for aura: SpellAura in _auras[id].values():
			if is_instance_valid(aura):
				aura.queue_free()
	_auras.clear()
	_zones.clear()
	_weapons.clear()
	for child in get_children():
		child.queue_free()
	_fighters = {}
	_battle = null
	set_process(false)


## O gesto e o que a magia faz até chegar. Com um ataque, o resto vem em `show_attack`.
func show_cast(fact: Dictionary) -> void:
	if BattleStage.is_instant:
		return
	var spell := SpellCatalog.find(fact.spell)
	var color := SpellArt.get_color(spell)
	var caster := _fighters[fact.combatant]
	var aim := BattleGround.to_position(fact.cell)
	var from := caster.body.global_position
	if aim.distance_to(from) > 1.0:
		caster.face(aim)
	SpellArt.charge(self, color, from)
	SpellArt.sound(spell, "cast", from)
	await _wait(_CHARGE_TIME)
	await _wait(caster.visual.cast())
	if not fact.cells.is_empty():
		await _cover(spell, color, from, aim, fact.cells)
	elif spell.attack.is_empty() and not spell.has_effect("teleport"):
		await _land(spell, color, from, fact.targets)


## Um ataque com magia, depois da rolagem. Espera até chegar ao alvo.
func show_attack(fact: Dictionary) -> void:
	var spell := SpellCatalog.find(fact.spell)
	var color := SpellArt.get_color(spell)
	var target := _fighters[fact.target].body.global_position
	var weapon := _find_weapon(fact)
	if weapon != null:
		await _strike_with(weapon, target)
	elif not spell.look.projectile.is_empty():
		var from := _fighters[fact.combatant].body.global_position
		SpellArt.sound(spell, "fly", from)
		await SpellArt.fly(self, spell.look.projectile, color, from, target)
	if fact.hits:
		_burst(spell, color, target)


func show_critical(fact: Dictionary) -> void:
	var target := _fighters[fact.target].body.global_position
	SpellArt.burst(self, "arcane", _CRITICAL_COLOR, target, 1.4)


func show_talent(fact: Dictionary) -> void:
	if not BattleStage.is_instant and _TALENT_LOOKS.has(fact.talent):
		var look: Array = _TALENT_LOOKS[fact.talent]
		var point := _fighters[fact.combatant].body.global_position
		SpellArt.burst(self, look[0], Color(look[1] as String), point)
		AudioManager.play_at(look[2], point)


## A luz que acaba com um morto-vivo.
func show_destruction(fighter: Fighter) -> void:
	if not BattleStage.is_instant:
		SpellArt.burst(self, "holy", Color("ffe27a"), fighter.body.global_position)
		AudioManager.play_at("holy", fighter.body.global_position)


## Reage ao que mudou no chão.
func show_zone(fact: Dictionary) -> void:
	var zone: SpellZone = _zones.get(fact.zone)
	if zone == null:
		var spell := SpellCatalog.find(fact.spell)
		zone = SpellZone.new(spell.look.area, SpellArt.get_color(spell))
		_zones[fact.zone] = zone
		add_child(zone)
	zone.cover(fact.cells)


func end_zone(fact: Dictionary) -> void:
	if _zones.has(fact.zone):
		_zones[fact.zone].fade()
		_zones.erase(fact.zone)


## Faz a arma mágica aparecer, ou voar até a casa nova.
func move_weapon(fact: Dictionary) -> void:
	var place := BattleGround.to_position(fact.cell) + Vector2(0.0, _WEAPON_HEIGHT)
	var weapon: Sprite2D = _weapons.get(fact.weapon)
	if weapon == null:
		var spell := SpellCatalog.find(fact.spell)
		var color := SpellArt.get_color(spell)
		weapon = Sprite2D.new()
		weapon.texture = _WEAPON_ART
		weapon.material = SpellArt.create_tint(color)
		weapon.scale = Vector2.ONE * 2.0
		weapon.z_index = 2
		weapon.position = place
		weapon.set_meta("source", fact.source)
		_weapons[fact.weapon] = weapon
		add_child(weapon)
		if not BattleStage.is_instant:
			_burst(spell, color, BattleGround.to_position(fact.cell))
			await _wait(_LANDING_TIME)
	elif BattleStage.is_instant:
		weapon.position = place
	else:
		var tween := weapon.create_tween()
		tween.tween_property(
			weapon, "position", place, weapon.position.distance_to(place) / _WEAPON_SPEED
		)
		await tween.finished


func end_weapon(fact: Dictionary) -> void:
	if _weapons.has(fact.weapon):
		var weapon := _weapons[fact.weapon]
		_weapons.erase(fact.weapon)
		var tween := weapon.create_tween()
		tween.tween_property(weapon, "modulate:a", 0.0, 0.4)
		tween.tween_callback(weapon.queue_free)


func show_push(fighter: Fighter, fact: Dictionary) -> void:
	var place := BattleGround.to_position(fact.to, fighter.combatant.size)
	if BattleStage.is_instant:
		fighter.jump_to(place)
		return
	var tween := fighter.body.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(
		fighter.body, "global_position", place,
		fighter.body.global_position.distance_to(place) / _PUSH_SPEED
	).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await tween.finished


func show_teleport(fighter: Fighter, fact: Dictionary) -> void:
	var place := BattleGround.to_position(fact.to, fighter.combatant.size)
	if BattleStage.is_instant:
		fighter.jump_to(place)
		return
	var spell := SpellCatalog.find("misty_step")
	var color := SpellArt.get_color(spell)
	SpellArt.burst(self, "mist", color, fighter.body.global_position)
	fighter.visual.hide()
	await _wait(_LANDING_TIME)
	fighter.jump_to(place)
	_burst(spell, color, place)
	await _wait(_LANDING_TIME)
	fighter.visual.show()


## Deixa em volta de cada um só o que ainda dura.
func refresh() -> void:
	for id in _fighters:
		_refresh_auras(_fighters[id])


func _refresh_auras(fighter: Fighter) -> void:
	var id := fighter.combatant.id
	var current: Dictionary = _auras.get_or_add(id, {})
	var wanted: Dictionary[String, Color] = {}
	if fighter.combatant.is_present():
		for spell_id in BattleSpells.list_on(_battle, fighter.combatant):
			var spell := SpellCatalog.find(spell_id)
			if not spell.look.aura.is_empty():
				wanted[spell.look.aura] = SpellArt.get_color(spell)
	for kind: String in current.keys():
		if not wanted.has(kind):
			(current[kind] as SpellAura).fade()
			current.erase(kind)
			if kind == "blur":
				fighter.visual.skew = 0.0
	for kind in wanted:
		if not current.has(kind):
			var aura := SpellAura.create(kind, wanted[kind], fighter.combatant.size)
			current[kind] = aura
			fighter.body.add_child(aura)


## Cobre as casas a partir das mãos ou do centro da área.
func _cover(spell: Spell, color: Color, from: Vector2, aim: Vector2, cells: Array) -> void:
	var points: Array[Vector2] = []
	for cell: Vector2i in cells:
		points.append(BattleGround.to_position(cell))
	if not spell.look.projectile.is_empty():
		SpellArt.sound(spell, "fly", from)
		await SpellArt.fly(self, spell.look.projectile, color, from, aim)
	SpellArt.sound(spell, "area", aim)
	await SpellArt.cover(self, spell.look.area, color, points, aim if spell.distance > 0 else from)


func _land(spell: Spell, color: Color, from: Vector2, targets: Array) -> void:
	if not spell.look.projectile.is_empty():
		# Todos saem quase juntos. O último marca a hora de seguir.
		for index in targets.size():
			var to := _fighters[targets[index]].body.global_position
			if index == targets.size() - 1:
				await _fly_and_burst(spell, color, from, to)
			else:
				_fly_and_burst(spell, color, from, to)
				await _wait(0.12)
		return
	var reached: Array = []
	for id: String in targets:
		if id not in reached:
			reached.append(id)
			_burst(spell, color, _fighters[id].body.global_position)
	await _wait(_LANDING_TIME)


func _fly_and_burst(spell: Spell, color: Color, from: Vector2, to: Vector2) -> void:
	SpellArt.sound(spell, "fly", from)
	await SpellArt.fly(self, spell.look.projectile, color, from, to)
	_burst(spell, color, to)


## A magia atinge alguém.
func _burst(spell: Spell, color: Color, point: Vector2) -> void:
	SpellArt.burst(self, spell.look.impact, color, point)
	SpellArt.sound(spell, "impact", point)


## Arma mágica que faz este ataque, ou `null`.
func _find_weapon(fact: Dictionary) -> Sprite2D:
	if SpellCatalog.find(fact.spell).has_effect("weapon"):
		for weapon: Sprite2D in _weapons.values():
			if weapon.get_meta("source") == fact.combatant:
				return weapon
	return null


func _strike_with(weapon: Sprite2D, target: Vector2) -> void:
	var start := weapon.position
	var tween := weapon.create_tween()
	tween.tween_property(weapon, "rotation", -0.9, 0.16)
	tween.tween_property(weapon, "position", start.lerp(target + SpellArt.CHEST, 0.7), 0.1)
	tween.parallel().tween_property(weapon, "rotation", 1.1, 0.1)
	await tween.finished
	var back := weapon.create_tween()
	back.tween_property(weapon, "position", start, 0.3)
	back.parallel().tween_property(weapon, "rotation", 0.0, 0.3)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout

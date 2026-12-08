class_name MapMagic
extends Node2D
## A magia no mapa, fora das lutas: a luz que cada herói leva, o brilho dos objetos encantados e o que
## se vê quando alguém conjura.
##
## Só mostra. Quem decide se a magia acontece é a `Story`.

const _TORCH_SCENE := preload("res://src/world/light/torch.tscn")

## Todos enxergam um pouco no escuro. Quem leva uma luz ilumina para o grupo.
const _DIM_ENERGY := 0.4
const _DIM_SCALE := 1.5
const _BRIGHT_ENERGY := 0.85
## Perto de uma luz forte, a dos outros quase some, para o grupo reunido não virar um clarão.
const _OUTSHONE_ENERGY := 0.08
const _BRIGHT_SCALE := 3.2
## De dia ou dentro de casa, a luz mal se nota.
const _DAY_ENERGY := 0.22
const _FIRE_COLOR := Color(1.0, 0.78, 0.5)
const _FADE_DURATION := 0.5

const _HEALING_COLOR := Color("7be07a")
const _LEVEL_COLOR := Color("ffd65a")
const _SCHOOL_COLORS: Dictionary[String, Color] = {
	"abjuration": Color("7fb8ff"), "conjuration": Color("ffd166"), "divination": Color("d7e3f4"),
	"enchantment": Color("ff8fc7"), "evocation": Color("ff7a4d"), "illusion": Color("b48cff"),
	"necromancy": Color("8fd694"), "transmutation": Color("ffb05c"),
}

## Com uma janela na frente, o que aconteceu só aparece depois.
var is_on_hold := false:
	set(value):
		is_on_hold = value
		if not value:
			_play_waiting()

var _story: Story
var _party: Party
## Retorna os objetos que estão no mapa.
var _get_objects: Callable
## Cada brilho que espera, com `player`, `kind`, `color` e `sound`.
var _waiting: Array[Dictionary] = []
## O brilho de cada objeto. Some junto com o objeto, quando o grupo muda de mapa.
var _auras: Dictionary[String, SpellAura] = {}
## Intensidade, tamanho e cor da luz que cada um já tem, ou para a qual já está mudando.
var _lights: Dictionary[PlayerCharacter, Vector3] = {}


func setup(story: Story, party: Party, get_objects: Callable) -> void:
	_story = story
	_party = party
	_get_objects = get_objects
	GameEvents.published.connect(_on_event_published)


## Objetos que uma magia do jogador alcança, pela distância em pés.
func list_objects(player: int, feet: int) -> Array[Dictionary]:
	var character := _find_character(player)
	return [] if character == null else SpellReach.list_objects(character, _get_objects.call(), feet)


## Mostra o gesto e o que voa até o objeto, e só então pede a magia à história.
func cast_on_object(object_id: String, player: int, spell_id: String, slot: int) -> void:
	var caster := _find_character(player)
	var object := _find_object(object_id)
	if caster == null or object == null:
		return
	var spell := SpellCatalog.find(spell_id)
	var color := SpellArt.get_color(spell)
	var target := object.get_reach_point()
	caster.visual.face_toward(target - caster.global_position)
	SpellArt.charge(self, color, caster.global_position)
	SpellArt.sound(spell, "cast", caster.global_position)
	await get_tree().create_timer(0.35, false).timeout
	if not spell.look.projectile.is_empty():
		SpellArt.sound(spell, "fly", caster.global_position)
		await SpellArt.fly(self, spell.look.projectile, color, caster.global_position, target)
	_story.cast_on_object(object_id, player, spell_id, slot)


## Ajusta as luzes do grupo e o brilho dos objetos ao que a história diz agora.
func refresh(is_dark: bool) -> void:
	var lights := _party.get_characters().filter(func(character: PlayerCharacter) -> bool:
		return not _story.get_hero(character.slot.index).light.is_empty()
	).size()
	for character in _party.get_characters():
		_refresh_light(character, is_dark, lights)
	for object_id: String in _auras.keys():
		if not is_instance_valid(_auras[object_id]):
			_auras.erase(object_id)
		elif _story.get_aura(object_id).is_empty():
			_auras[object_id].fade()
			_auras.erase(object_id)
	for object: MapObject in _get_objects.call():
		var school := _story.get_aura(object.get_id())
		if not school.is_empty() and not _auras.has(object.get_id()):
			var aura := SpellAura.create("glow", _SCHOOL_COLORS[school], 1.3)
			object.add_child(aura)
			_auras[object.get_id()] = aura


## `lights` é quantas luzes fortes o grupo leva.
func _refresh_light(character: PlayerCharacter, is_dark: bool, lights: int) -> void:
	var torch: Lamp = character.get_node_or_null("Torch")
	var light := _story.get_hero(character.slot.index).light
	if torch == null:
		if not is_dark and light.is_empty():
			return
		torch = _TORCH_SCENE.instantiate()
		torch.energy = 0.0
		character.add_child(torch)
	var energy := 0.0
	var zoom := _DIM_SCALE
	if not light.is_empty():
		energy = _BRIGHT_ENERGY / sqrt(lights) if is_dark else _DAY_ENERGY
		zoom = _BRIGHT_SCALE if is_dark else _DIM_SCALE
		var spell := SpellCatalog.find(light.source)
		torch.color = _FIRE_COLOR if spell == null else SpellArt.get_color(spell)
	elif is_dark:
		energy = _DIM_ENERGY if lights == 0 else _OUTSHONE_ENERGY
		torch.color = _FIRE_COLOR
	var goal := Vector3(energy, zoom, torch.color.to_rgba32())
	if _lights.get(character) == goal:
		return
	_lights[character] = goal
	torch.visible = energy > 0.0
	torch.enabled = torch.visible
	var tween := torch.create_tween().set_parallel()
	tween.tween_property(torch, "energy", energy, _FADE_DURATION)
	tween.tween_property(torch, "texture_scale", zoom, _FADE_DURATION)


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.SPELL_CAST:
			var spell := SpellCatalog.find(event.data.spell)
			var impact: String = spell.look.impact
			if impact.is_empty():
				impact = "arcane"
			if not event.data.object.is_empty():
				var object := _find_object(event.data.object)
				if object != null:
					SpellArt.burst(
						self, impact, SpellArt.get_color(spell), object.get_reach_point()
					)
					SpellArt.sound(spell, "impact", object.get_reach_point())
				return
			var sound := AudioLibrary.find_in_set("spell_%s" % spell.look.sound, "impact")
			for result: Dictionary in event.data.results:
				_show_on(result.player, impact, SpellArt.get_color(spell), sound)
			if event.data.results.is_empty():
				_show_on(event.data.player, impact, SpellArt.get_color(spell), sound)
		GameEvent.TALENT_USED:
			for result: Dictionary in event.data.results:
				_show_on(result.player, "healing", _HEALING_COLOR, "healing")
		GameEvent.LEVEL_GAINED:
			_show_on(event.data.player, "blessing", _LEVEL_COLOR, "")


func _show_on(player: int, kind: String, color: Color, sound: String) -> void:
	var glow := {"player": player, "kind": kind, "color": color, "sound": sound}
	if glow not in _waiting:
		_waiting.append(glow)
	if not is_on_hold:
		_play_waiting()


func _play_waiting() -> void:
	for glow in _waiting:
		var character := _find_character(glow.player)
		if character != null:
			SpellArt.burst(self, glow.kind, glow.color, character.global_position)
			AudioManager.play_at(glow.sound, character.global_position)
	_waiting.clear()


func _find_character(player: int) -> PlayerCharacter:
	for character in _party.get_characters():
		if character.slot.index == player:
			return character
	return null


func _find_object(object_id: String) -> MapObject:
	for object: MapObject in _get_objects.call():
		if object.get_id() == object_id:
			return object
	return null

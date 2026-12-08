class_name GrimoireWindow
extends ShelfWindow
## Magias e talentos de um herói fora da luta: conjurar, preparar, usar e ler o que cada um faz.

enum Tab { READY, PREPARE, TALENTS }

const _PREPARED_TEXT := "Pronta"
const _TAB_NAMES: Array[String] = ["Magias", "Orações", "Talentos"]

## Abas que fazem sentido para este herói.
var _tabs: Array[Tab] = []
var _tab_names: Array[String] = []
## Recebe a vaga e o alcance em pés, e retorna os objetos por perto, com `id` e `name`.
var _list_objects: Callable
## Recebe o objeto, a vaga, a magia e o espaço. Quem a executa é o mapa.
var _cast_on_object: Callable

@onready var _hero_side := MagicSide.new()


func _ready() -> void:
	super()
	_side.add_child(_hero_side)


func open(
	story: Story, slot: PlayerSlot, list_objects: Callable, cast_on_object: Callable
) -> void:
	_list_objects = list_objects
	_cast_on_object = cast_on_object
	story.magic.changed.connect(_on_magic_changed)
	var magic := story.get_hero(slot.index).magic
	_tabs = [Tab.TALENTS]
	if not magic.list_ready().is_empty():
		_tabs.push_front(Tab.READY)
	if magic.is_caster():
		_tabs.insert(1, Tab.PREPARE)
	_tab_names.assign(_tabs.map(func(tab: Tab) -> String: return _TAB_NAMES[tab]))
	if magic.has_book():
		_tab_names[1] = "Livro"
	_open_for(story, slot)


func _close() -> void:
	_story.magic.changed.disconnect(_on_magic_changed)
	super()


func _get_hint(confirm: String) -> String:
	if _focus == Focus.ACTIONS:
		return "%s: confirmar    %s: voltar" % [confirm, _get_button_names(MenuInput.Command.BACK)]
	var verb := "preparar ou tirar" if _get_tab() == Tab.PREPARE else "escolher"
	var hint := "%s: %s" % [confirm, verb]
	if _tabs.size() > 1:
		hint += "    %s e %s: abas" % [
			_get_button_names(MenuInput.Command.PREVIOUS), _get_button_names(MenuInput.Command.NEXT)
		]
	return "%s    %s: fechar" % [hint, _get_button_names(MenuInput.Command.BACK)]


func _get_tab() -> Tab:
	return _tabs[_tab]


func _get_tab_names() -> Array[String]:
	return _tab_names


func _get_grid() -> Vector2i:
	return Vector2i(1, 9)


func _list_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var magic := _get_hero().magic
	match _get_tab():
		Tab.READY:
			var spells := magic.list_ready()
			# Um ritual do livro não precisa estar preparado.
			for spell in _story.magic.list_spells(_slot.index):
				if not magic.is_ready(spell.id):
					spells.append(spell)
			for spell in spells:
				entries.append({"spell": spell})
		Tab.PREPARE:
			for spell in magic.list_choices():
				entries.append({"spell": spell})
		Tab.TALENTS:
			for talent in _get_hero().talent_uses.list_known():
				entries.append({"talent": talent})
	return entries


func _create_cell(entry: Dictionary) -> Control:
	var row: MenuRow = _ROW_SCENE.instantiate()
	row.ready.connect(_fill_row.bind(row, entry), CONNECT_ONE_SHOT)
	return row


func _fill_row(row: MenuRow, entry: Dictionary) -> void:
	row.custom_minimum_size.y = 42.0
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if entry.has("talent"):
		var talent: Talent = entry.talent
		var uses := _get_hero().talent_uses
		row.set_icon(load(talent.get_icon_path()))
		row.set_title(talent.name)
		if uses.get_max(talent) > 0:
			row.set_total("%d de %d" % [uses.get_left(talent), uses.get_max(talent)])
		return
	var spell: Spell = entry.spell
	var magic := _get_hero().magic
	row.set_icon(load(spell.get_icon_path()))
	row.set_title(spell.name)
	if _get_tab() == Tab.PREPARE:
		row.set_total(
			_PREPARED_TEXT if spell.id in magic.prepared else "Nível %d" % spell.level
		)
		row.is_dim = spell.id not in magic.prepared
		return
	row.set_total("Truque" if spell.is_cantrip() else "Nível %d" % spell.level)
	row.is_dim = not _is_useful_now(spell)


## Verdadeiro se serve fora da luta e há como conjurá-la.
func _is_useful_now(spell: Spell) -> bool:
	return not spell.world.is_empty() and not _story.magic.list_slots(_slot.index, spell).is_empty()


func _show_entry(entry: Dictionary, is_short: bool) -> void:
	var details := _details as MagicDetails
	if entry.has("talent"):
		details.show_talent(entry.talent, _get_hero().talent_uses)
		var style := _get_hero().sheet.growth.style
		if entry.talent.choice.get("kind", "") == TalentSchema.STYLE and not style.is_empty():
			var option: Dictionary = entry.talent.find_option(style)
			details.add_fact("%s: %s" % [option.name, option.description])
		return
	details.show_spell(entry.spell, _get_hero().magic, 0, is_short)
	if not is_short and entry.spell.world.is_empty():
		details.add_kind("Só serve na luta.")


func _refresh_side() -> void:
	_hero_side.show_hero(_slot, _get_hero())


## Preparar é só ligar e desligar, sem outro menu.
func _confirm() -> void:
	if _focus != Focus.CELLS or _get_tab() != Tab.PREPARE or _entries.is_empty():
		super()
		return
	var problem := _story.magic.toggle_prepared(_slot.index, _entries[_cursor].spell.id)
	if not problem.is_empty():
		_tell(problem, true)


func _list_actions(entry: Dictionary) -> Array[ShelfAction]:
	if entry.has("talent"):
		return _list_talent_actions(entry.talent)
	var spell: Spell = entry.spell
	var actions: Array[ShelfAction] = []
	if _get_hero().magic.concentration.get("spell", "") == spell.id:
		actions.append(ShelfAction.new("Encerrar", func(_choice: int) -> String:
			_story.magic.stop_concentration(_slot.index)
			_tell("%s acabou." % spell.name)
			return ""
		))
		return actions
	if spell.world.is_empty():
		return actions
	var slots := _story.magic.list_slots(_slot.index, spell)
	if slots.is_empty():
		_tell("Os espaços para essa magia acabaram.", true)
		return actions
	if SpellSchema.OBJECT in spell.world:
		_add_object_actions(actions, spell, slots)
	else:
		_add_cast_actions(actions, spell, slots)
	return actions


func _list_talent_actions(talent: Talent) -> Array[ShelfAction]:
	var usable := _story.magic.list_talents(_slot.index).any(
		func(one: Talent) -> bool: return one.id == talent.id
	)
	if not usable:
		return []
	return [ShelfAction.new(
		"Usar",
		func(_choice: int) -> String:
			return _story.magic.use_talent(_slot.index, talent.id, _story.dice),
		func(_choice: int) -> String:
			return _story.magic.find_talent_problem(_slot.index, talent.id)
	)]


func _add_cast_actions(
	actions: Array[ShelfAction], spell: Spell, slots: Array[int]
) -> void:
	var power := _create_slot_row(spell, slots)
	var target := ShelfAction.new("Em")
	var players: Array[int] = [_slot.index]
	if _story.magic.needs_target(spell):
		players = _list_players(spell)
		target.options = _get_names(players)
	actions.append(ShelfAction.new(
		"Conjurar",
		func(_choice: int) -> String:
			return _story.magic.cast(
				_slot.index, spell.id, slots[power.choice], players[target.choice], _story.dice
			),
		func(_choice: int) -> String:
			return _story.magic.find_problem(
				_slot.index, spell.id, slots[power.choice], players[target.choice]
			)
	))
	if players.size() > 1:
		actions.append(target)
	if slots.size() > 1:
		actions.append(power)


## Conjurar em um objeto muda o mapa: a janela fecha para todos verem.
func _add_object_actions(
	actions: Array[ShelfAction], spell: Spell, slots: Array[int]
) -> void:
	var objects: Array = _list_objects.call(_slot.index, spell.distance).filter(
		func(object: Dictionary) -> bool:
			return _story.find_object_cast_problem(
				object.id, _slot.index, spell.id, slots[0]
			) != Story.NO_REACTION
	)
	if objects.is_empty():
		_tell("Nada por perto reagiria a essa magia.")
		return
	var target := ShelfAction.new("Em")
	for object: Dictionary in objects:
		target.options.append(object.name)
	actions.append(ShelfAction.new(
		"Conjurar",
		func(_choice: int) -> String:
			var object_id: String = objects[target.choice].id
			var problem := _story.find_object_cast_problem(
				object_id, _slot.index, spell.id, slots[0]
			)
			if problem.is_empty():
				_leave_to_cast.call_deferred(object_id, spell.id, slots[0])
			return problem,
		func(_choice: int) -> String:
			return _story.find_object_cast_problem(
				objects[target.choice].id, _slot.index, spell.id, slots[0]
			)
	))
	actions.append(target)


func _leave_to_cast(object_id: String, spell_id: String, slot: int) -> void:
	_close()
	_cast_on_object.call(object_id, _slot.index, spell_id, slot)


func _create_slot_row(spell: Spell, slots: Array[int]) -> ShelfAction:
	var row := ShelfAction.new("Espaço")
	for slot in slots:
		var left := _get_hero().magic.get_slots_left(slot)
		row.options.append("Nível %d (%d)" % [slot, left])
	if spell.is_cantrip() or slots == [PartyMagic.RITUAL]:
		row.options.clear()
	return row


## Para curar, quem mais precisa vem primeiro. Para o resto, quem conjura.
func _list_players(spell: Spell) -> Array[int]:
	var players: Array[int] = [_slot.index]
	for player: int in _story.heroes:
		if player != _slot.index:
			players.append(player)
	if spell.has_effect("heal"):
		players.sort_custom(func(a: int, b: int) -> bool: return _get_need(a) > _get_need(b))
	return players


func _get_need(player: int) -> float:
	var vitality := _story.get_hero(player).vitality
	return 1.0 - vitality.hit_points / float(vitality.max_hit_points)


func _get_names(players: Array[int]) -> Array[String]:
	var names: Array[String] = []
	for player in players:
		names.append(_story.heroes[player].character_name)
	return names


func _on_magic_changed(fact: Dictionary) -> void:
	var names: Dictionary[int, String] = {}
	for player: int in _story.heroes:
		names[player] = _story.heroes[player].character_name
	match fact.what:
		"cast":
			_tell(SpellTexts.describe_results(
				SpellCatalog.find(fact.spell), fact.results, names
			))
		"talent":
			var parts := PackedStringArray()
			for result: Dictionary in fact.results:
				parts.append("%s recupera %d de vida" % [names[result.player], result.amount])
			_tell("%s." % ", ".join(parts))
		"prepared":
			_refresh()

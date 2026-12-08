class_name HeroSide
extends VBoxContainer
## De quem é a mochila: a faixa na cor do jogador, o corpo, o que veste, a defesa, o ouro do grupo e o
## peso. Sem `has_gear`, só o que importa em uma loja.

signal gear_clicked(slot: String)

const COLUMNS := 3
## Como as peças se arrumam em volta do corpo.
const LAYOUT: Array[String] = [
	Equipment.AMULET, Equipment.ARMOR, Equipment.CLOAK,
	Equipment.MAIN_HAND, Equipment.HANDS, Equipment.OFF_HAND,
	Equipment.LEFT_RING, Equipment.BOOTS, Equipment.RIGHT_RING,
]

const _SHADOWS: Dictionary[String, String] = {
	Equipment.AMULET: "periapt_against_poison", Equipment.ARMOR: "leather",
	Equipment.CLOAK: "cloak_of_protection", Equipment.MAIN_HAND: "longsword",
	Equipment.HANDS: "gauntlets_of_ogre_power", Equipment.OFF_HAND: "shield",
	Equipment.LEFT_RING: "silver_ring", Equipment.BOOTS: "boots_of_elvenkind",
	Equipment.RIGHT_RING: "silver_ring",
}
const _COIN := preload("res://assets/icons/items/coin.png")

var _cells: Dictionary[String, ItemCell] = {}
var _figure := HeroFigure.new()
var _banner := PanelContainer.new()
var _banner_label := Label.new()
var _name_label := _create_label(&"InkTitleLabel", 23)
var _class_label := _create_label(&"InkLabel", 19)
var _defense_label := _create_label(&"InkStrongLabel", 19)
var _health := HealthBar.new()
var _gold_label := _create_label(&"InkTitleLabel", 23)
var _load := LoadBar.new()
var _load_label := _create_label(&"InkLabel", 18)


func _init(has_gear := true) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	_banner.theme_type_variation = &"BannerPanel"
	_banner_label.theme_type_variation = &"BannerLabel"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_label)
	add_child(_banner)
	add_child(_name_label)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_gear()
	_health.custom_minimum_size.y = 14.0
	for control: Control in [_class_label, _defense_label, _health]:
		add_child(control)
	for index in range(2, get_child_count()):
		get_child(index).visible = has_gear
	_add_goods()


func show_hero(slot: PlayerSlot, hero: Hero, goods: PartyGoods) -> void:
	var sheet := hero.sheet
	_banner.self_modulate = slot.get_color()
	_banner_label.text = "Jogador %d" % (slot.index + 1)
	_name_label.text = sheet.character_name
	_figure.display(sheet)
	_class_label.text = "%s, nível %d" % [sheet.character_class.display_name, sheet.level]
	var vitality := hero.vitality
	_defense_label.text = "CA %d · Vida %d/%d" % [
		sheet.get_armor_class(), vitality.hit_points, vitality.max_hit_points
	]
	_health.show_points(
		vitality.hit_points, vitality.max_hit_points, vitality.temporary_hit_points, true
	)
	_gold_label.text = Purse.describe(goods.purse.copper)
	_load.visible = goods.counts_weight
	_load.show_load(hero.get_load(), hero.get_capacity())
	_load_label.text = "Peso: %s de %s kg" % [
		ItemTexts.to_kilograms(hero.get_load()), ItemTexts.to_kilograms(hero.get_capacity())
	]
	for gear_slot in _cells:
		var item := sheet.equipment.get_item(gear_slot)
		if item == null:
			_cells[gear_slot].show_empty(_SHADOWS[gear_slot])
		else:
			_cells[gear_slot].show_item(item)


## Destaca um lugar do equipamento. Vazio, nenhum.
func select(gear_slot: String) -> void:
	for other in _cells:
		_cells[other].is_selected = other == gear_slot


func _add_gear() -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_figure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_figure)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	for gear_slot in LAYOUT:
		_cells[gear_slot] = ItemCell.new()
		_cells[gear_slot].clicked.connect(gear_clicked.emit.bind(gear_slot))
		grid.add_child(_cells[gear_slot])
	row.add_child(grid)
	add_child(row)


func _add_goods() -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coin := TextureRect.new()
	coin.texture = _COIN
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(coin)
	_gold_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	row.add_child(_gold_label)
	var note := _create_label(&"InkLabel", 18)
	note.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	note.text = "do grupo"
	row.add_child(note)
	add_child(row)
	_load.custom_minimum_size.y = 12.0
	add_child(_load_label)
	add_child(_load)


func _create_label(style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.add_theme_font_size_override("font_size", font_size)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

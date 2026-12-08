class_name MagicSide
extends VBoxContainer
## De quem são as magias e os talentos: a vida, a experiência, os espaços, as preparadas e a magia em
## que se concentra.

const _TEXT_SIZE := 19

var _banner := PanelContainer.new()
var _banner_label := Label.new()
var _figure := HeroFigure.new()
var _name_label := _create_label(&"InkTitleLabel", 23)
var _class_label := _create_label(&"InkLabel", _TEXT_SIZE)
var _health_label := _create_label(&"InkStrongLabel", _TEXT_SIZE)
var _health := HealthBar.new()
var _experience_label := _create_label(&"InkStrongLabel", _TEXT_SIZE)
var _experience := ExperienceBar.new()
var _magic_box := VBoxContainer.new()
var _numbers_label := _create_label(&"InkStrongLabel", _TEXT_SIZE)
var _slots := SlotPips.new()
var _prepared_label := _create_label(&"InkStrongLabel", _TEXT_SIZE)
var _concentration := HBoxContainer.new()
var _concentration_icon := MagicIcon.new(28.0)
var _concentration_label := _create_label(&"InkLabel", _TEXT_SIZE)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 5)
	_banner.theme_type_variation = &"BannerPanel"
	_banner_label.theme_type_variation = &"BannerLabel"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_label)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_figure.custom_minimum_size.y = 132.0
	_health.custom_minimum_size.y = 14.0
	_magic_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_magic_box.add_theme_constant_override("separation", 5)
	for control: Control in [
		_banner, _name_label, _figure, _class_label, _health_label, _health, _experience_label,
		_experience, _magic_box,
	]:
		add_child(control)
	_concentration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_concentration.add_theme_constant_override("separation", 8)
	_concentration_icon.is_concentrated = true
	_concentration_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_concentration.add_child(_concentration_icon)
	_concentration.add_child(_concentration_label)
	for control: Control in [_numbers_label, _slots, _prepared_label, _concentration]:
		_magic_box.add_child(control)


func show_hero(slot: PlayerSlot, hero: Hero) -> void:
	var sheet := hero.sheet
	_banner.self_modulate = slot.get_color()
	_banner_label.text = "Jogador %d" % (slot.index + 1)
	_name_label.text = sheet.character_name
	_figure.display(sheet)
	_class_label.text = "%s, nível %d" % [sheet.character_class.display_name, sheet.level]
	var vitality := hero.vitality
	_health_label.text = "CA %d · Vida %d/%d" % [
		hero.get_armor_class(), vitality.hit_points, vitality.max_hit_points
	]
	_health.show_points(
		vitality.hit_points, vitality.max_hit_points, vitality.temporary_hit_points, true
	)
	_experience_label.text = describe_experience(sheet)
	_experience.show_sheet(sheet)
	_show_magic(hero.magic)


static func describe_experience(sheet: CharacterSheet) -> String:
	if sheet.level >= TalentSchema.READY_LEVELS:
		return "Experiência: %d" % sheet.experience
	return "Experiência: %d de %d" % [
		sheet.experience, Progression.get_experience_for(sheet.level + 1)
	]


func _show_magic(magic: Spellcasting) -> void:
	_slots.display(magic)
	_prepared_label.visible = magic.is_caster()
	_numbers_label.visible = magic.is_caster()
	if magic.is_caster():
		_prepared_label.text = "Preparadas: %d de %d" % [
			magic.prepared.size(), magic.get_prepared_limit()
		]
		_numbers_label.text = "Dificuldade %d · Ataque %+d" % [
			magic.get_class_difficulty(),
			magic.get_class_difficulty() - Spellcasting.BASE_DIFFICULTY,
		]
	_concentration.visible = not magic.concentration.is_empty()
	if _concentration.visible:
		var spell := SpellCatalog.find(magic.concentration.spell)
		_concentration_icon.texture = load(spell.get_icon_path())
		_concentration_label.text = spell.name


func _create_label(style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.add_theme_font_size_override("font_size", font_size)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

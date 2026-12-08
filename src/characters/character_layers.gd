class_name CharacterLayers
extends SubViewport
## Folha de quadros de um personagem, montada uma única vez, fora da tela, com as camadas de uma
## pasta.

const FRAME_SIZE := 64
const ROWS := 4

## Armas com desenho, na ordem dos blocos da folha de caminhada.
const WEAPONS: Array[String] = [
	"sword", "staff", "dagger", "mace", "bow", "crossbow", "scimitar", "rapier", "greatsword", "axe",
]

## Camadas, de trás para a frente: o arquivo, o que escolhe o bloco e a opção que dá a cor.
const _LAYERS: Array[Array] = [
	["weapon_back", "weapon", ""],
	["outfit_back", "outfit", CharacterAppearance.OUTFIT_COLOR],
	["gear_back", "outfit", ""],
	["shield_back", "shield", ""],
	["shield_back_paint", "shield", CharacterAppearance.OUTFIT_COLOR],
	["legs", "", ""],
	["body", "", CharacterAppearance.SKIN],
	["outfit_middle", "outfit", CharacterAppearance.OUTFIT_COLOR],
	["gear_middle", "outfit", ""],
	["head", "race", CharacterAppearance.SKIN],
	["beard", "beard", CharacterAppearance.HAIR_COLOR],
	["hair", "hair", CharacterAppearance.HAIR_COLOR],
	["outfit_front", "outfit", CharacterAppearance.OUTFIT_COLOR],
	["gear_front", "outfit", ""],
	["shield_front", "shield", ""],
	["shield_front_paint", "shield", CharacterAppearance.OUTFIT_COLOR],
	["weapon_front", "weapon", ""],
]
## Linha da paleta em que começam as cores de cada opção.
const _PALETTE_ROWS: Dictionary[String, int] = {
	CharacterAppearance.SKIN: 0,
	CharacterAppearance.HAIR_COLOR: 6,
	CharacterAppearance.OUTFIT_COLOR: 12,
}
const _PALETTE := preload("res://assets/characters/palette.png")
const _SHADER := preload("res://src/characters/character_layer.gdshader")

const _NOTHING := -1

var _block_size: Vector2
var _sprites: Dictionary[String, Sprite2D] = {}


## `columns` é a quantidade de quadros em cada linha das imagens da pasta. A partir de
## `flat_column`, se houver, o personagem está deitado.
func _init(folder: String, columns: int, flat_column := columns) -> void:
	_block_size = Vector2(columns, ROWS) * FRAME_SIZE
	size = _block_size
	disable_3d = true
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Sem um pai em comum, a ordem em que as camadas são desenhadas não é garantida.
	var root := Node2D.new()
	add_child(root)
	for layer in _LAYERS:
		var path := folder.path_join(layer[0] + ".png")
		# A folha de combate não traz as armas: elas passam dos limites do quadro.
		if not ResourceLoader.exists(path):
			continue
		var sprite := Sprite2D.new()
		sprite.texture = load(path)
		sprite.centered = false
		sprite.region_enabled = true
		var layer_material := ShaderMaterial.new()
		layer_material.shader = _SHADER
		layer_material.set_shader_parameter("palette", _PALETTE)
		layer_material.set_shader_parameter("flat_column", float(flat_column))
		sprite.material = layer_material
		_sprites[layer[0]] = sprite
		root.add_child(sprite)


## `weapon` é uma das `WEAPONS`, ou vazio se as mãos estiverem livres.
func display(sheet: CharacterSheet, weapon: String, has_shield: bool) -> void:
	var appearance := sheet.appearance
	var blocks: Dictionary[String, int] = {
		"": 0,
		"outfit": _get_outfit(sheet),
		"race": sheet.race.sprite_row,
		# A primeira barba é "nenhuma" e não tem desenho; o último penteado, "careca", também não.
		"beard": appearance.get_choice(CharacterAppearance.BEARD) - 1,
		"hair": appearance.get_choice(CharacterAppearance.HAIR_STYLE),
		"shield": 0 if has_shield else _NOTHING,
		"weapon": WEAPONS.find(weapon),
	}
	for layer in _LAYERS:
		if not _sprites.has(layer[0]):
			continue
		var sprite := _sprites[layer[0]]
		var block := blocks[layer[1]]
		sprite.region_rect = Rect2(Vector2(0.0, block * _block_size.y), _block_size)
		# Um bloco que não existe na imagem esconde a camada.
		sprite.visible = block >= 0 and sprite.region_rect.end.y <= sprite.texture.get_height()
		# Raças baixas têm o corpo mais perto do chão; as pernas ficam no lugar.
		var drop := 0 if layer[0] == "legs" else sheet.race.height_reduction
		sprite.material.set_shader_parameter("drop", float(drop))
		if layer[2] != "":
			var row := _PALETTE_ROWS[layer[2]] + appearance.get_choice(layer[2])
			sprite.material.set_shader_parameter("palette_row", row)
	render_target_update_mode = SubViewport.UPDATE_ONCE


## Roupa mais parecida com a armadura. Sem armadura, a da classe.
static func _get_outfit(sheet: CharacterSheet) -> int:
	var armor := sheet.equipment.get_item(Equipment.ARMOR)
	if armor == null or armor.armor.look.is_empty():
		return sheet.character_class.sprite_row
	return CharacterCatalog.find_class(armor.armor.look).sprite_row

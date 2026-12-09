extends Node
## Monta as ilustrações das cenas de uma campanha com os mapas, os personagens e a luz do próprio jogo.
##
## Ferramenta de desenvolvimento: o jogo só usa as imagens prontas. Precisa de uma janela, porque sem ela
## o Godot não desenha. A lista fica em `<campanha>.json`, nesta pasta.
##
##     godot --path . res://demos/illustrations/illustrator.tscn -- missing_villager [imagem…]

const _CHARACTER_SCENE := preload("res://src/characters/character_visual.tscn")
const _OBJECT_SCENE := preload("res://src/world/entities/map_object.tscn")
const _LAMP_SCENE := preload("res://src/world/light/lamp.tscn")
const _DIRECTIONS: Dictionary[String, Vector2] = {
	"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT,
}
## Largura das imagens prontas. Cada ponto do mapa vira um quadrado inteiro de pontos.
const _WIDTH := 1920
const _PROPORTION := 9.0 / 16.0
## Tempo para os personagens se montarem, a água e o fogo andarem e as luzes chegarem ao lugar.
const _SETTLE_FRAMES := 24

var _campaign: Campaign
## Refeita a cada imagem: o estado dos objetos de uma não passa para a outra.
var _story: Story


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty():
		push_error("Diga a campanha, como em: -- missing_villager")
		get_tree().quit(1)
		return
	var campaign_id := arguments[0]
	_campaign = CampaignLoader.new().load_from("res://campaigns".path_join(campaign_id))
	var problems: Array[String] = []
	var pictures: Array = JsonFile.read(
		"res://demos/illustrations/%s.json" % campaign_id, campaign_id, problems
	)
	var folder := "res://campaigns/%s/images" % campaign_id
	DirAccess.make_dir_recursive_absolute(folder)
	for picture: Dictionary in pictures:
		if arguments.size() == 1 or picture.file in arguments:
			var image := await _paint(picture)
			image.save_png(folder.path_join("%s.png" % picture.file))
			print("%s: %d x %d" % [picture.file, image.get_width(), image.get_height()])
	get_tree().quit()


func _paint(picture: Dictionary) -> Image:
	_story = Story.new()
	_story.campaign = _campaign
	add_child(_story)
	var width := int(picture.width)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(width, roundi(width * _PROPORTION))
	viewport.world_2d = World2D.new()
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var root := Node2D.new()
	root.y_sort_enabled = true
	viewport.add_child(root)
	var definition: Dictionary = _campaign.maps[picture.map]
	var map: GameMap = (load(Campaign.get_scene_path(definition.scene)) as PackedScene).instantiate()
	root.add_child(map)
	_story.current_map = picture.map
	var objects: Dictionary = picture.get("objects", {})
	for object_id: String in objects:
		_story.apply([{"set_object": object_id, "to": objects[object_id]}])
	for entity: Dictionary in definition.entities:
		if _is_shown(entity, picture.get("hidden", [])):
			_add_object(entity, root, map)
	for person: Dictionary in picture.get("people", []):
		_add_person(person, root)
	for beast: Dictionary in picture.get("beasts", []):
		_add_beast(beast, root)
	for light: Dictionary in picture.get("lights", []):
		_add_light(light, root)
	if picture.has("hour"):
		map.follow_time(int(picture.hour * 60.0))
	map.light_up(root)

	var camera := Camera2D.new()
	camera.position = _get_point(picture.center)
	root.add_child(camera)
	camera.make_current()
	for _frame in _SETTLE_FRAMES:
		await get_tree().process_frame
	RenderingServer.force_draw()
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var scale := roundi(float(_WIDTH) / width)
	image.resize(width * scale, image.get_height() * scale, Image.INTERPOLATE_NEAREST)
	viewport.queue_free()
	_story.queue_free()
	return image


func _is_shown(entity: Dictionary, hidden: Array) -> bool:
	return (
		entity.kind not in ["npc", "region"] and entity.id not in hidden and _story.is_met(entity["if"])
	)


func _add_object(entity: Dictionary, root: Node2D, map: GameMap) -> void:
	var object: MapObject = _OBJECT_SCENE.instantiate()
	object.setup(entity, _story)
	object.position = map.get_spot_position(entity.spot)
	root.add_child(object)


## `npc` é um personagem da campanha. Com `walks`, está a caminho; com `sits`, em uma das poses do fogo.
func _add_person(person: Dictionary, root: Node2D) -> void:
	var visual: CharacterVisual = _CHARACTER_SCENE.instantiate()
	visual.casts_shadow = true
	visual.position = _get_point(person.at)
	root.add_child(visual)
	var sheet := _campaign.create_npc_sheet(person.npc)
	if person.get("armed", false):
		visual.display(sheet)
	else:
		visual.display_with(sheet, "", false)
	visual.face_toward(_DIRECTIONS[person.get("face", "down")])
	if person.has("sits"):
		visual.sit(int(person.sits))
	visual.pace = 1.0 if person.get("walks", false) else 0.0


func _add_beast(beast: Dictionary, root: Node2D) -> void:
	var body := CreatureBody.new(CreatureCatalog.find(beast.creature))
	body.position = _get_point(beast.at)
	root.add_child(body)
	body.visual.face_toward(_DIRECTIONS[beast.get("face", "down")])


func _add_light(light: Dictionary, root: Node2D) -> void:
	var lamp: Lamp = _LAMP_SCENE.instantiate()
	lamp.position = _get_point(light.at)
	lamp.scale = Vector2.ONE * light.get("size", 1.0)
	lamp.energy *= light.get("energy", 1.0)
	if light.has("color"):
		lamp.color = Color(light.color)
	root.add_child(lamp)


func _get_point(point: Array) -> Vector2:
	return Vector2(point[0], point[1])

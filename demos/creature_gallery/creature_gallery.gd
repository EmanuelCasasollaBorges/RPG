extends Node
## Fotografa todas as criaturas do catálogo lado a lado, de frente, com nome e tamanho, para conferir
## as cores e as escalas. Ferramenta de desenvolvimento: o jogo não a usa. Precisa de uma janela.
##
##     godot --path . res://demos/creature_gallery/creature_gallery.tscn -- <arquivo.png>

const _CELL := Vector2(150, 170)
const _COLUMNS := 6
const _SETTLE_FRAMES := 10


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var output := arguments[0] if not arguments.is_empty() else "user://creatures.png"
	var ids := CreatureCatalog.get_ids()
	ids.sort()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(_CELL * Vector2(_COLUMNS, ceili(ids.size() / float(_COLUMNS))))
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(viewport)
	var floor_color := ColorRect.new()
	floor_color.color = Color(0.36, 0.5, 0.3)
	floor_color.size = viewport.size
	viewport.add_child(floor_color)
	for index in ids.size():
		var creature := CreatureCatalog.find(ids[index])
		var cell := Vector2(index % _COLUMNS, floori(index / float(_COLUMNS))) * _CELL
		var visual := CreatureVisual.new()
		visual.position = cell + Vector2(_CELL.x / 2.0, _CELL.y - 34.0)
		viewport.add_child(visual)
		visual.display(creature)
		visual.face_toward(Vector2.DOWN)
		var label := Label.new()
		label.text = "%s\n%s · CR %s" % [creature.name, creature.size, creature.challenge]
		label.position = cell + Vector2(4, _CELL.y - 32.0)
		label.add_theme_font_size_override(&"font_size", 11)
		label.add_theme_color_override(&"font_outline_color", Color.BLACK)
		label.add_theme_constant_override(&"outline_size", 3)
		viewport.add_child(label)
	for _frame in _SETTLE_FRAMES:
		await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png(output)
	print("%d criaturas em %s" % [ids.size(), output])
	get_tree().quit()

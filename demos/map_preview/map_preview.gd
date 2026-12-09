extends Node
## Fotografa mapas de uma campanha inteiros, com a luz de uma hora do dia, para quem escreve a campanha
## conferir como ficaram. Ferramenta de desenvolvimento: o jogo não a usa. Precisa de uma janela.
##
##     godot --path . res://demos/map_preview/map_preview.tscn -- <pasta da campanha> <pasta de saída> [hora] [mapa…]
##
## A hora vai de 0 a 23 (12, sem ela). Sem mapas, fotografa todos.

## Tempo para a água, o fogo e as luzes chegarem ao lugar.
const _SETTLE_FRAMES := 12
const _MAX_SIDE := 4096


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() < 2:
		push_error("Diga a pasta da campanha e a de saída.")
		get_tree().quit(1)
		return
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(arguments[0])
	if campaign == null:
		push_error("\n".join(loader.problems))
		get_tree().quit(1)
		return
	var hour := 12
	var wanted := arguments.slice(2)
	if not wanted.is_empty() and wanted[0].is_valid_int():
		hour = int(wanted[0])
		wanted = wanted.slice(1)
	DirAccess.make_dir_recursive_absolute(arguments[1])
	for map_id: String in campaign.maps:
		if wanted.is_empty() or map_id in wanted:
			var image := await _photograph(campaign, map_id, hour)
			image.save_png(arguments[1].path_join("%s.png" % map_id))
			print("%s: %d x %d" % [map_id, image.get_width(), image.get_height()])
	get_tree().quit()


func _photograph(campaign: Campaign, map_id: String, hour: int) -> Image:
	var map := MapBuilder.create_map(campaign, map_id)
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.add_child(map)
	var bounds := map.get_bounds()
	viewport.size = Vector2i(bounds.size.clamp(Vector2.ONE * 64, Vector2.ONE * _MAX_SIDE))
	viewport.canvas_transform = Transform2D(0.0, -bounds.position)
	map.follow_time(hour * 60)
	_mark_spots(map)
	for _frame in _SETTLE_FRAMES:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	return image


## Entradas em azul e pontos em amarelo, com o nome, para conferir onde a campanha põe cada coisa.
func _mark_spots(map: GameMap) -> void:
	for group: String in ["Entries", "Spots"]:
		for node: Node in map.get_node(group).get_children():
			var markers: Array[Node] = [node]
			if group == "Entries":
				markers = node.get_children()
			for marker: Marker2D in markers:
				var dot := ColorRect.new()
				dot.color = Color(0.3, 0.6, 1.0, 0.8) if group == "Entries" else Color(1.0, 0.85, 0.2, 0.9)
				dot.size = Vector2(10, 10)
				dot.position = marker.position - Vector2(5, 5)
				dot.z_index = 20
				map.add_child(dot)
			var label := Label.new()
			label.text = node.name
			label.position = (markers[0] as Marker2D).position + Vector2(8, -10)
			label.z_index = 20
			label.add_theme_font_size_override(&"font_size", 12)
			label.add_theme_color_override(&"font_outline_color", Color.BLACK)
			label.add_theme_constant_override(&"outline_size", 4)
			map.add_child(label)

extends Node
## Fotografa a janela do mapa da região de uma campanha, para quem a escreve conferir o desenho.
## Ferramenta de desenvolvimento: o jogo não a usa. Precisa de uma janela.
##
##     godot --path . res://demos/region_preview/region_preview.tscn -- <pasta da campanha> <arquivo.png> [tudo]
##
## Com `tudo`, mostra todos os lugares como visitados; sem, só o que o grupo conhece no começo.

const _SETTLE_FRAMES := 20


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() < 2:
		push_error("Diga a pasta da campanha e o arquivo da foto.")
		get_tree().quit(1)
		return
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(arguments[0])
	if campaign == null or campaign.region == null:
		push_error("\n".join(loader.problems) if campaign == null else "A campanha não tem mapa da região.")
		get_tree().quit(1)
		return
	var story := Story.new()
	story.campaign = campaign
	story.current_map = campaign.start.map
	add_child(story)
	story.atlas.note_map(campaign.start.map)
	if arguments.size() > 2 and arguments[2] == "tudo":
		for place_id: String in campaign.places:
			var place: Dictionary = campaign.places[place_id]
			if not place.map.is_empty():
				story.atlas.note_map(place.map)
	var layer := CanvasLayer.new()
	add_child(layer)
	var window: RegionWindow = preload("res://src/ui/region/region_window.tscn").instantiate()
	layer.add_child(window)
	window.open(story, null)
	for _frame in _SETTLE_FRAMES:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(arguments[1])
	print("Mapa da região em %s" % arguments[1])
	get_tree().quit()

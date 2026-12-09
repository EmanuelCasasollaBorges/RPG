class_name RegionWindow
extends AdventureWindow
## Mapa da região: onde o grupo está, os lugares que conhece, as estradas e as missões. Quem abriu
## escolhe um destino com as direções e, confirmando duas vezes, o grupo viaja.
##
## Só aparece o que o grupo já descobriu. O mapa não decide nada sozinho: a viagem é do `Atlas`.

const KIND_NAMES: Dictionary[String, String] = {
	"village": "Vila", "town": "Cidade", "farm": "Fazenda", "forest": "Floresta", "cave": "Caverna",
	"mine": "Mina", "ruin": "Ruínas", "tower": "Torre", "camp": "Acampamento", "castle": "Castelo",
	"shrine": "Santuário", "landmark": "Marco",
}
## Abertura, em graus, do cone em que uma direção procura o próximo lugar.
const _CONE := 70.0

var _story: Story
var _selected := ""
var _is_confirming := false

@onready var _canvas: RegionCanvas = %Canvas
@onready var _title_label: Label = %TitleLabel
@onready var _name_label: Label = %NameLabel
@onready var _state_label: Label = %StateLabel
@onready var _details: VBoxContainer = %Details
@onready var _time_label: Label = %TimeLabel


func _ready() -> void:
	super()
	_canvas.place_clicked.connect(_on_place_clicked)


## `slot` é de quem abriu: só ele escolhe o destino.
func open(story: Story, slot: PlayerSlot) -> void:
	_story = story
	_is_confirming = false
	var atlas := story.atlas
	_show_title(_title_label, story.campaign.region.name)
	_canvas.features = story.campaign.region.features
	_canvas.places.clear()
	for place_id in atlas.list_known_places():
		_canvas.places.append(story.campaign.places[place_id])
	_canvas.roads.clear()
	for road_id in atlas.list_known_roads():
		var road: Dictionary = story.campaign.roads[road_id]
		_canvas.roads.append({"id": road_id, "line": _get_road_line(road), "points": road.points})
	_canvas.visited.clear()
	for place_id in atlas.list_known_places():
		if atlas.is_visited(place_id):
			_canvas.visited[place_id] = true
	_canvas.marked.clear()
	for place_id in list_marked_places(story):
		_canvas.marked[place_id] = true
	_canvas.current = atlas.get_current_place()
	_canvas.refresh()
	_time_label.text = "" if story.campaign.clock == null else TimeTexts.get_moment(story.clock)
	var first := _canvas.current
	if first.is_empty() and not _canvas.places.is_empty():
		first = _canvas.places[0].id
	_select(first)
	_show_for(slot)


## Lugares marcados por objetivos abertos de missões aceitas.
static func list_marked_places(story: Story) -> Array[String]:
	var marked: Array[String] = []
	for quest_id in story.get_started_quests():
		for objective in story.get_open_objectives(quest_id):
			var place_id: String = objective.place
			if not place_id.is_empty() and place_id not in marked and story.atlas.is_known(place_id):
				marked.append(place_id)
	return marked


func get_selected() -> String:
	return _selected


func _get_opening_sound() -> String:
	return "book_open"


func _execute(command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.UP:
			_move(Vector2.UP)
		MenuInput.Command.DOWN:
			_move(Vector2.DOWN)
		MenuInput.Command.LEFT:
			_move(Vector2.LEFT)
		MenuInput.Command.RIGHT:
			_move(Vector2.RIGHT)
		MenuInput.Command.CONFIRM:
			_confirm()
		MenuInput.Command.BACK, MenuInput.Command.MAP:
			if _is_confirming:
				_is_confirming = false
				_show_place()
				_refresh_player()
			else:
				_close()


func _get_hint(confirm: String) -> String:
	var back := _get_button_names(MenuInput.Command.BACK)
	if _is_confirming:
		return "%s: partir    %s: desistir" % [confirm, back]
	if _story != null and _story.atlas.find_travel_problem(_selected).is_empty():
		return "Direções: escolher    %s: viajar    %s: fechar" % [confirm, back]
	return "Direções: escolher    %s: fechar" % back


func _confirm() -> void:
	if not _story.atlas.find_travel_problem(_selected).is_empty():
		MenuSounds.say(MenuSounds.REFUSED)
		return
	if not _is_confirming:
		_is_confirming = true
		MenuSounds.say(MenuSounds.CONFIRM)
		_show_place()
		_refresh_player()
		return
	var destination := _selected
	_close()
	# Depois de a janela sair, para a chegada e o que houver no caminho não esperarem por ela.
	_story.atlas.travel.call_deferred(destination)


## O lugar mais perto na direção, dentro de um cone. Sem nenhum, fica onde está.
func _move(direction: Vector2) -> void:
	if _is_confirming or _selected.is_empty():
		return
	var origin := _canvas.get_place_position(_selected)
	var best := ""
	var best_score := INF
	for place in _canvas.places:
		if place.id == _selected:
			continue
		var offset := _canvas.get_place_position(place.id) - origin
		var angle := rad_to_deg(absf(offset.angle_to(direction)))
		if angle > _CONE:
			continue
		var score := offset.length() * (1.0 + angle / 45.0)
		if score < best_score:
			best_score = score
			best = place.id
	if not best.is_empty():
		MenuSounds.say(MenuSounds.MOVE)
		_select(best)


func _select(place_id: String) -> void:
	_selected = place_id
	_canvas.selected = place_id
	_show_place()
	_refresh_player()


func _show_place() -> void:
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	if _selected.is_empty():
		_name_label.text = "Nada no mapa ainda"
		_state_label.text = ""
		return
	var atlas := _story.atlas
	var place: Dictionary = _story.campaign.places[_selected]
	_name_label.text = place.name
	var state := "Vocês estão aqui"
	if _selected != _canvas.current:
		state = "Visitado" if atlas.is_visited(_selected) else "Ainda não visitado"
	_state_label.text = "%s · %s" % [KIND_NAMES[place.kind], state]
	if not place.description.is_empty():
		_add_line(place.description, &"InkLabel")
	for line in _describe_quests(_selected):
		_add_line(line, &"InkStrongLabel")
	if _selected == _canvas.current:
		return
	var problem := atlas.find_travel_problem(_selected)
	var route := atlas.find_route(atlas.get_current_place(), _selected)
	if not route.is_empty():
		_add_line(describe_route(_story, route), &"InkLabel")
	if not problem.is_empty():
		_add_line(problem, &"InkStrongLabel")
	elif _is_confirming:
		_add_line("Partir agora para %s?" % place.name, &"InkStrongLabel")


## Duração, estradas e hora de chegada de um caminho do `Atlas`.
static func describe_route(story: Story, route: Dictionary) -> String:
	var minutes: int = route.hours * Clock.HOUR
	var names: Array[String] = []
	for road_id: String in route.roads:
		var road: Dictionary = story.campaign.roads[road_id]
		if not road.name.is_empty() and road.name not in names:
			names.append(road.name)
	var text := "A %s de viagem" % TimeTexts.get_duration(minutes)
	if not names.is_empty():
		text += ", por %s" % BattleTexts.join(names)
	if route.places.size() > 1:
		var stops: Array[String] = []
		for place_id: String in route.places.slice(0, -1):
			stops.append(story.campaign.places[place_id].name)
		text += ", passando por %s" % BattleTexts.join(stops)
	var arrival := Clock.new()
	arrival.now = story.clock.now + minutes
	return "%s. Chegada: %s." % [text, TimeTexts.get_moment(arrival).to_lower()]


func _describe_quests(place_id: String) -> Array[String]:
	var lines: Array[String] = []
	for quest_id in _story.get_started_quests():
		for objective in _story.get_open_objectives(quest_id):
			if objective.place == place_id:
				lines.append("%s: %s" % [_story.campaign.find_quest(quest_id).name, objective.text])
	return lines


func _add_line(text: String, style: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(label)


func _get_road_line(road: Dictionary) -> PackedVector2Array:
	var points: Array = [_story.campaign.places[road.from].at]
	points.append_array(road.points)
	points.append(_story.campaign.places[road.to].at)
	var line := PackedVector2Array()
	var scale := _canvas.size.x / CampaignSchema.REGION_SIZE.x if _canvas.size.x > 0.0 else 8.0
	for point: Array in points:
		line.append((Vector2(point[0], point[1]) + Vector2(0.5, 0.5)) * scale)
	return line


func _on_place_clicked(place_id: String) -> void:
	if not _accepts_mouse():
		return
	if place_id == _selected:
		_confirm()
	else:
		_is_confirming = false
		_select(place_id)

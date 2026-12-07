class_name RowStep
extends CreationStep
## Base das etapas formadas por uma lista de linhas, com uma selecionada.

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")

var _rows: Array[MenuRow] = []
var _cursor := 0
## Rolagem da lista, ou `null` se ela sempre couber inteira.
var _scroll: ScrollContainer


func move(direction: Vector2i) -> void:
	if direction.y != 0:
		_select(wrapi(_cursor + direction.y, 0, _rows.size()))
	else:
		_adjust(_cursor, direction.x)


## Cria uma lista que rola para acompanhar a seleção. As linhas devem ser postas no que é retornado.
func _add_scrolling_list() -> VBoxContainer:
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	return list


func _add_row(title: String, parent: Node = self) -> MenuRow:
	var row: MenuRow = _ROW_SCENE.instantiate()
	var index := _rows.size()
	_rows.append(row)
	parent.add_child(row)
	row.set_title(title)
	row.clicked.connect(_select.bind(index))
	row.adjusted.connect(_on_row_adjusted.bind(index))
	return row


func _select(index: int) -> void:
	_cursor = index
	for row_index in _rows.size():
		_rows[row_index].is_selected = row_index == index
	_on_selected(index)
	changed.emit()
	if _scroll != null:
		_scroll_to_cursor()


## Chamado quando a linha selecionada muda.
func _on_selected(_index: int) -> void:
	pass


## Chamado quando o jogador pede para aumentar (1) ou diminuir (-1) uma linha.
func _adjust(_index: int, _step: int) -> void:
	pass


func _on_row_adjusted(step: int, index: int) -> void:
	_select(index)
	_adjust(index, step)


func _scroll_to_cursor() -> void:
	# As linhas só têm posição depois que o contêiner as organiza.
	await get_tree().process_frame
	if is_inside_tree():
		_scroll.ensure_control_visible(_rows[_cursor])

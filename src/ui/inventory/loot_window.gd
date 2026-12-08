class_name LootWindow
extends AdventureWindow
## Divisão de um tesouro: o grupo decide quem leva cada coisa. Qualquer um mexe, e o que ninguém
## escolher continua na bolsa comum.

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _GROUP_NAME := "Grupo"
const _VALUE_WIDTH := 170.0
const _VISIBLE_ROWS := 7
## Até esta quantidade, cada um dos iguais tem a sua linha.
const _MAX_APART := 4
## Por quanto tempo ignora os botões: a janela abre no meio da ação de alguém.
const _GUARD_TIME := 0.4

var _story: Story
## Cada linha tem `item`, `count` e `owner`, a vaga de quem vai receber.
var _shares: Array[Dictionary] = []
## Vagas que podem receber, a começar pela do grupo.
var _owners: Array[int] = []
## Linha escolhida. Depois da última vem o botão de terminar.
var _cursor := 0
var _guard := 0.0

@onready var _title_label: Label = %TitleLabel
@onready var _row_box: VBoxContainer = %Rows
@onready var _done_row: MenuRow = %DoneRow
@onready var _details: ItemDetails = %Details
@onready var _message_label: Label = %MessageLabel


func _ready() -> void:
	super()
	_done_row.set_title("Pronto")
	_done_row.clicked.connect(_on_row_clicked.bind(-1))


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


## O que da recompensa ainda dá para dividir, como linhas da janela.
static func list_shares(story: Story, items: Array) -> Array[Dictionary]:
	var shares: Array[Dictionary] = []
	if story.heroes.size() < 2:
		return shares
	for entry: Dictionary in items:
		var left := mini(story.goods.get_bag(PartyGoods.GROUP).count(entry.id), entry.count)
		if left == 0 or ItemCatalog.find(entry.id).is_essential():
			continue
		var is_apart := left <= _MAX_APART
		for _part in left if is_apart else 1:
			shares.append({
				"item": entry.id, "count": 1 if is_apart else left, "owner": PartyGoods.GROUP
			})
	return shares


func open(story: Story, shares: Array[Dictionary]) -> void:
	_story = story
	_shares = shares
	_owners = [PartyGoods.GROUP]
	_owners.append_array(story.heroes.keys())
	_cursor = 0
	_guard = _GUARD_TIME
	_message_label.text = ""
	_show_title(_title_label, "Tesouro")
	_show_for(null)
	_refresh()


func _get_hint(confirm: String) -> String:
	return "Esquerda e direita: quem leva    %s: continuar" % confirm


func _execute(command: MenuInput.Command) -> void:
	if _guard > 0.0:
		return
	match command:
		MenuInput.Command.UP:
			_select(wrapi(_cursor - 1, 0, _shares.size() + 1))
		MenuInput.Command.DOWN:
			_select(wrapi(_cursor + 1, 0, _shares.size() + 1))
		MenuInput.Command.LEFT:
			_adjust(-1)
		MenuInput.Command.RIGHT:
			_adjust(1)
		MenuInput.Command.CONFIRM:
			if _cursor < _shares.size():
				_select(_cursor + 1)
			else:
				_share_out()


func _select(index: int) -> void:
	_cursor = index
	_message_label.text = ""
	_refresh()


func _adjust(step: int) -> void:
	if _cursor == _shares.size():
		return
	var share := _shares[_cursor]
	var next := wrapi(_owners.find(share.owner) + step, 0, _owners.size())
	share.owner = _owners[next]
	_message_label.text = ""
	_refresh()


## Entrega tudo. O que alguém não aguentar fica na janela, para o grupo escolher de novo.
func _share_out() -> void:
	var goods := _story.goods
	var refused: Array[Dictionary] = []
	var reason := ""
	for share in _shares:
		if share.owner == PartyGoods.GROUP:
			continue
		var index := goods.get_bag(PartyGoods.GROUP).find(share.item)
		var problem := goods.give(
			PartyGoods.GROUP, index, share.item, share.count, share.owner
		)
		if not problem.is_empty() and goods.get_bag(PartyGoods.GROUP).has(share.item):
			reason = problem
			share.owner = PartyGoods.GROUP
			refused.append(share)
	if refused.is_empty():
		_close()
		return
	_shares = refused
	_cursor = 0
	_refresh()
	_message_label.text = "%s Escolham outra pessoa." % reason
	MenuSounds.say(MenuSounds.REFUSED)


func _refresh() -> void:
	for row in _row_box.get_children():
		_row_box.remove_child(row)
		row.queue_free()
	var first := clampi(_cursor - _VISIBLE_ROWS + 1, 0, maxi(_shares.size() - _VISIBLE_ROWS, 0))
	for index in range(first, mini(first + _VISIBLE_ROWS, _shares.size())):
		_add_row(index)
	_done_row.is_selected = _cursor == _shares.size()
	if _cursor == _shares.size():
		_details.show_text("Tudo dividido?", "O que ficar com o grupo pode ser pego depois, na mochila.")
		return
	var share := _shares[_cursor]
	var item := ItemCatalog.find(share.item)
	var hero: Hero = null if share.owner == PartyGoods.GROUP else _story.get_hero(share.owner)
	_details.show_item(item, hero, item.charges)


func _add_row(index: int) -> void:
	var share := _shares[index]
	var item := ItemCatalog.find(share.item)
	var row: MenuRow = _ROW_SCENE.instantiate()
	_row_box.add_child(row)
	row.custom_minimum_size.y = 42.0
	row.set_icon(load(item.get_icon_path()))
	row.set_title(item.name if share.count == 1 else "%s ×%d" % [item.name, share.count])
	row.set_value(_get_owner_name(share.owner), _VALUE_WIDTH)
	row.is_selected = index == _cursor
	row.clicked.connect(_on_row_clicked.bind(index))
	row.adjusted.connect(_on_row_adjusted.bind(index))


func _get_owner_name(player: int) -> String:
	return _GROUP_NAME if player == PartyGoods.GROUP else _story.heroes[player].character_name


## -1 é o botão de terminar.
func _on_row_clicked(index: int) -> void:
	if not _accepts_mouse() or _guard > 0.0:
		return
	_select(_shares.size() if index < 0 else index)
	if index < 0:
		_share_out()


func _on_row_adjusted(step: int, index: int) -> void:
	if _accepts_mouse() and _guard <= 0.0:
		_cursor = index
		_adjust(step)

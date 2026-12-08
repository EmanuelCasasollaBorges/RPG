class_name MenuSounds
## Sons dos menus: no máximo um por comando, e só se ele fez alguma coisa.
##
## Quem muda algo na tela avisa com `touch`, e o comando escolhe o som. Com `say`, o som é outro.

const MOVE := "menu_move"
const CONFIRM := "menu_confirm"
const CANCEL := "menu_cancel"
const REFUSED := "menu_refused"
const OPEN := "window_open"
const CLOSE := "window_close"
const PAGE := "page"

const _COMMAND_SOUNDS: Dictionary[MenuInput.Command, String] = {
	MenuInput.Command.CONFIRM: CONFIRM, MenuInput.Command.START: CONFIRM,
	MenuInput.Command.BACK: CANCEL,
}

static var _is_running := false
static var _has_effect := false
static var _sound := ""
## Quadro do último som de um botão, para ele não soar em cima de outro.
static var _last_frame := -1
## Quadro em que um botão de cada tela perdeu o foco.
static var _left_frames: Dictionary[int, int] = {}


## O mesmo `handler` de `MenuInput.command_issued`, com som.
static func wrap(handler: Callable) -> Callable:
	return func(device_id: int, command: MenuInput.Command) -> void:
		run(handler.bind(device_id, command), command)


## Executa algo e toca o som do comando, se algo tiver mudado.
static func run(action: Callable, command := MenuInput.Command.CONFIRM) -> void:
	if _is_running:
		action.call()
		return
	_is_running = true
	_has_effect = false
	_sound = ""
	action.call()
	_is_running = false
	if not _sound.is_empty():
		_play(_sound)
	elif _has_effect:
		_play(_COMMAND_SOUNDS.get(command, MOVE))


## O comando em andamento mudou alguma coisa.
static func touch() -> void:
	_has_effect = true


## Troca o som do comando em andamento. Fora de um comando, toca agora. Uma recusa vale mais que o resto.
static func say(sound: String) -> void:
	if not _is_running:
		_play(sound)
	elif _sound != REFUSED and not sound.is_empty():
		_sound = sound


## Dá som aos botões que usam o foco do Godot. `backs` são os que voltam. Deve vir depois das outras
## ligações dos botões, para o som do que eles fazem valer mais.
static func watch(root: Node, backs: Array[Button] = []) -> void:
	var id := root.get_instance_id()
	for button: Button in root.find_children("*", "Button", true, false):
		button.pressed.connect(_on_pressed.bind(CANCEL if button in backs else CONFIRM))
		button.focus_exited.connect(_on_focus_exited.bind(id))
		button.focus_entered.connect(_on_focus_entered.bind(id))
	root.tree_exited.connect(_forget.bind(id))


static func _forget(id: int) -> void:
	_left_frames.erase(id)


static func _play(sound: String) -> void:
	_last_frame = Engine.get_process_frames()
	AudioManager.play(sound)


static func _on_pressed(sound: String) -> void:
	if _is_running:
		touch()
	elif _last_frame != Engine.get_process_frames():
		_play(sound)


static func _on_focus_exited(id: int) -> void:
	_left_frames[id] = Engine.get_process_frames()


## Só há som ao passar de um botão para outro da mesma tela, e não quando ela abre.
static func _on_focus_entered(id: int) -> void:
	if _left_frames.get(id, -1) == Engine.get_process_frames():
		_on_pressed(MOVE)

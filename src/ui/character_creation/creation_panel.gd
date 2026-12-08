class_name CreationPanel
extends PanelContainer
## Painel de um jogador: conduz as etapas até ele ter um personagem.

## Emitido quando o jogador pede para voltar e já está na primeira etapa.
signal leave_requested
## Emitido quando a etapa muda, porque isso altera o uso do teclado.
signal step_changed

enum Step { CHOOSE, NAME, RACE, CLASS, APPEARANCE, ATTRIBUTES, SKILLS, REVIEW, READY }

## A partir desta largura, a prévia fica ao lado das etapas, e maior.
const _WIDE_LAYOUT_WIDTH := 480.0
## Letras maiores, usadas quando há espaço. O restante vem do tema do projeto.
const _LARGE_THEME := preload("res://src/ui/ui_theme_large.tres")

static var _step_scripts: Dictionary[Step, GDScript] = {
	Step.CHOOSE: ChooseStep,
	Step.NAME: NameStep,
	Step.RACE: RaceStep,
	Step.CLASS: ClassStep,
	Step.APPEARANCE: AppearanceStep,
	Step.ATTRIBUTES: AttributesStep,
	Step.SKILLS: SkillsStep,
	Step.REVIEW: ReviewStep,
	Step.READY: ReviewStep,
}

var _slot: PlayerSlot
var _step: Step
var _view: CreationStep
## Ficha nova em edição. Sobrevive às idas e voltas até ser salva.
var _draft: CharacterSheet
## Herói salvo antes de existirem perícias, enquanto o jogador as escolhe. `null`, se for um novo.
var _updated: CharacterSheet

@onready var _layout: BoxContainer = %Layout
@onready var _header: BoxContainer = %Header
@onready var _preview_frame: PanelContainer = %PreviewFrame
@onready var _stage: Control = %Stage
@onready var _visual: CharacterVisual = %CharacterVisual
@onready var _banner: PanelContainer = %Banner
@onready var _player_label: Label = %PlayerLabel
@onready var _name_label: Label = %NameLabel
@onready var _summary_label: Label = %SummaryLabel
@onready var _title_label: Label = %TitleLabel
@onready var _progress_label: Label = %ProgressLabel
## Não é um contêiner, para que o conteúdo de uma etapa nunca altere o tamanho do painel.
@onready var _step_host: Control = %StepHost
@onready var _message_label: Label = %MessageLabel
@onready var _back_button: Button = %BackButton
@onready var _advance_button: Button = %AdvanceButton


func _ready() -> void:
	_back_button.pressed.connect(_press.bind(MenuInput.Command.BACK))
	_advance_button.pressed.connect(_on_advance_button_pressed)
	_stage.resized.connect(_center_preview)
	PlayerRoster.slots_changed.connect(_refresh)


## Prepara o painel para o jogador, com a largura disponível.
func setup(slot: PlayerSlot, width: float) -> void:
	_slot = slot
	custom_minimum_size.x = width
	_banner.self_modulate = slot.get_color()
	_player_label.text = "Jogador %d" % (slot.index + 1)
	if not slot.accepts_keyboard():
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_apply_layout(width >= _WIDE_LAYOUT_WIDTH)
	_create_draft()
	_open(Step.CHOOSE)


func handle_command(command: MenuInput.Command) -> void:
	_message_label.text = ""
	match command:
		MenuInput.Command.UP:
			_view.move(Vector2i.UP)
		MenuInput.Command.DOWN:
			_view.move(Vector2i.DOWN)
		MenuInput.Command.LEFT:
			_view.move(Vector2i.LEFT)
		MenuInput.Command.RIGHT:
			_view.move(Vector2i.RIGHT)
		MenuInput.Command.CONFIRM:
			if not _view.press():
				_advance()
		MenuInput.Command.START:
			_advance()
		MenuInput.Command.BACK:
			_go_back()


## Exibe um aviso curto, de uma linha, até o próximo comando.
func show_message(message: String) -> void:
	MenuSounds.say(MenuSounds.REFUSED)
	_message_label.text = message


## Verdadeiro se voltar à sala agora não descartaria nada deste jogador.
func is_at_first_step() -> bool:
	return _step == Step.CHOOSE


func wants_typing() -> bool:
	return _view.wants_typing()


func _advance() -> void:
	var problem := _view.get_problem()
	if not problem.is_empty():
		show_message(problem)
		return
	match _step:
		Step.CHOOSE:
			var chosen := (_view as ChooseStep).get_chosen()
			if chosen == null:
				_open(Step.NAME)
			elif chosen.get_skills_left() > 0:
				_updated = chosen
				_open(Step.SKILLS)
			else:
				_finish(chosen)
		Step.REVIEW:
			_save()
		Step.READY:
			pass
		_:
			_open(_step + 1 as Step)


func _go_back() -> void:
	match _step:
		Step.CHOOSE:
			leave_requested.emit()
		Step.READY:
			var previous_id := _slot.sheet.id
			PlayerRoster.choose_sheet(_slot, null)
			_reopen_choice(previous_id)
		Step.SKILLS when _updated != null:
			var previous_id := _updated.id
			_updated = null
			_reopen_choice(previous_id)
		_:
			_open(_step - 1 as Step)


## Volta à escolha com o personagem em destaque.
func _reopen_choice(id: String) -> void:
	_open(Step.CHOOSE)
	(_view as ChooseStep).highlight(id)


func _save() -> void:
	var sheet := _get_edited()
	if not sheet.id.is_empty() and PlayerRoster.is_sheet_taken(sheet, _slot):
		show_message("Outro jogador já escolheu.")
		return
	var error := CharacterStore.save(sheet)
	if error != OK:
		push_error("Falha ao salvar o personagem: %s" % error_string(error))
		show_message("Não foi possível salvar.")
		return
	if sheet == _draft:
		_create_draft()
	_updated = null
	_finish(sheet)


## Ficha que as etapas alteram.
func _get_edited() -> CharacterSheet:
	return _draft if _updated == null else _updated


func _finish(sheet: CharacterSheet) -> void:
	if PlayerRoster.choose_sheet(_slot, sheet):
		_open(Step.READY)


func _create_draft() -> void:
	_draft = CharacterSheet.new()
	# Roupas iniciais diferentes ajudam a distinguir os jogadores desde o começo.
	_draft.appearance.set_choice(CharacterAppearance.OUTFIT_COLOR, _slot.index)


func _open(step: Step) -> void:
	_step = step
	if _view != null:
		_step_host.remove_child(_view)
		_view.queue_free()
	_view = _step_scripts[step].new()
	_view.setup(_slot, _slot.sheet if step == Step.READY else _get_edited())
	_step_host.add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.changed.connect(_refresh)
	_refresh()
	step_changed.emit()


func _refresh() -> void:
	if _view == null or not _view.is_inside_tree():
		return
	MenuSounds.touch()
	var preview := _view.get_preview()
	_visual.display(preview)
	_name_label.text = preview.character_name if preview.character_name else "Novo herói"
	_summary_label.text = preview.get_summary()

	_title_label.text = _view.get_title()
	var is_creating := _step > Step.CHOOSE and _step < Step.READY
	_progress_label.text = "%d de %d" % [_step, Step.REVIEW] if is_creating else ""

	_back_button.text = "%s: %s" % [
		_get_button_name(MenuInput.Command.BACK), "Trocar" if _step == Step.READY else "Voltar"
	]
	_advance_button.text = "%s: %s" % [
		_get_button_name(_get_advance_command()), _view.get_advance_text()
	]
	_advance_button.visible = _step != Step.READY


## Onde confirmar já tem outro uso, como escolher letras, quem avança é o Start.
func _get_advance_command() -> MenuInput.Command:
	return MenuInput.Command.START if _view.wants_typing() else MenuInput.Command.CONFIRM


func _on_advance_button_pressed() -> void:
	_press(_get_advance_command())


## Um botão da tela vale como o do jogador.
func _press(command: MenuInput.Command) -> void:
	MenuSounds.run(handle_command.bind(command), command)


func _get_button_name(command: MenuInput.Command) -> String:
	return InputDevice.get_button_name(_slot.device_id, command)


func _apply_layout(is_wide: bool) -> void:
	theme = _LARGE_THEME if is_wide else null
	_layout.vertical = not is_wide
	_header.vertical = is_wide
	# No painel estreito, a moldura é mais fina para o personagem caber inteiro.
	_preview_frame.theme_type_variation = &"AlcovePanel" if is_wide else &"SmallAlcovePanel"
	_preview_frame.custom_minimum_size = Vector2(200, 0) if is_wide else Vector2(92, 118)
	_preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_visual.scale = Vector2.ONE * (4.0 if is_wide else 2.0)


func _center_preview() -> void:
	_visual.position = _stage.size / 2.0 - CharacterVisual.CENTER * _visual.scale

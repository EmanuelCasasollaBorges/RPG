class_name DifficultyToggle
extends Button
## Botão que troca a dificuldade e mostra a atual.

signal changed(difficulty: String)

## Onde explicar a dificuldade, se houver lugar.
@export var description_label: Label


func _ready() -> void:
	pressed.connect(change)
	_refresh(DifficultySetting.load_preference())


func change() -> void:
	var difficulty := DifficultySetting.change()
	_refresh(difficulty)
	changed.emit(difficulty)


func _refresh(difficulty: String) -> void:
	text = "Dificuldade: %s" % Difficulty.NAMES[difficulty]
	if description_label != null:
		description_label.text = Difficulty.DESCRIPTIONS[difficulty]

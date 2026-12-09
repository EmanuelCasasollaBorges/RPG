extends Control
## Toca as amostras da voz do mestre, para comparar os estilos e o grave. Ferramenta de
## desenvolvimento: o jogo não a usa.
##
## O gerador faz as amostras (ver `tools/voice/README.md`). Elas tocam pelo caminho do jogo: a
## música abaixa enquanto a voz fala, e a legenda segue as frases.
##
##     godot --path . res://demos/voice_samples/voice_samples.tscn [-- pasta das amostras]

const DEFAULT_FOLDER := "res://tools/voice/samples/piper_pt_BR_cadu_medium/missing_villager"
const INDEX := "samples.json"
const FORMAT := 1
const KINDS: Array[String] = ["campaign", "shared"]
const STYLE_NAMES: Dictionary[String, String] = {
	"calm": "Calmo", "mystery": "Mistério", "suspense": "Suspense", "danger": "Perigo",
	"discovery": "Descoberta", "victory": "Vitória", "tragedy": "Tragédia", "ending": "Desfecho",
}
const KIND_NAMES: Dictionary[String, String] = {
	"campaign": "Fala da campanha", "shared": "Mesmo texto",
}
## Lista que toca por baixo da voz, como em uma cena de mistério.
const MUSIC := "mystery"
## Silêncio entre um estilo e o próximo, quando todos tocam em sequência, em segundos.
const GAP := 1.0

const _MARGIN := Vector2(48.0, 28.0)

## Pasta das amostras. Vazia, vale a dos argumentos ou a padrão.
var folder := ""

var _samples: Array[Dictionary] = []
var _tones: Array[Dictionary] = []
var _tone := 0
## A amostra no ar, ou vazio.
var _sample: Dictionary = {}
var _speech: Speech
## As que ainda vão tocar, quando todas de uma coluna tocam em sequência.
var _sequence: Array[Dictionary] = []
var _wait := 0.0
var _has_music := false
## Eco colocado no canal da voz, ou `null`.
var _echo: AudioEffectReverb
var _sample_buttons: Dictionary[Button, Dictionary] = {}
var _tone_button := Button.new()
var _music_button := Button.new()
var _echo_button := Button.new()
var _stop_button := Button.new()
var _status := Label.new()
var _text := Label.new()
var _subtitle := SubtitleBox.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if folder.is_empty():
		var arguments := OS.get_cmdline_user_args()
		folder = arguments[0] if not arguments.is_empty() else DEFAULT_FOLDER
	folder = ProjectSettings.globalize_path(folder)
	var problem := _read_index()
	NarrationManager.open(folder)
	_build(problem)


func _exit_tree() -> void:
	NarrationManager.close()
	if _has_music:
		AudioManager.end_flourish()
	_remove_echo()


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0 and not _sequence.is_empty():
			_play(_sequence.pop_front())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		stop()
		get_viewport().set_input_as_handled()


## Amostras lidas, na ordem do índice.
func get_samples() -> Array[Dictionary]:
	return _samples


## Toca uma amostra no grave escolhido. O que estava no ar se cala.
func play(sample: Dictionary) -> void:
	_sequence.clear()
	_play(sample)


## Toca a coluna inteira, um estilo depois do outro.
func play_all(kind: String) -> void:
	_sequence.assign(_samples.filter(func(one: Dictionary) -> bool: return one.kind == kind))
	if not _sequence.is_empty():
		_play(_sequence.pop_front())


func stop() -> void:
	_sequence.clear()
	_wait = 0.0
	_sample = {}
	_subtitle.speech = null
	NarrationManager.stop_all()
	_refresh()


## Passa ao próximo grave. A amostra no ar recomeça nele, para comparar.
func change_tone() -> void:
	_tone = (_tone + 1) % _tones.size()
	if not _sample.is_empty() and NarrationManager.is_speaking():
		_play(_sample)
	_refresh()


func get_tone() -> Dictionary:
	return _tones[_tone]


func toggle_music() -> void:
	_has_music = not _has_music
	if _has_music:
		AudioManager.begin_flourish(MUSIC)
	else:
		AudioManager.end_flourish()
	_refresh()


func toggle_echo() -> void:
	if _echo != null:
		_remove_echo()
	else:
		# Uma sala de pedra pequena: o eco é curto e baixo, para não embolar as palavras.
		_echo = AudioEffectReverb.new()
		_echo.predelay_msec = 30.0
		_echo.predelay_feedback = 0.1
		_echo.room_size = 0.45
		_echo.damping = 0.6
		_echo.spread = 0.5
		_echo.hipass = 0.25
		_echo.dry = 1.0
		_echo.wet = 0.12
		AudioServer.add_bus_effect(_get_voice_bus(), _echo)
	_refresh()


func has_echo() -> bool:
	return _echo != null


func get_subtitle() -> String:
	return _subtitle.get_text()


func _play(sample: Dictionary) -> void:
	NarrationManager.stop_all()
	_sample = sample
	var take: Dictionary = sample.files[_tones[_tone].id]
	var speech := NarrationManager.say(sample.text, {
		"file": take.file, "subtitles": take.subtitles, "style": sample.style,
	})
	_speech = speech
	_subtitle.speech = speech
	speech.ended.connect(_on_speech_ended.bind(speech))
	_refresh()


func _on_speech_ended(speech: Speech) -> void:
	if speech != _speech:
		return
	_subtitle.speech = null
	if _sequence.is_empty():
		_sample = {}
	else:
		_wait = GAP
	_refresh.call_deferred()


## Retorna o problema do índice, ou vazio.
func _read_index() -> String:
	var path := folder.path_join(INDEX)
	if not FileAccess.file_exists(path):
		return "Faltam as amostras em %s." % path
	var problems: Array[String] = []
	var content: Variant = JsonFile.read(path, INDEX, problems)
	if content is not Dictionary or content.get("format") != FORMAT:
		return "%s não é um índice de amostras. %s" % [INDEX, " ".join(problems)]
	for tone: Variant in content.get("tones", []):
		if tone is Dictionary and tone.get("id") is String and tone.get("name") is String:
			_tones.append(tone)
	for sample: Variant in content.get("samples", []):
		if _is_sample(sample):
			_samples.append(sample)
	if _tones.is_empty() or _samples.is_empty():
		return "%s não tem amostras que possam ser tocadas." % INDEX
	_tone = maxi(0, _tones.map(func(tone: Dictionary) -> String: return tone.id).find(
		content.get("default_tone")
	))
	return ""


func _is_sample(sample: Variant) -> bool:
	if sample is not Dictionary or sample.get("text") is not String:
		return false
	if sample.get("style") not in STYLE_NAMES or sample.get("kind") not in KINDS:
		return false
	var files: Variant = sample.get("files")
	if files is not Dictionary:
		return false
	for tone in _tones:
		var take: Variant = files.get(tone.id)
		if take is not Dictionary or take.get("file") is not String:
			return false
		if take.get("subtitles") is not Array or take.get("duration") is not float:
			return false
	return true


func _build(problem: String) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, int(_MARGIN.x))
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(_MARGIN.y))
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	column.add_child(_create_label("Voz do mestre: amostras", 32))
	_status.add_theme_font_size_override("font_size", 20)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	if not problem.is_empty():
		_status.text = "%s\nGere com: %s" % [
			problem, "tools/voice/.venv/bin/python tools/voice/narrator.py sample"
		]
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	column.add_child(row)
	row.add_child(_build_grid())
	var side := VBoxContainer.new()
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 16)
	row.add_child(side)
	var controls := GridContainer.new()
	controls.columns = 2
	controls.add_theme_constant_override("h_separation", 12)
	controls.add_theme_constant_override("v_separation", 4)
	for button: Button in [_tone_button, _music_button, _echo_button, _stop_button]:
		_set_up_button(button)
		controls.add_child(button)
	_tone_button.pressed.connect(change_tone)
	_music_button.pressed.connect(toggle_music)
	_echo_button.pressed.connect(toggle_echo)
	_stop_button.pressed.connect(stop)
	_stop_button.text = "Parar"
	side.add_child(controls)
	_text.add_theme_font_size_override("font_size", 20)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 400.0
	side.add_child(_text)
	# Embaixo e no meio, como no jogo.
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bottom.offset_bottom = -_MARGIN.y
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bottom)
	bottom.add_child(_subtitle)
	_refresh()
	(_sample_buttons.keys()[0] as Button).grab_focus()


func _build_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 1 + KINDS.size()
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	grid.add_child(_create_label("Estilo", 20))
	for kind in KINDS:
		var button := Button.new()
		_set_up_button(button)
		button.text = "%s: todos" % KIND_NAMES[kind]
		button.pressed.connect(play_all.bind(kind))
		grid.add_child(button)
	for style: String in STYLE_NAMES:
		grid.add_child(_create_label(STYLE_NAMES[style], 20))
		for kind in KINDS:
			var found := _samples.filter(func(one: Dictionary) -> bool:
				return one.style == style and one.kind == kind
			)
			var button := Button.new()
			_set_up_button(button)
			if found.is_empty():
				button.text = "Não usado"
				button.disabled = true
			else:
				_sample_buttons[button] = found[0]
				button.pressed.connect(play.bind(found[0]))
			grid.add_child(button)
	return grid


func _refresh() -> void:
	if _tones.is_empty():
		return
	var voice_state := "" if NarrationManager.is_enabled() else (
		" A voz está desligada nas opções de narração: só a legenda aparece."
	)
	_status.text = "%d amostras. Ninguém avaliou estas vozes ainda.%s" % [
		_samples.size(), voice_state
	]
	for button: Button in _sample_buttons:
		var sample := _sample_buttons[button]
		var take: Dictionary = sample.files[_tones[_tone].id]
		button.text = "Tocando" if sample == _sample else "Tocar, %s s" % String.num(
			take.duration / 1000.0, 1
		).replace(".", ",")
	_tone_button.text = "Voz: %s" % _tones[_tone].name
	_music_button.text = "Música: %s" % ("ligada" if _has_music else "desligada")
	_echo_button.text = "Eco: %s" % ("sala de pedra" if _echo != null else "desligado")
	if _sample.is_empty():
		_text.text = "Escolha uma amostra. Voz troca o grave; quem estiver falando recomeça."
	else:
		_text.text = "%s, %s, voz %s:\n%s" % [
			STYLE_NAMES[_sample.style], KIND_NAMES[_sample.kind].to_lower(),
			_tones[_tone].name.to_lower(), _sample.text,
		]


func _create_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _set_up_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 20)
	button.custom_minimum_size = Vector2(240.0, 0.0)


func _get_voice_bus() -> int:
	return AudioServer.get_bus_index(AudioSchema.BUSES[AudioSettings.VOICE])


func _remove_echo() -> void:
	if _echo == null:
		return
	var bus := _get_voice_bus()
	for index in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, index) == _echo:
			AudioServer.remove_bus_effect(bus, index)
			break
	_echo = null

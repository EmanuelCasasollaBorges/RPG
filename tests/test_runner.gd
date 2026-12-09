extends Node
## Executa todo método `test_*` das suítes em `tests/suites` e encerra com código 1 se
## algum falhar ou causar um erro.

const _SUITES_DIRECTORY := "res://tests/suites"
const _DATA_DIRECTORY := "user://tests"


## Conta os erros do Godot: um erro de script interrompe o teste sem reprovar verificações.
class ErrorCounter:
	extends Logger

	var count := 0

	func _log_error(
		_function: String, _file: String, _line: int, _code: String, _rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


func _ready() -> void:
	# Deixa de ser a cena atual para sobreviver às trocas de tela feitas pelos testes.
	get_tree().current_scene = null
	# Os testes gravam à parte, sem tocar nos personagens e preferências do jogador.
	CharacterStore.directory = _DATA_DIRECTORY.path_join("characters")
	SaveStore.directory = _DATA_DIRECTORY.path_join("saves")
	DisplaySettings.file_path = _DATA_DIRECTORY.path_join("settings.cfg")
	AudioManager.reload_settings()
	NarrationManager.reload_settings()
	# Um controle de verdade ligado no computador não muda os nomes dos botões.
	InputDevice.reads_names = false
	# Só os testes da janela de evolução escolhem à mão.
	GrowthWindow.is_automatic = true

	var errors := ErrorCounter.new()
	OS.add_logger(errors)

	var test_count := 0
	var failure_count := 0
	var expected_error_count := 0
	# Com `-- --only=nome`, roda só as suítes cujo nome contém algum dos nomes, separados por vírgula.
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",", false)
	for file_name in DirAccess.get_files_at(_SUITES_DIRECTORY):
		if file_name.get_extension() != "gd":
			continue
		if not only.is_empty() and not Array(only).any(func(part: String) -> bool: return file_name.contains(part)):
			continue
		print(file_name.get_basename())
		var script: GDScript = load(_SUITES_DIRECTORY.path_join(file_name))
		if script == null or not script.can_instantiate():
			printerr("    FALHOU: a suíte não pôde ser aberta")
			failure_count += 1
			continue
		var suite: TestSuite = script.new()
		add_child(suite)
		for method in suite.get_method_list():
			var test_name: String = method.name
			if test_name.begins_with("test_"):
				print("  - ", test_name)
				test_count += 1
				await _prepare()
				await suite.call(test_name)
				await suite.release_inputs()
		failure_count += suite.failure_count
		expected_error_count += suite.expected_error_count
		suite.free()

	_clear_data()
	AudioManager.set_screen("")
	# O áudio anda no tempo do relógio, e os quadros dos testes são mais rápidos.
	OS.delay_msec(200)
	var error_count := errors.count - expected_error_count
	print("Testes: %d, falhas: %d, erros: %d" % [test_count, failure_count, error_count])
	var is_success := test_count > 0 and failure_count == 0 and error_count == 0
	get_tree().quit(0 if is_success else 1)


## Isola o teste do anterior: sem tela aberta, sem jogadores, sem sons e sem dados gravados.
func _prepare() -> void:
	if get_tree().current_scene != null:
		get_tree().unload_current_scene()
		await get_tree().process_frame
	_clear_data()
	NarrationManager.close()
	NarrationManager.reload_settings()
	PlayerRoster.reset()
	AudioManager.set_screen("")
	AudioManager.reload_settings()
	# Um aviso longo do teste anterior ainda estaria abaixando a música.
	for voice: Object in AudioManager.sounds._voices.duplicate():
		AudioManager.sounds.stop(voice.id)


func _clear_data() -> void:
	for directory: String in [CharacterStore.directory, SaveStore.directory]:
		DirAccess.make_dir_recursive_absolute(directory)
		for file_name in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory.path_join(file_name))
	if FileAccess.file_exists(DisplaySettings.file_path):
		DirAccess.remove_absolute(DisplaySettings.file_path)
